import AppKit
import Combine
import NexusCore
import SwiftUI

/// A photo or video for the "Fotos recentes" strip: its small picture, or the file it comes from.
struct OverviewPhoto: Identifiable {
    let id: String
    var image: NSImage?
    var isVideo = false
}

struct OverviewData {
    var name: String
    var active: Bool
    var battery: Int?
    var charging: Bool
    var controls: [QuickControl]
    var notices: [NotificationSync.Notice]
    var recent: [OverviewPhoto]
    var pins: [AndroidApp] = []
    var pinIcons: [String: NSImage] = [:]
    var connecting = false
    var startingNetwork = false
    var sculpture = EditorialSculptureState()
    /// Where the phone's sound comes out now, and whether the choice can be changed right now.
    var audioOutput: MediaOutput = .phone
    var audioBusy = false
    var audioLocked = false
}

/// What each part does. A nil action leaves its button dimmed, with its hint shown instead of its caption.
struct OverviewActions {
    var control: (() -> Void)?
    var openApp: (AndroidApp) -> Void = { _ in }
    var openApps: () -> Void = {}
    var sendFile: (() -> Void)?
    var photo: (() -> Void)?
    var scan: (() -> Void)?
    var sendFileHint = ""
    var photoHint = ""
    var scanHint = ""
    var pressControl: (QuickControl.Kind) -> Void = { _ in }
    var chooseOutput: (MediaOutput) -> Void = { _ in }
    var openNotifications: () -> Void = {}
    /// Removes one notification / all of this phone's notifications.
    var discardNotice: (NotificationSync.Notice) -> Void = { _ in }
    var clearNotices: () -> Void = {}
    var openGallery: () -> Void = {}
    /// Asks the phone for a photo's small picture when its tile shows.
    var needsThumbnail: (String) -> Void = { _ in }
    /// Files dropped on the screen; nil when the phone cannot receive files.
    var dropFiles: (([URL]) -> Bool)?
}

/// The home screen: the phone with its six buttons, what is happening on it now (notifications), and its latest photos.
struct OverviewScreen: View {
    let data: OverviewData
    let actions: OverviewActions
    /// Things the design has no place for but the app keeps here (battery alert, connect button, feedback).
    let extras: AnyView
    var availableWidth: CGFloat? = nil
    var availableHeight: CGFloat? = nil
    var sculptureEntrance: SculptureEntrance? = nil
    var sculptureEvents: AnyPublisher<SculptureEvent, Never>? = nil
    @Environment(\.colorScheme) private var scheme
    // Starts narrow: until the probe reports the real width, nothing can be wider than its container.
    @State private var width: CGFloat = 0
    @State private var targetingDrop = false
    @State private var sculptureVisible = true

    private var palette: NexusPalette { NexusPalette(scheme: scheme) }
    private let contentLimit: CGFloat = 1380
    private var layoutWidth: CGFloat { min(availableWidth ?? width, contentLimit) }
    private var desktop: Bool { layoutWidth >= 700 }
    private var generous: Bool { layoutWidth >= 980 }
    private var short: Bool { (availableHeight ?? 750) < 470 }
    private var noticeRowHeight: CGFloat { short ? 44 : 58 }

    // Short windows give the stage less height while keeping the controls at their normal scale.
    private var stageHeight: CGFloat {
        let byWidth = 236 + max(0, layoutWidth - 728) * 0.46
        let byHeight = (availableHeight ?? 750) * (short ? 0.56 : 0.49) + (short ? 0 : 20)
        return desktop ? min(342, byWidth, byHeight) : 182
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidthProbe(width: $width)
            VStack(alignment: .leading, spacing: short ? 8 : 18) {
                header
                pinned
                if availableHeight != nil, desktop {
                    // The last row gets only the height left by the hero and pins.
                    GeometryReader { activity in
                        recentActivity(height: activity.size.height, width: activity.size.width)
                    }
                } else {
                    recentActivity(height: nil, width: layoutWidth)
                }
            }
            .frame(maxWidth: contentLimit)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(FileDropModifier(accept: actions.dropFiles, targeting: $targetingDrop))
        .overlay {
            if targetingDrop {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                    .background(palette.accentSurface.opacity(0.6), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay { Label("Solte para enviar ao \(data.name)", systemImage: "arrow.up.circle").font(.headline).foregroundStyle(palette.accent) }
                    .allowsHitTesting(false)
            }
        }
    }

    private func recentActivity(height: CGFloat?, width: CGFloat) -> some View {
        let spacing: CGFloat = generous ? 36 : 24
        let columns = desktop ? AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
        let sectionWidth = desktop ? (width - spacing) / 2 : width
        return columns {
            recentNotices(height: height).frame(maxWidth: .infinity, alignment: .topLeading)
            recentPhotos(height: height, width: sectionWidth).frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder private var header: some View {
        let spacing: CGFloat = generous ? 32 : 16
        if desktop {
            // Matching side columns keep the sculpture on the window's centerline.
            let side = min(390, max(212, (layoutWidth - 2 * spacing) * 0.295))
            HStack(alignment: .top, spacing: spacing) {
                deviceInformation.frame(width: side, alignment: .leading).padding(.top, short ? 4 : generous ? 27 : 12)
                sculpture
                commands.frame(width: side, alignment: .leading).padding(.top, short ? 4 : generous ? 27 : 12)
            }
            .padding(.vertical, short ? 4 : generous ? 16 : 10)
        } else {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: spacing) {
                    deviceInformation.frame(maxWidth: .infinity, alignment: .leading)
                    sculpture
                }
                commands
            }
            .padding(.vertical, 10)
        }
    }

    private var sculpture: some View {
        EditorialSculpture(state: data.sculpture, launch: sculptureEntrance, events: sculptureEvents,
                           withinViewport: sculptureVisible)
            .frame(maxWidth: .infinity)
            .frame(height: stageHeight)
            .onGeometryChange(for: Bool.self) { geometry in
                guard let availableHeight else { return true }
                let frame = geometry.frame(in: .named(SculptureViewport.scroll))
                return SculptureViewport.isVisible(frame, height: availableHeight)
            } action: { sculptureVisible = $0 }
    }

    private var deviceInformation: some View {
        VStack(alignment: .leading, spacing: short ? 5 : 11) {
            Text(data.name)
                .font(.system(size: short ? 35 : generous ? 56 : desktop ? 43 : 36, weight: .bold))
                .tracking(generous ? -1.9 : -1.35).lineLimit(short ? 1 : 2).minimumScaleFactor(0.78)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 7) {
                Label(data.active ? "Conectado pela rede local" : data.connecting ? "Conectando…" : data.startingNetwork ? "Ativando rede local…" : "Desconectado",
                      systemImage: "wifi")
                    .lineLimit(1).minimumScaleFactor(0.86)
                if data.active {
                    Circle().fill(EditorialAccent.green.color(in: scheme))
                        .frame(width: 7, height: 7).accessibilityHidden(true)
                }
            }
            .font(.system(size: generous ? 16 : 14, weight: .medium))
            .foregroundStyle(palette.muted)
            if data.active, let battery = data.battery { batteryIndicator(battery) }
            if let transfer = data.sculpture.transfer {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(transfer.name).lineLimit(1).help(transfer.name)
                        Spacer(minLength: 0)
                        Text(transfer.verifying ? "Verificando…" : "\(Int(transfer.fraction * 100))%")
                            .monospacedDigit().fixedSize()
                    }
                    GeometryReader { bar in
                        Capsule().fill(palette.track)
                            .overlay(alignment: .leading) {
                                Capsule().fill(palette.ink).frame(width: bar.size.width * CGFloat(transfer.fraction))
                            }
                    }
                    .frame(height: 3)
                    .accessibilityHidden(true)
                }
                .font(.system(size: 13))
                .accessibilityElement(children: .combine)
            }
            shortcuts.padding(.top, 4)
            extras
        }
    }

    private func batteryIndicator(_ reportedLevel: Int) -> some View {
        let level = min(100, max(0, reportedLevel))
        let tint = data.charging ? EditorialAccent.green.color(in: scheme) : palette.ink
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text("\(level)%").font(.system(size: short ? 29 : generous ? 41 : 34, weight: .semibold))
                    .tracking(-1).monospacedDigit()
                HStack(spacing: 5) {
                    Image(systemName: data.charging ? "bolt.fill" : "battery.75percent").foregroundStyle(tint)
                    Text(data.charging ? "Carregando" : "Bateria").foregroundStyle(palette.muted)
                }
                .font(.system(size: 13, weight: .medium))
            }
            // The fill uses the reported percentage, while the text remains readable at every level.
            GeometryReader { bar in
                Capsule().fill(palette.track)
                    .overlay(alignment: .leading) {
                        Capsule().fill(tint).frame(width: bar.size.width * CGFloat(level) / 100)
                    }
            }
            .frame(maxWidth: generous ? 276 : 196).frame(height: generous ? 7 : 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bateria \(level) por cento\(data.charging ? ", carregando" : "")")
    }

    private var pinned: some View {
        let capacity = max(0, Int((layoutWidth - 176) / 127))
        return HStack(spacing: 10) {
            pinnedTitle
            // Extra favorites remain available in Apps; this strip stays on one line.
            ForEach(data.pins.prefix(capacity)) { app in
                pinnedApp(app).frame(maxWidth: 117)
            }
            addPinnedApp
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pinnedTitle: some View {
        Text("Apps fixados").font(.system(size: short ? 16 : 18, weight: .semibold)).fixedSize().accessibilityAddTraits(.isHeader)
    }

    private var addPinnedApp: some View {
        Button(action: actions.openApps) {
            Image(systemName: "plus").font(.system(size: 15, weight: .medium))
                .frame(width: 34, height: 34)
                .background(palette.input, in: RoundedRectangle(cornerRadius: 9))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.line) }
                .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .help("Abrir apps para fixar")
        .accessibilityLabel("Abrir apps para fixar")
    }

    private func pinnedApp(_ app: AndroidApp) -> some View {
        let name = Wire.visible(app.label, limit: 70)
        return Button { actions.openApp(app) } label: {
            HStack(spacing: 8) {
                AppIcon(app: app, icon: data.pinIcons[app.id], size: 29)
                Text(name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            }
            .frame(maxWidth: 168, minHeight: short ? 32 : 40, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .foregroundStyle(palette.ink)
        .help(name)
        .accessibilityLabel("Abrir \(name)")
    }

    private var commands: some View {
        VStack(alignment: .leading, spacing: short ? 6 : 12) {
            Text("Controles rápidos").font(.system(size: generous ? 20 : 16, weight: .semibold)).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: generous ? 12 : 6), count: 3), spacing: generous ? 10 : 6) {
                ForEach(data.controls) { quickButton($0) }
            }
            audioSelector.padding(.top, 4)
        }
    }

    private func quickButton(_ control: QuickControl) -> some View {
        let accent: EditorialAccent = switch control.kind {
        case .dnd: .violet
        default: .blue
        }
        return Button { actions.pressControl(control.kind) } label: {
            VStack(spacing: short ? 2 : 5) {
                Image(systemName: control.icon).font(.system(size: short ? 15 : generous ? 21 : 18))
                    .foregroundStyle(control.kind == .ringer || control.kind == .torch || control.kind == .lock
                                     ? palette.ink : accent.color(in: scheme)).frame(height: short ? 16 : 22)
                Text(control.title).font(.system(size: short ? 11 : 12, weight: .medium))
                    .multilineTextAlignment(.center).lineLimit(2, reservesSpace: !generous)
            }
            .frame(maxWidth: .infinity, minHeight: short ? 44 : generous ? 66 : 57)
            .background(control.isOn ? palette.track : .clear, in: RoundedRectangle(cornerRadius: 11))
            .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(control.isOn ? palette.track : palette.line) }
            .contentShape(Rectangle())
        }
        // Keep the existing explanatory feedback when a control is unavailable.
        .buttonStyle(EditorialTabStyle())
        .foregroundStyle(palette.ink)
        .opacity(control.isEnabled ? 1 : 0.5)
        .help(control.disabledReason ?? control.subtitle)
        .accessibilityLabel(control.accessibilityLabel)
        .accessibilityAddTraits(control.isOn ? .isSelected : [])
    }

    /// Where the phone's sound comes out: on the phone itself, or on the Mac's speakers.
    private var audioSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Saída de áudio").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.muted)
            HStack(spacing: 3) {
                audioSegment("No Mac", "laptopcomputer", .mac)
                audioSegment("No celular", "iphone", .phone)
            }
            .padding(3)
            .background(palette.input, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.line) }
        }
        .opacity(data.active ? 1 : 0.5)
    }

    private func audioSegment(_ title: String, _ icon: String, _ target: MediaOutput) -> some View {
        let selected = data.audioOutput == target
        return Button { if !selected { actions.chooseOutput(target) } } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 13))
                    .foregroundStyle((target == .mac ? EditorialAccent.blue : .green)
                        .color(in: selected ? (scheme == .dark ? .light : .dark) : scheme))
                Text(title).font(.system(size: 13.5, weight: .semibold)).lineLimit(1).foregroundStyle(selected ? palette.canvas : palette.ink)
            }
            .frame(maxWidth: .infinity, minHeight: short ? 29 : generous ? 40 : 34)
            .background(selected ? palette.ink : .clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .disabled(data.audioBusy || data.audioLocked || !data.active)
        .help(data.audioLocked ? "O áudio está no controle remoto. Encerre-o para trocar a saída." : "Escolha onde o som do celular sai")
        .accessibilityLabel("Som \(title.lowercased())")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The device actions stay within a click of its connection and battery status.
    private var shortcuts: some View {
        let items: [(String, String, String, EditorialAccent, (() -> Void)?)] = [
            ("cursorarrow.rays", "Controlar", "Controle total", .blue, actions.control),
            ("arrow.up.doc", "Enviar arquivo", actions.sendFileHint, .green, actions.sendFile),
            ("camera", "Foto", actions.photoHint, .blue, actions.photo),
            ("document.viewfinder", "Digitalizar", actions.scanHint, .violet, actions.scan)
        ]
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
            ForEach(items.indices, id: \.self) { index in shortcut(items[index], primary: index == 0) }
        }
    }

    private func shortcut(_ item: (icon: String, label: String, hint: String, accent: EditorialAccent, action: (() -> Void)?),
                          primary: Bool) -> some View {
        Button { item.action?() } label: {
            HStack(spacing: 6) {
                Image(systemName: item.icon).font(.system(size: 15))
                    .foregroundStyle(item.accent.color(in: primary ? (scheme == .dark ? .light : .dark) : scheme))
                Text(item.label).font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(item.label.contains(" ") ? 2 : 1).minimumScaleFactor(0.88)
                    .foregroundStyle(primary ? palette.canvas : palette.ink)
            }
            .padding(.horizontal, generous ? 14 : 7).frame(maxWidth: .infinity, minHeight: short ? 34 : generous ? 48 : 40, alignment: .leading)
            .background(primary ? palette.ink : .clear, in: RoundedRectangle(cornerRadius: 11))
            .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(palette.track) }
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .disabled(item.action == nil)
        .opacity(item.action == nil ? 0.5 : 1)
        .help(item.hint.isEmpty ? item.label : item.hint)
    }

    // MARK: Now on the phone

    private func title(_ text: String, link: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(text).font(.system(size: short ? 16 : 20, weight: .semibold)).lineLimit(1).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            recentLink(link, action: action)
        }
    }

    private func recentLink(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(text)
                Image(systemName: "arrow.right").accessibilityHidden(true)
            }
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(palette.muted)
            .padding(.vertical, 4)
            .fixedSize()
        }
        .buttonStyle(EditorialTabStyle())
    }

    private var clearNotices: some View {
        Button("Limpar tudo", action: actions.clearNotices)
            .buttonStyle(EditorialTabStyle()).font(.system(size: 13, weight: .medium)).foregroundStyle(palette.muted)
            .accessibilityLabel("Limpar todas as notificações")
    }

    private func recentNotices(height: CGFloat?) -> some View {
        let inlineActions = generous || (short && desktop)
        let headingHeight: CGFloat = inlineActions || data.notices.isEmpty ? 28 : 52
        let limit = height.map { min(5, max(0, Int(($0 - headingHeight) / (noticeRowHeight + 1)))) } ?? 5
        return VStack(alignment: .leading, spacing: short ? 4 : 8) {
            if data.notices.isEmpty {
                title("Notificações recentes", link: "Ver todas", action: actions.openNotifications)
            } else if inlineActions {
                HStack(spacing: short ? 7 : 14) {
                    Text(short && layoutWidth < 860 ? "Notificações" : "Notificações recentes")
                        .font(.system(size: short ? 16 : 20, weight: .semibold)).lineLimit(1).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    clearNotices
                    recentLink("Ver todas", action: actions.openNotifications)
                }
            } else {
                title("Notificações recentes", link: "Ver todas", action: actions.openNotifications)
                clearNotices.frame(maxWidth: .infinity, alignment: .trailing)
            }
            if data.notices.isEmpty, height ?? 100 >= 50 {
                Text(data.active ? "Nenhuma notificação por enquanto." : "Conecte o celular para ver as notificações.")
                    .font(.system(size: 15)).foregroundStyle(palette.muted).padding(.vertical, short ? 4 : 12)
                    .frame(maxWidth: .infinity)
            }
            VStack(spacing: 0) {
                let notices = data.notices.prefix(limit)
                ForEach(notices) { notice in
                    if notice.id != notices.first?.id { Divider() }
                    noticeRow(notice)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func noticeRow(_ notice: NotificationSync.Notice) -> some View {
        HStack(alignment: .center, spacing: 10) {
            noticeButton(notice)
            Button { actions.discardNotice(notice) } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(palette.muted)
                    .frame(width: 30, height: 30).background(palette.panel2, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(EditorialTabStyle()).accessibilityLabel("Excluir notificação de \(notice.app)").help("Excluir")
        }
    }

    private func noticeButton(_ notice: NotificationSync.Notice) -> some View {
        let compact = desktop && layoutWidth < 860
        return Button { actions.openNotifications() } label: {
            HStack(alignment: .center, spacing: 12) {
                Group {
                    if let icon = notice.icon {
                        Image(nsImage: icon).resizable().scaledToFit().padding(5)
                    } else {
                        let source = notice.app.lowercased()
                        Image(systemName: source.contains("whatsapp") ? "message" : source.contains("agenda") ? "calendar" : source.contains("gmail") ? "envelope" : "bell")
                            .foregroundStyle((source.contains("whatsapp") ? EditorialAccent.green : source.contains("gmail") ? .coral : .blue).color(in: scheme))
                    }
                }
                .font(.system(size: 16))
                .frame(width: short ? 28 : 36, height: short ? 28 : 36)
                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(palette.line) }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(notice.title).font(.system(size: short ? 14 : 16, weight: .semibold)).lineLimit(1)
                        if !compact {
                            Text(notice.app).font(.system(size: 13)).foregroundStyle(palette.muted)
                                .lineLimit(1).frame(maxWidth: 118, alignment: .leading).layoutPriority(1)
                        }
                    }
                    if !notice.body.isEmpty {
                        Text(notice.body).font(.system(size: short ? 13 : 15)).foregroundStyle(palette.muted).lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    if compact { Text(notice.app).lineLimit(1).frame(width: 82, alignment: .trailing) }
                    Text(notice.date, style: .time).fixedSize()
                }
                .font(.system(size: 13)).foregroundStyle(palette.muted)
            }
            .frame(height: noticeRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorialTabStyle())
        .accessibilityLabel("\(notice.app): \(notice.title). \(notice.body)")
    }

    // MARK: Photos

    private func recentPhotos(height: CGFloat?, width: CGFloat) -> some View {
        let naturalHeight = max(36, (width - 20) / 3 / 1.23)
        let imageBudget = max(0, (height ?? (naturalHeight * 2 + 52)) - (short ? 32 : 42))
        let limit = imageBudget >= 2 * naturalHeight + 10 ? 5 : 3
        return VStack(alignment: .leading, spacing: short ? 4 : 12) {
            title("Fotos recentes", link: "Ver biblioteca", action: actions.openGallery)
            if data.recent.isEmpty, imageBudget >= 24 {
                Text("As fotos mais recentes do celular aparecem aqui.").font(.system(size: 15)).foregroundStyle(palette.muted)
                    .lineLimit(2)
            } else if imageBudget >= 32 {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(data.recent.prefix(limit)) { photo in
                        Button { actions.openGallery() } label: { tile(photo, height: min(naturalHeight, imageBudget)) }.buttonStyle(EditorialTabStyle())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func tile(_ photo: OverviewPhoto, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(palette.panel2)
            .frame(height: height)
            .overlay {
                if let image = photo.image { Image(nsImage: image).resizable().scaledToFill() }
                else { Image(systemName: photo.isVideo ? "play.circle.fill" : "photo").foregroundStyle(palette.faint) }
            }
            .overlay(alignment: .bottomTrailing) {
                if photo.isVideo {
                    Text("Vídeo").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 3).background(.black.opacity(0.55), in: Capsule()).padding(8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onAppear { actions.needsThumbnail(photo.id) }
            .accessibilityLabel(photo.isVideo ? "Vídeo recente" : "Foto recente")
    }
}

/// Lets files be dropped on the screen. Skipped in snapshot tests, where ImageRenderer cannot draw the drop target.
struct FileDropModifier: ViewModifier {
    let accept: (([URL]) -> Bool)?
    @Binding var targeting: Bool
    @Environment(\.nexusFlatBackdrop) private var snapshot

    func body(content: Content) -> some View {
        if snapshot {
            content
        } else {
            content.dropDestination(for: URL.self) { urls, _ in
                targeting = false
                return accept?(urls) ?? false
            } isTargeted: { targeting = $0 && accept != nil }
        }
    }
}
