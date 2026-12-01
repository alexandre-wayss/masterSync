import AppKit
import NexusCore
import SwiftUI

/// A focused photo and video stage with a filmstrip for the current library results.
struct GalleryViewer: View {
    @ObservedObject var gallery: GalleryModel
    @ObservedObject var files: FileTransfers
    let canTransfer: Bool
    /// The list the arrows move through (what the grid shows now).
    let items: [MediaEntry]
    let isFavorite: (MediaEntry) -> Bool
    let toggleFavorite: (MediaEntry) -> Void
    @Environment(\.colorScheme) private var scheme

    @State private var showsDetails = false
    @FocusState private var viewerFocused: Bool

    private var palette: NexusPalette { NexusPalette(scheme: scheme) }
    private var muted: Color { palette.muted }

    var body: some View {
        if let current = gallery.preview {
            VStack(spacing: 0) {
                toolbar(current)
                Divider()
                stage(current)
                Divider()
                filmstrip(current)
            }
            .frame(minWidth: 620, idealWidth: 980, minHeight: 450, idealHeight: 660)
            .background(palette.canvas)
            .foregroundStyle(palette.ink)
            .focusable()
            .focused($viewerFocused)
            .onAppear { viewerFocused = true }
            .onKeyPress(.leftArrow) { move(-1, from: current); return .handled }
            .onKeyPress(.rightArrow) { move(1, from: current); return .handled }
        }
    }

    private func toolbar(_ current: GalleryModel.Preview) -> some View {
        HStack(spacing: 10) {
            Button { gallery.preview = nil } label: { Image(systemName: "xmark") }
                .keyboardShortcut(.cancelAction).accessibilityLabel("Fechar").help("Fechar")
            Text(current.item.name)
                .font(.system(.callout, design: .monospaced).weight(.semibold))
                .lineLimit(1).truncationMode(.middle)
            if let position = GalleryNavigation.position(of: current.item.id, in: items) {
                Text(position).font(.caption.monospacedDigit()).foregroundStyle(muted).fixedSize()
            }
            Spacer(minLength: 4)
            primary(current)
            secondary("Copiar", "doc.on.doc", enabled: copyable(current)) { copy(current) }
            let favorite = isFavorite(current.item)
            secondary(favorite ? "Remover das favoritas" : "Favoritar", favorite ? "heart.fill" : "heart", enabled: true) {
                toggleFavorite(current.item)
            }
            Button { showsDetails.toggle() } label: { Image(systemName: "info.circle") }
                .accessibilityLabel("Informações").help("Informações")
                .popover(isPresented: $showsDetails, arrowEdge: .bottom) { details(current) }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private func filmstrip(_ current: GalleryModel.Preview) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 8) {
                    ForEach(items) { item in
                        let active = item.id == current.item.id
                        Button {
                            if !active { gallery.open(item) }
                            viewerFocused = true
                        } label: {
                            ZStack {
                                palette.ink.opacity(0.07)
                                if let image = gallery.thumbnails[item.id] {
                                    Image(nsImage: image).resizable().scaledToFill().frame(width: 56, height: 54)
                                } else {
                                    Image(systemName: item.mime.hasPrefix("image/") ? "photo" : "play.rectangle")
                                        .foregroundStyle(muted)
                                }
                            }
                            .frame(width: 56, height: 54)
                            .clipShape(.rect(cornerRadius: 4))
                            .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(active ? palette.ink : palette.line, lineWidth: active ? 2 : 1) }
                        }
                        .buttonStyle(.plain)
                        .disabled(!item.mime.hasPrefix("image/") && !canTransfer && !gallery.hasOriginal(item))
                        .accessibilityLabel(item.name)
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .help(item.name)
                        .onAppear { gallery.thumbnail(item.id) }
                        .id(item.id)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 74)
            }
            .onAppear { proxy.scrollTo(current.item.id, anchor: .center) }
            .onChange(of: current.item.id) { _, id in proxy.scrollTo(id, anchor: .center) }
        }
    }

    private func move(_ step: Int, from current: GalleryModel.Preview) {
        if let next = GalleryNavigation.neighbour(of: current.item.id, in: items, step: step) { gallery.open(next) }
    }

    // MARK: Stage

    private func stage(_ current: GalleryModel.Preview) -> some View {
        ZStack {
            content(current).padding(.horizontal, 58).padding(.vertical, 16)
            HStack {
                arrow("chevron.left", "Foto anterior", enabled: GalleryNavigation.neighbour(of: current.item.id, in: items, step: -1) != nil) {
                    move(-1, from: current)
                }
                Spacer()
                arrow("chevron.right", "Próxima foto", enabled: GalleryNavigation.neighbour(of: current.item.id, in: items, step: 1) != nil) {
                    move(1, from: current)
                }
            }.padding(.horizontal, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func arrow(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
                .frame(width: 40, height: 40).background(palette.ink.opacity(0.10), in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.25).accessibilityLabel(label)
    }

    @ViewBuilder private func content(_ current: GalleryModel.Preview) -> some View {
        switch current.content {
        case .image(let image):
            Image(nsImage: image).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel(current.item.name)
        case .original(let url):
            FilePreview(url: url).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        case .loading:
            VStack(spacing: 10) {
                if current.fromTransfer, let progress = files.progress.first(where: { $0.id == current.id }) {
                    ProgressView(value: progress.fraction) {
                        Text(progress.verifying ? "Verificando o arquivo…" : "Recebendo o original…")
                    }.frame(maxWidth: 300)
                } else {
                    ProgressView(current.fromTransfer ? "Preparando o original no Android…" : "Buscando a prévia…")
                }
            }.tint(palette.accent)
        case .failed(let reason):
            Label(reason, systemImage: "exclamationmark.circle").foregroundStyle(muted)
        }
    }

    // MARK: Details

    private func details(_ current: GalleryModel.Preview) -> some View {
        let item = current.item
        let date = (1...253_402_300_799).contains(item.at) ? Date(timeIntervalSince1970: Double(item.at)) : nil
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 2) {
                Text(date.map { $0.formatted(.dateTime.locale(Locale(identifier: "pt_BR")).day().month(.abbreviated)) } ?? "Sem data")
                    .font(.system(size: 17, weight: .bold))
                if let date {
                    Text(date.formatted(.dateTime.locale(Locale(identifier: "pt_BR")).hour().minute()))
                        .font(.system(size: 12.5)).foregroundStyle(muted)
                }
            }
            VStack(spacing: 0) {
                row("Tamanho", GalleryFormat.size(item.size))
                row("Tipo", item.mime)
                row("Álbum", item.album.isEmpty ? "—" : item.album)
            }
        }
        .padding(16)
        .frame(width: 250)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(muted)
            Spacer()
            Text(value).fontWeight(.medium).lineLimit(1)
        }
        .font(.system(size: 13)).padding(.vertical, 12)
        .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
    }

    @ViewBuilder private func primary(_ current: GalleryModel.Preview) -> some View {
        if case .original(let url) = current.content {
            actionButton("Mostrar no Finder", "folder", prominent: true, enabled: true) {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        } else {
            actionButton("Salvar no Mac", "arrow.down.to.line", prominent: true, enabled: canTransfer && !current.fromTransfer) {
                gallery.download(current.item, open: true)
            }
        }
    }

    private func secondary(_ title: String, _ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        actionButton(title, symbol, prominent: false, enabled: enabled, action: action)
    }

    private func actionButton(_ title: String, _ symbol: String, prominent: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .foregroundStyle(prominent ? palette.accent : palette.ink)
        }
        .disabled(!enabled)
        .accessibilityLabel(title)
        .help(title)
    }

    private func copyable(_ current: GalleryModel.Preview) -> Bool {
        switch current.content {
        case .image, .original: true
        default: false
        }
    }

    private func copy(_ current: GalleryModel.Preview) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch current.content {
        case .image(let image): pasteboard.writeObjects([image])
        case .original(let url): pasteboard.writeObjects([url as NSURL])
        default: break
        }
    }
}
