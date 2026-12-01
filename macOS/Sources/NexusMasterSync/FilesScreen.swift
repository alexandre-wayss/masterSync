import AppKit
import NexusCore
import SwiftUI
import UniformTypeIdentifiers

/// Arquivos: a bridge between the Mac and the phone at the top (send, follow, confirm), the transfers and the phone's
/// internal storage under it, and a compact inspector at the side (free space, where things are saved, options).
struct FilesScreen: View {
    enum Tab { case transfers, pixel }

    @ObservedObject var model: NexusModel
    @ObservedObject var files: FileTransfers
    @ObservedObject var pixel: PixelFilesModel
    let chooseFiles: () -> Void
    @State private var tab: Tab
    /// Lets snapshot tests show the phone's folders without a phone; nil in the app.
    private let pixelAvailableOverride: Bool?
    @State private var filter = TransferFilter.all
    @State private var width: CGFloat = 0
    @State private var targetingDrop = false
    /// The last transfer that ended, shown on the bridge until the next one starts (done) or it is dismissed (failed).
    @State private var event: FilesEvent?
    @State private var lastProgress: [String: FileTransfers.Progress] = [:]
    @State private var recentFeedback: String?
    @Environment(\.colorScheme) private var scheme

    init(model: NexusModel, files: FileTransfers, pixel: PixelFilesModel, chooseFiles: @escaping () -> Void,
         initialTab: Tab = .transfers, pixelAvailable: Bool? = nil) {
        self.model = model
        self.files = files
        self.pixel = pixel
        self.chooseFiles = chooseFiles
        _tab = State(initialValue: initialTab)
        pixelAvailableOverride = pixelAvailable
    }

    private var palette: NexusPalette { NexusPalette(scheme: scheme) }
    private var sideBySide: Bool { width >= 860 }
    private var narrow: Bool { width < 640 }
    private var phoneName: String { model.selected?.name ?? "Celular" }
    private var pixelReady: Bool { pixelAvailableOverride ?? model.pixelFilesAvailable }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidthProbe(width: $width)
            if sideBySide {
                HStack(alignment: .top, spacing: 32) {
                    main.frame(maxWidth: .infinity, alignment: .topLeading)
                    Rectangle().fill(palette.line).frame(width: 1).frame(minHeight: 420)
                    inspector.frame(width: 268)
                }
            } else {
                VStack(alignment: .leading, spacing: 30) {
                    main
                    Rectangle().fill(palette.line).frame(height: 1)
                    inspector
                }
            }
        }
        .padding(.top, 10)
        .modifier(FileDropModifier(accept: model.canSendFiles ? { model.sendItems($0) } : nil, targeting: $targetingDrop))
        .task(id: pixelReady) { if pixelReady { await loadPixel() } }
        .onReceive(files.$progress) { track($0) }
        .onChange(of: files.feedback) { _, new in showBriefly(new) }
    }

    private var main: some View {
        VStack(alignment: .leading, spacing: 0) {
            let (state, actions) = bridge
            FilesBridge(state: state, actions: actions, targeting: targetingDrop, compact: tab == .pixel, narrow: narrow)
            if let notice = model.actionFeedback ?? (event == nil ? recentFeedback : nil), !notice.isEmpty {
                Label(notice, systemImage: "info.circle")
                    .font(.system(size: 12.5)).foregroundStyle(palette.muted)
                    .padding(.bottom, 14).padding(.top, tab == .pixel ? 0 : -14)
                    .transition(.opacity)
            }
            tabsRow
            if tab == .transfers { transfers } else { storage }
        }
    }

    private func loadPixel() async {
        if pixel.entries.isEmpty { await pixel.open(pixel.path) }
        if pixel.storage == nil { await pixel.loadOverview() }
    }

    private func pasteFiles() {
        let urls = (NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        if urls.isEmpty { model.actionFeedback = "Copie arquivos no Finder (⌘C) e use Colar." } else { model.sendItems(urls) }
    }

    // MARK: Following transfers as they end

    private func track(_ progress: [FileTransfers.Progress]) {
        let current = progress.reduce(into: [String: FileTransfers.Progress]()) { $0[$1.peer + $1.id] = $1 }
        let ended = lastProgress.filter { current[$0.key] == nil }.map(\.value)
        lastProgress = current
        for item in ended {
            // The lists and the feedback are updated around the same moment the progress goes away; read them a beat later.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                classify(item)
            }
        }
    }

    private func classify(_ item: FileTransfers.Progress) {
        let list = item.sending ? files.sent : files.received
        if let file = list.first(where: { $0.peerID == item.peer && $0.offer.id == item.id }) {
            let done = FilesEvent(kind: .done, name: item.name, sending: item.sending, size: item.size, fraction: 1,
                                  reason: nil, url: file.url, peer: item.peer)
            event = done
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(8))
                if event == done { event = nil }
            }
        } else {
            event = FilesEvent(kind: .failed, name: item.name, sending: item.sending, size: item.size, fraction: item.fraction,
                               reason: files.feedback ?? "A transferência foi interrompida.", url: nil, peer: item.peer)
        }
    }

    private func showBriefly(_ text: String?) {
        recentFeedback = text
        guard text != nil else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(6))
            if recentFeedback == text { recentFeedback = nil }
        }
    }

    // MARK: The bridge

    private var receivedFolderShown: String { files.receivedDirectory.path.replacingOccurrences(of: NSHomeDirectory(), with: "~") }

    private var bridge: (FilesBridgeState, FilesBridgeActions) {
        let size = TransferRows.sizeText
        let choose: (String, String?, (() -> Void)?) = ("Escolher arquivos", "plus", model.canSendFiles ? chooseFiles : nil)
        let paste: [(String, () -> Void)] = model.canSendFiles ? [("Colar", pasteFiles)] : []
        let devices: [(String, () -> Void)] = [("Abrir Dispositivos", { model.section = .devices })]
        var state = FilesBridgeState(phone: model.selected?.name ?? "Celular", status: .connected, headline: "", detail: "",
                                     thread: .idle, macCaption: receivedFolderShown, phoneCaption: "Download/MasterSync")

        guard let peer = model.selected else {
            state.status = .offline
            state.thread = .offline
            state.headline = "Nenhum celular pareado."
            state.detail = "Pareie um celular em Dispositivos para trocar arquivos com o Mac."
            state.phoneCaption = "Não pareado"
            return (state, FilesBridgeActions(primary: choose, secondary: devices))
        }

        if let live = files.progress.first(where: { $0.peer == peer.id }) ?? files.progress.first {
            let waiting = files.queued[live.peer]?.count ?? 0
            state.thread = .moving(fraction: live.fraction, sending: live.sending)
            state.headline = live.name
            state.detail = live.verifying ? "Verificando o arquivo recebido…"
                : "\(size(live.offset)) de \(size(live.size)) \(live.sending ? "para o" : "do") \(phoneName)"
                    + (waiting > 0 ? " · depois, \(waiting) na fila" : "")
            state.phoneCaption = live.sending ? "Download/MasterSync" : "Enviando"
            state.macCaption = live.sending ? "Enviando" : receivedFolderShown
            return (state, FilesBridgeActions(primary: choose, secondary: paste))
        }

        if let event, event.peer == peer.id {
            switch event.kind {
            case .done:
                state.thread = .done(sending: event.sending)
                state.headline = "\(event.name) chegou ao \(event.sending ? phoneName : "Mac")."
                state.detail = "\(size(event.size)) verificados" + (event.sending ? " · em Download/MasterSync" : " · salvo em \(receivedFolderShown)")
                if !event.sending, let url = event.url {
                    return (state, FilesBridgeActions(primary: ("Abrir", nil, { NSWorkspace.shared.open(url) }),
                                                      secondary: [("Mostrar no Finder", { NSWorkspace.shared.activateFileViewerSelecting([url]) })]))
                }
                return (state, FilesBridgeActions(primary: choose, secondary: paste))
            case .failed:
                state.thread = .failed(at: event.fraction, sending: event.sending)
                state.headline = "\(event.name) não foi \(event.sending ? "enviado" : "recebido")."
                state.detailIsError = true
                let arrived = event.fraction > 0.01 && event.fraction < 1
                    ? " \(size(Int64(Double(event.size) * event.fraction))) de \(size(event.size)) tinham chegado." : ""
                state.detail = (event.reason ?? "A transferência foi interrompida.") + arrived
                let dismiss: (String, () -> Void) = ("Dispensar", { self.event = nil })
                return (state, FilesBridgeActions(primary: event.sending ? ("Escolher de novo", "plus", model.canSendFiles ? chooseFiles : nil) : nil,
                                                  secondary: [], quiet: dismiss))
            }
        }

        if !model.active {
            let connecting = model.pending != nil || model.connecting
            state.status = connecting ? .connecting : .offline
            state.thread = connecting ? .searching(sending: true) : .offline
            state.headline = connecting ? "Conectando ao \(phoneName)…" : "O \(phoneName) está fora de alcance."
            state.detail = "Conecte o celular à mesma rede para enviar. O histórico continua aqui."
            state.phoneCaption = connecting ? "Procurando…" : "Desconectado"
            return (state, FilesBridgeActions(primary: choose, secondary: devices))
        }

        if !model.canSendFiles {
            state.status = .unavailable
            state.thread = .offline
            state.headline = "O envio de arquivos está desligado."
            if model.filesEnabled {
                state.detail = "Ative Arquivos no masterSync do \(phoneName) para enviar e receber."
                return (state, FilesBridgeActions(primary: choose))
            }
            state.detail = "Ative Arquivos neste Mac e no \(phoneName) para enviar e receber."
            return (state, FilesBridgeActions(primary: ("Ativar Arquivos", nil, { model.filesEnabled = true })))
        }

        if targetingDrop {
            state.thread = .targeting
            state.headline = "Solte para enviar ao \(phoneName)."
            state.detail = "Tudo chega em Download/MasterSync no celular." + (model.compressFolders ? " Pastas viajam como .zip." : "")
            state.macCaption = "Pronto para enviar"
            return (state, FilesBridgeActions(primary: choose, secondary: paste))
        }

        state.headline = "Solte arquivos aqui para enviar ao \(phoneName)."
        state.detail = "Ou cole o que copiou no Finder, ou escolha os arquivos. Direto pela rede local, sem nuvem."
        return (state, FilesBridgeActions(primary: choose, secondary: paste))
    }

    // MARK: Tabs and filters

    private var allRows: [TransferRow] {
        TransferRows.make(progress: files.progress, sent: files.sent, received: files.received,
                          peerNames: Dictionary(model.peers.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first }), filter: .all)
    }

    private var tabsRow: some View {
        let rows = allRows
        let counts: [TransferFilter: Int] = [.all: rows.count, .sent: rows.filter { $0.direction == .sent }.count,
                                             .received: rows.filter { $0.direction == .received }.count]
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 16) {
                tabs(count: rows.count)
                Spacer(minLength: 8)
                if tab == .transfers { filters(counts).padding(.bottom, 8) }
            }
            VStack(alignment: .leading, spacing: 10) {
                tabs(count: rows.count)
                if tab == .transfers { filters(counts) }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
    }

    private func tabs(count: Int) -> some View {
        HStack(spacing: 28) {
            tabButton("Transferências", count: count > 0 ? count : nil, .transfers)
            tabButton("Armazenamento interno", count: nil, .pixel)
        }
        .fixedSize()
    }

    private func tabButton(_ title: String, count: Int?, _ value: Tab) -> some View {
        let selected = tab == value
        return Button { tab = value } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title).font(.system(size: narrow ? 17 : 20, weight: .semibold)).tracking(-0.45)
                if let count { Text("\(count)").font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(palette.muted) }
            }
            .foregroundStyle(selected ? palette.ink : palette.muted)
            .padding(.bottom, 11)
            .overlay(alignment: .bottom) { Rectangle().fill(selected ? palette.ink : .clear).frame(height: 2) }
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(count.map { "\(title), \($0)" } ?? title)
    }

    private func filters(_ counts: [TransferFilter: Int]) -> some View {
        HStack(spacing: 2) {
            ForEach(TransferFilter.allCases, id: \.self) { item in
                let selected = filter == item
                Button { filter = item } label: {
                    HStack(spacing: 5) {
                        Text(item.title).font(.system(size: 12.5, weight: .semibold))
                        if let count = counts[item], count > 0 {
                            Text("\(count)").font(.system(size: 11, weight: .medium, design: .monospaced)).opacity(0.75)
                        }
                    }
                    .foregroundStyle(selected ? palette.ink : palette.muted)
                    .padding(.horizontal, 10).frame(height: 28)
                    .background(selected ? palette.track : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(EditorialTabStyle()).fixedSize()
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            if filter != .received && !files.sent.isEmpty {
                Rectangle().fill(palette.line).frame(width: 1, height: 16).padding(.horizontal, 8)
                Button("Limpar concluídas") { files.clearSent() }
                    .buttonStyle(FilesButtonStyle(kind: .quiet)).fixedSize()
                    .help("Limpa o histórico de enviados; os arquivos não são apagados")
            }
        }
    }

    // MARK: Transfers

    private var rows: [TransferRow] {
        TransferRows.make(progress: files.progress, sent: files.sent, received: files.received,
                          peerNames: Dictionary(model.peers.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first }), filter: filter)
    }

    @ViewBuilder private var transfers: some View {
        let items = rows
        if items.isEmpty && filter == .all {
            emptyTransfers
        } else if items.isEmpty {
            Text(filter == .sent ? "Nada enviado ainda." : "Nada recebido ainda.")
                .font(.system(size: 14)).foregroundStyle(palette.muted).padding(.vertical, 28)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Self.groups(items), id: \.title) { group in
                    HStack {
                        Text(group.title)
                        Spacer()
                        if group.title == "Agora", let peer = model.selected?.id, let waiting = files.queued[peer]?.count, waiting > 0 {
                            Text("\(waiting) na fila")
                        }
                    }
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(palette.muted)
                    .padding(.top, 18).padding(.bottom, 4)
                    .accessibilityAddTraits(.isHeader)
                    ForEach(group.rows) { row in
                        TransferLine(row: row, last: row.id == group.rows.last?.id, canResend: model.canSendFiles,
                                     resend: { model.sendItems([$0]) },
                                     remove: { row.direction == .sent ? files.removeSent(row.fileID) : files.trashReceived(row.fileID) })
                    }
                }
            }
        }
    }

    /// Day groups, newest first: what is moving now, then today, yesterday, this week, and by month.
    static func groups(_ rows: [TransferRow], now: Date = .now) -> [(title: String, rows: [TransferRow])] {
        let calendar = Calendar.current
        var order: [String] = []
        var buckets: [String: [TransferRow]] = [:]
        for row in rows {
            let title: String
            if row.fraction != nil { title = "Agora" }
            else if let date = row.date {
                if calendar.isDate(date, inSameDayAs: now) { title = "Hoje" }
                else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) { title = "Ontem" }
                else if now.timeIntervalSince(date) < 7 * 86_400 { title = "Esta semana" }
                else {
                    let month = date.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "pt_BR")))
                    title = month.prefix(1).uppercased() + month.dropFirst()
                }
            } else { title = "Antes" }
            if buckets[title] == nil { order.append(title) }
            buckets[title, default: []].append(row)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }

    /// No history yet: three ways in, written as type rather than an empty box, with the rows they will fill.
    private var emptyTransfers: some View {
        VStack(alignment: .leading, spacing: 30) {
            let ways: [(String, String)] = [
                ("Arraste", "Arquivos e pastas do Finder para qualquer ponto desta tela." + (model.compressFolders ? " Pastas viajam como .zip." : "")),
                ("Cole", "Copie no Finder com ⌘C e use Colar. O envio começa na hora."),
                ("Receba", "O que o \(phoneName) mandar aparece nesta lista e fica em \(receivedFolderShown).")
            ]
            let layout = narrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20)) : AnyLayout(HStackLayout(alignment: .top, spacing: 28))
            layout {
                ForEach(ways, id: \.0) { way in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(way.0).font(.system(size: 26, weight: .semibold)).tracking(-0.8)
                        Text(way.1).font(.system(size: 13)).foregroundStyle(palette.muted).lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
            VStack(spacing: 0) {
                ForEach([0.38, 0.26, 0.32], id: \.self) { share in
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.panel).frame(width: 34, height: 34)
                        GeometryReader { box in
                            RoundedRectangle(cornerRadius: 4).fill(palette.panel).frame(width: box.size.width * share, height: 10)
                                .frame(maxHeight: .infinity, alignment: .center)
                        }
                    }
                    .frame(height: 54)
                    .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
                    .opacity(share == 0.38 ? 0.9 : share == 0.26 ? 0.55 : 0.3)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.top, 30)
    }

    // MARK: The phone's storage

    @ViewBuilder private var storage: some View {
        if !pixelReady {
            storageSetup
        } else {
            VStack(alignment: .leading, spacing: 0) {
                pathBar
                if !pixel.selection.isEmpty || pixel.downloading || pixel.downloadMessage != nil { downloadBar.padding(.top, 12) }
                if let error = pixel.error {
                    Label(error, systemImage: "exclamationmark.circle").font(.system(size: 12.5))
                        .foregroundStyle(EditorialAccent.coral.color(in: scheme)).padding(.top, 14)
                }
                if pixel.loading && pixel.entries.isEmpty {
                    folderSkeleton
                } else if pixel.path == PixelPath.root {
                    folderGrid
                } else {
                    fileList
                }
            }
        }
    }

    private var storageSetup: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Abra as pastas do \(phoneName) direto do Mac.")
                .font(.system(size: narrow ? 26 : 34, weight: .bold)).tracking(-1.1)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: 560, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Text("O Mac lê o armazenamento do celular pela rede local, sem nuvem. Para isso, o controle por Wi‑Fi (ADB) precisa estar configurado.")
                .font(.system(size: 14.5)).foregroundStyle(palette.muted).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: 540, alignment: .leading).padding(.top, 10)
            VStack(alignment: .leading, spacing: 0) {
                let steps = [("Abra Dispositivos", "No masterSync, a tela onde o celular é pareado."),
                             ("Configure o controle por Wi‑Fi", "Siga os passos de ADB mostrados lá, com o celular na mesma rede."),
                             ("Volte para cá", "As pastas e o espaço livre aparecem sozinhos.")]
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(String(format: "%02d", index + 1)).font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.muted).frame(width: 26, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.0).font(.system(size: 15, weight: .semibold))
                            Text(step.1).font(.system(size: 13)).foregroundStyle(palette.muted)
                        }
                    }
                    .padding(.vertical, 14)
                    .frame(maxWidth: 560, alignment: .leading)
                    .overlay(alignment: .bottom) { if index < 2 { Rectangle().fill(palette.line).frame(height: 1) } }
                }
            }
            .padding(.top, 20)
            Button("Abrir Dispositivos") { model.section = .devices }
                .buttonStyle(FilesButtonStyle(kind: .primary)).padding(.top, 20)
        }
        .padding(.top, 32)
    }

    private var pathBar: some View {
        let crumbs = PixelPath.breadcrumbs(pixel.path)
        return HStack(spacing: 4) {
            Button { Task { await pixel.goUp() } } label: {
                Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold)).frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(FilesButtonStyle(kind: .quiet)).disabled(pixel.path == PixelPath.root)
            .accessibilityLabel("Voltar").help("Voltar")
            ForEach(Array(crumbs.enumerated()), id: \.offset) { index, crumb in
                if index > 0 { Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(palette.faint) }
                let current = index == crumbs.count - 1
                Button(index == 0 ? phoneName : crumb.title) { Task { await pixel.open(crumb.path) } }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: current ? .bold : .regular))
                    .foregroundStyle(current ? palette.ink : palette.muted)
                    .padding(.horizontal, 4).lineLimit(1)
            }
            Spacer(minLength: 8)
            if pixel.loading {
                Text("Lendo o celular…").font(.system(size: 12)).foregroundStyle(palette.muted)
            } else if !pixel.entries.isEmpty {
                let count = pixel.path == PixelPath.root ? pixel.entries.filter { $0.name != "Android" }.count : pixel.entries.count
                Text(GalleryFormat.items(count)).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.muted)
            }
            Button { Task { await pixel.reload(); await pixel.loadOverview() } } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 12.5, weight: .medium)).frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(FilesButtonStyle(kind: .quiet)).accessibilityLabel("Atualizar").help("Atualizar")
        }
        .frame(height: 46)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
    }

    private func folderIcon(_ name: String) -> String {
        switch name {
        case "Download": "arrow.down.circle"
        case "DCIM": "camera"
        case "Documents": "doc.text"
        case "Music": "music.note"
        case "Pictures": "photo"
        case "Movies": "film"
        case "Recordings": "mic"
        case "Alarms", "Notifications", "Ringtones": "bell"
        default: "folder"
        }
    }

    private var folderGrid: some View {
        let folders = pixel.entries.filter { $0.isDirectory && $0.name != "Android" }
        let loose = pixel.entries.filter { !$0.isDirectory }
        return VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], alignment: .leading, spacing: 6) {
                ForEach(folders) { entry in
                    FolderTile(name: entry.name, icon: folderIcon(entry.name),
                               count: pixel.folderCounts[entry.name].map { $0 == 0 ? "vazia" : GalleryFormat.items($0) })
                    { Task { await pixel.enter(entry) } }
                    .disabled(!entry.isSafe)
                }
            }
            if !loose.isEmpty {
                VStack(spacing: 0) { ForEach(loose) { fileEntry($0) } }.padding(.top, 8)
            }
        }
        .padding(.top, 16)
    }

    private var folderSkeleton: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], alignment: .leading, spacing: 6) {
            ForEach([0.64, 0.78, 0.58, 0.52, 0.70, 0.62, 0.82, 0.56], id: \.self) { share in
                VStack(alignment: .leading, spacing: 12) {
                    FilesSkeleton().frame(width: 30, height: 26)
                    VStack(alignment: .leading, spacing: 8) {
                        GeometryReader { box in FilesSkeleton().frame(width: box.size.width * share, height: 12) }.frame(height: 12)
                        FilesSkeleton().frame(width: 46, height: 9)
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 16)
            }
        }
        .padding(.top, 16)
        .accessibilityElement().accessibilityLabel("Lendo o celular")
    }

    private var fileList: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Color.clear.frame(width: 24, height: 1)
                Text("Nome").frame(maxWidth: .infinity, alignment: .leading)
                if !narrow {
                    Text("Tamanho").frame(width: 90, alignment: .leading)
                    Text("Modificado").frame(width: 110, alignment: .leading)
                }
            }
            .font(.system(size: 11, weight: .semibold)).tracking(0.6).textCase(.uppercase).foregroundStyle(palette.muted)
            .frame(height: 34)
            if pixel.entries.isEmpty && !pixel.loading && pixel.error == nil {
                Text("Pasta vazia.").font(.system(size: 13)).foregroundStyle(palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 18)
            }
            ForEach(pixel.entries) { fileEntry($0) }
        }
        .padding(.top, 6)
    }

    private func fileEntry(_ entry: PixelListing.Entry) -> some View {
        let picked = pixel.selection.contains(entry.name)
        return HStack(spacing: 10) {
            Button { pixel.toggle(entry) } label: {
                ZStack {
                    Circle().strokeBorder(palette.faint, lineWidth: 1.5).opacity(picked ? 0 : 1)
                    if picked {
                        Circle().fill(palette.ink)
                        Image(systemName: "checkmark").font(.system(size: 8.5, weight: .heavy)).foregroundStyle(palette.canvas)
                    }
                }
                .frame(width: 16, height: 16).frame(width: 24, height: 30).contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(!entry.isSafe).accessibilityLabel(picked ? "Desmarcar \(entry.name)" : "Selecionar \(entry.name)")
            Button { if entry.isDirectory { Task { await pixel.enter(entry) } } else { pixel.toggle(entry) } } label: {
                HStack(spacing: 10) {
                    HStack(spacing: 9) {
                        Image(systemName: entry.isDirectory ? "folder" : FileGlyph.symbol(for: entry.name))
                            .font(.system(size: 13)).foregroundStyle(palette.muted).frame(width: 18)
                        Text(entry.name).font(.system(size: 13, weight: entry.isDirectory ? .semibold : .regular))
                            .lineLimit(1).truncationMode(.middle)
                        if entry.isDirectory { Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(palette.faint) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !narrow {
                        Text(entry.isDirectory ? "—" : TransferRows.sizeText(entry.size))
                            .frame(width: 90, alignment: .leading)
                        Text(entry.modified.map { $0.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "pt_BR"))) } ?? "")
                            .frame(width: 110, alignment: .leading)
                    }
                }
                .font(.system(size: 12, design: .monospaced)).foregroundStyle(palette.muted)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(height: 38)
        .padding(.horizontal, 8)
        .background(picked ? palette.track : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .bottom) { if !picked { Rectangle().fill(palette.line).frame(height: 1).padding(.horizontal, 8) } }
        .padding(.horizontal, -8)
        .opacity(entry.isSafe ? 1 : 0.45)
        .help(entry.isSafe ? entry.name : "O nome tem caracteres que o Mac não consegue ler com segurança.")
    }

    /// Selection and download, on an ink bar: the thread runs from the phone to the Mac while files come down.
    private var downloadBar: some View {
        let count = pixel.selection.count
        let selectedBytes = pixel.entries.filter { pixel.selection.contains($0.name) && !$0.isDirectory }.reduce(Int64(0)) { $0 + $1.size }
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(pixel.downloading ? "Baixando para o Mac…" : pixel.downloadMessage ?? (count == 1 ? "1 item selecionado" : "\(count) itens selecionados"))
                    .font(.system(size: 13, weight: .semibold)).lineLimit(2)
                if !pixel.downloading && pixel.downloadMessage == nil && selectedBytes > 0 {
                    Text("\(TransferRows.sizeText(selectedBytes)) · vai para Downloads/MasterSync")
                        .font(.system(size: 11, design: .monospaced)).opacity(0.65)
                }
            }
            .layoutPriority(1)
            if pixel.downloading {
                FilesThread(mode: .searching(sending: false), showsCells: false, height: 14, inverted: true).frame(minWidth: 60)
            } else {
                Spacer(minLength: 8)
            }
            if !pixel.lastDownloaded.isEmpty && !pixel.downloading {
                Button("Mostrar no Finder") { NSWorkspace.shared.activateFileViewerSelecting(pixel.lastDownloaded) }
                    .buttonStyle(.plain).font(.system(size: 12.5, weight: .semibold)).fixedSize()
            }
            if !pixel.selection.isEmpty {
                Button { Task { await pixel.downloadSelection() } } label: {
                    Label("Baixar", systemImage: "arrow.down.to.line").font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 12).frame(height: 30)
                        .background(palette.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .foregroundStyle(palette.ink).contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(pixel.downloading).opacity(pixel.downloading ? 0.5 : 1).fixedSize()
                Button { pixel.clearSelection() } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Limpar seleção").help("Limpar seleção")
            }
        }
        .foregroundStyle(palette.canvas)
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
        .background(palette.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Inspector

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 32) {
            storageSummary
            destinations
            options
        }
        .padding(.top, 4)
    }

    private func label(_ text: String, trailing: String? = nil) -> some View {
        HStack {
            Text(text).lineLimit(1)
            Spacer(minLength: 6)
            if let trailing { Text(trailing).lineLimit(1) }
        }
        .font(.system(size: 11, weight: .semibold)).tracking(0.7).textCase(.uppercase).foregroundStyle(palette.muted)
        .accessibilityAddTraits(.isHeader)
    }

    /// Shades of the ink, darkest for the largest group: the bar reads without colour.
    private static let shades: [Double] = [1, 0.62, 0.38, 0.2, 0.12]

    private var storageSummary: some View {
        VStack(alignment: .leading, spacing: 0) {
            label(phoneName, trailing: pixel.storage.map { PixelStorage.gigabytes($0.total) } ?? (pixelReady ? "medindo" : nil))
                .padding(.bottom, 10)
            if let storage = pixel.storage {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(PixelStorage.gigabytes(storage.free)).font(.system(size: 34, weight: .semibold)).tracking(-1.2).monospacedDigit()
                    Text("livres").font(.system(size: 13, weight: .medium)).foregroundStyle(palette.muted)
                }
                .accessibilityElement(children: .combine)
                GeometryReader { bar in
                    HStack(spacing: 2) {
                        ForEach(Array(pixel.segments.enumerated()), id: \.offset) { index, segment in
                            Rectangle().fill(palette.ink.opacity(Self.shades[min(index, Self.shades.count - 1)]))
                                .frame(width: max(2, bar.size.width * segment.fraction - 2))
                        }
                        Spacer(minLength: 0)
                    }
                    .background(palette.track)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                }
                .frame(height: 6).padding(.top, 14).padding(.bottom, 12)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(pixel.segments.enumerated()), id: \.offset) { index, segment in
                        HStack(spacing: 9) {
                            RoundedRectangle(cornerRadius: 2).fill(palette.ink.opacity(Self.shades[min(index, Self.shades.count - 1)]))
                                .frame(width: 8, height: 8)
                            Text(segment.title).font(.system(size: 12.5)).foregroundStyle(palette.muted).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(PixelStorage.gigabytes(segment.bytes)).font(.system(size: 12, weight: .semibold, design: .monospaced))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Text("\(PixelStorage.gigabytes(storage.used)) usados de \(PixelStorage.gigabytes(storage.total))")
                    .font(.system(size: 11.5)).foregroundStyle(palette.faint).padding(.top, 12)
            } else if pixelReady {
                VStack(alignment: .leading, spacing: 0) {
                    FilesSkeleton().frame(width: 150, height: 30)
                    FilesSkeleton().frame(height: 6).padding(.top, 14).padding(.bottom, 14)
                    ForEach([90.0, 60, 74], id: \.self) { w in
                        HStack { FilesSkeleton().frame(width: w, height: 9); Spacer(); FilesSkeleton().frame(width: 36, height: 9) }
                            .padding(.bottom, 9)
                    }
                    Text("Somando o tamanho das pastas principais.").font(.system(size: 11.5)).foregroundStyle(palette.faint).padding(.top, 3)
                }
                .accessibilityElement().accessibilityLabel("Medindo o armazenamento")
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("—").font(.system(size: 34, weight: .semibold)).foregroundStyle(palette.muted)
                    Text("sem leitura").font(.system(size: 13, weight: .medium)).foregroundStyle(palette.muted)
                }
                Text("O espaço livre aparece com o controle por Wi‑Fi configurado.")
                    .font(.system(size: 11.5)).foregroundStyle(palette.faint).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            }
        }
    }

    private var destinations: some View {
        let folder = files.receivedDirectory
        return VStack(alignment: .leading, spacing: 0) {
            label("Onde salvar").padding(.bottom, 10)
            place(icon: "laptopcomputer", title: "Recebidos no Mac", path: receivedFolderShown)
            HStack(spacing: 2) {
                Button("Mostrar") { NSWorkspace.shared.open(folder) }
                Button("Alterar…") { chooseReceivedFolder() }
                if folder.standardizedFileURL != NexusModel.defaultInbox.standardizedFileURL {
                    Button("Usar a padrão") { model.setReceivedFolder(nil) }
                }
            }
            .buttonStyle(FilesButtonStyle(kind: .quiet))
            .padding(.leading, 22).padding(.top, 4).padding(.bottom, 12)
            place(icon: "iphone", title: "Enviados ao \(phoneName)", path: "Download/MasterSync")
        }
    }

    private func place(icon: String, title: String, path: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 13)).foregroundStyle(palette.muted).frame(width: 18).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 11.5)).foregroundStyle(palette.muted)
                Text(path).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle).help(path)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func chooseReceivedFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Usar esta pasta"
        panel.message = "Escolha onde guardar os arquivos recebidos do celular."
        panel.directoryURL = files.receivedDirectory
        if panel.runModal() == .OK, let url = panel.url { model.setReceivedFolder(url) }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 0) {
            label("Ao transferir").padding(.bottom, 4)
            optionRow("Abrir ao receber", "Abre o arquivo assim que chega no Mac", isOn: $model.openOnReceive)
            optionRow("Compactar pastas", "Pastas viajam como .zip", isOn: $model.compressFolders)
        }
    }

    private func optionRow(_ title: String, _ subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(subtitle).font(.system(size: 11.5)).foregroundStyle(palette.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            FilesSwitch(isOn: isOn, label: title)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { isOn.wrappedValue.toggle() }
    }
}

// MARK: Pieces

/// A transfer that just ended, as the bridge tells it.
struct FilesEvent: Equatable {
    enum Kind { case done, failed }
    let kind: Kind
    let name: String
    let sending: Bool
    let size: Int64
    let fraction: Double
    let reason: String?
    let url: URL?
    let peer: String
}

enum FileGlyph {
    static func symbol(for name: String) -> String {
        let ext = (name as NSString).pathExtension.lowercased()
        guard let type = UTType(filenameExtension: ext) else { return "doc" }
        if type.conforms(to: .image) { return "photo" }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return "film" }
        if type.conforms(to: .audio) { return "music.note" }
        if type.conforms(to: .archive) || ext == "zip" { return "doc.zipper" }
        if type.conforms(to: .pdf) { return "doc.richtext" }
        if type.conforms(to: .presentation) { return "rectangle.on.rectangle" }
        if type.conforms(to: .spreadsheet) { return "tablecells" }
        if type.conforms(to: .text) || type.conforms(to: .compositeContent) { return "doc.text" }
        return "doc"
    }
}

/// One transfer: a glyph with its direction, name, where it went, and its actions. Quiet until hovered, like Finder.
private struct TransferLine: View {
    let row: TransferRow
    let last: Bool
    let canResend: Bool
    let resend: (URL) -> Void
    let remove: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false

    var body: some View {
        let palette = NexusPalette(scheme: scheme)
        let sent = row.direction == .sent
        let exists = row.url.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: FileGlyph.symbol(for: row.name)).font(.system(size: 15))
                    .frame(width: 34, height: 34)
                    .background(palette.panel, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Image(systemName: sent ? "arrow.up.right" : "arrow.down.left").font(.system(size: 7.5, weight: .heavy))
                    .frame(width: 15, height: 15).background(palette.canvas, in: Circle()).offset(x: 3, y: 3)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(row.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                if let fraction = row.fraction {
                    GeometryReader { bar in
                        let x = bar.size.width * fraction
                        ZStack(alignment: .leading) {
                            Capsule().fill(palette.track).frame(height: 2)
                            Capsule().fill(palette.ink).frame(width: x, height: 2)
                            RoundedRectangle(cornerRadius: 2).fill(palette.ink).frame(width: 8, height: 8)
                                .background(Circle().fill(palette.ink.opacity(0.12)).frame(width: 14, height: 14))
                                .offset(x: max(0, x - 4))
                        }
                        .frame(maxHeight: .infinity)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: fraction)
                    }
                    .frame(maxWidth: 300).frame(height: 12)
                    .accessibilityHidden(true)
                } else {
                    HStack(spacing: 6) {
                        Text(sent ? "Enviado ao \(row.deviceName)" : "Recebido do \(row.deviceName)")
                        Circle().fill(palette.faint).frame(width: 2.5, height: 2.5)
                        Text(TransferRows.sizeText(row.size))
                        if let date = row.date {
                            Circle().fill(palette.faint).frame(width: 2.5, height: 2.5)
                            Text(date.formatted(date: .omitted, time: .shortened))
                        }
                    }
                    .font(.system(size: 12)).foregroundStyle(palette.muted).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let fraction = row.fraction {
                Text(row.verifying ? "Verificando…" : "\(Int(fraction * 100))%")
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced)).monospacedDigit()
            } else if let url = row.url {
                HStack(spacing: 2) {
                    if hovered {
                        icon("folder", "Mostrar no Finder", enabled: exists) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        if sent { icon("arrow.counterclockwise", "Enviar de novo", enabled: exists && canResend) { resend(url) } }
                        icon("xmark", sent ? "Tirar da lista" : "Mover para o Lixo", enabled: true, action: remove)
                    }
                    Button("Abrir") { NSWorkspace.shared.open(url) }
                        .buttonStyle(FilesButtonStyle(kind: .secondary, small: true)).disabled(!exists)
                        .help(exists ? "Abrir \(row.name)" : "O arquivo não está mais neste Mac")
                }
            }
        }
        .padding(.vertical, 10).padding(.horizontal, 8)
        .background(hovered ? palette.panel : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(alignment: .bottom) { if !last && !hovered { Rectangle().fill(palette.line).frame(height: 1).padding(.horizontal, 8) } }
        .padding(.horizontal, -8)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .contextMenu {
            if let url = row.url {
                Button("Abrir") { NSWorkspace.shared.open(url) }.disabled(!exists)
                Button("Mostrar no Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }.disabled(!exists)
                if sent { Button("Enviar de novo") { resend(url) }.disabled(!exists || !canResend) }
                Divider()
                Button(sent ? "Tirar da lista" : "Mover para o Lixo", action: remove)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.fraction.map { "\(row.name), \(Int($0 * 100)) por cento" }
                            ?? "\(row.name), \(sent ? "enviado" : "recebido"), \(TransferRows.sizeText(row.size))")
        .accessibilityAction(named: "Mostrar no Finder") { if let url = row.url { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
        .accessibilityAction(named: sent ? "Tirar da lista" : "Mover para o Lixo") { if row.url != nil { remove() } }
    }

    private func icon(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12.5)).frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(FilesButtonStyle(kind: .quiet)).disabled(!enabled).accessibilityLabel(label).help(label)
    }
}

/// A folder of the phone, Finder-like: a large outline glyph, its name and how many items it holds.
private struct FolderTile: View {
    let name: String
    let icon: String
    let count: String?
    let open: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    var body: some View {
        let palette = NexusPalette(scheme: scheme)
        Button(action: open) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon).font(.system(size: 24, weight: .light)).frame(height: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(name).font(.system(size: 15, weight: .semibold)).tracking(-0.2).lineLimit(1)
                    Text(count ?? " ").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.muted)
                }
            }
            .padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(hovered && enabled ? palette.panel : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .foregroundStyle(palette.ink)
        .opacity(enabled ? 1 : 0.45)
        .onHover { hovered = $0 }
        .accessibilityLabel(count.map { "\(name), \($0)" } ?? name)
    }
}

/// A placeholder block that shimmers while the phone is being read (still under reduced motion).
struct FilesSkeleton: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = NexusPalette(scheme: scheme)
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let phase = reduceMotion ? 0.5 : (timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6)) / 1.6
            GeometryReader { box in
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(LinearGradient(stops: [.init(color: palette.panel, location: 0),
                                                 .init(color: palette.track, location: 0.5),
                                                 .init(color: palette.panel, location: 1)],
                                         startPoint: UnitPoint(x: -1 + 2 * phase, y: 0), endPoint: UnitPoint(x: 2 * phase, y: 0)))
                    .frame(width: box.size.width, height: box.size.height)
            }
        }
        .accessibilityHidden(true)
    }
}
