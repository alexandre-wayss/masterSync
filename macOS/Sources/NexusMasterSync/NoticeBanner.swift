import AppKit
import Combine
import SwiftUI

/// Which kind of banner an Android notification gets on the Mac.
enum NoticeStyle: String, CaseIterable {
    case system, custom

    init(stored: String?) { self = stored.flatMap(NoticeStyle.init(rawValue:)) ?? .system }

    var title: String {
        switch self {
        case .system: "Padrão do macOS"
        case .custom: "Personalizado"
        }
    }
}

/// The notices showing in the corner card: newest first, at most `limit`, one entry per id.
struct NoticeBannerQueue {
    let limit: Int
    private(set) var ids: [String] = []
    /// The card whose reply field is open: it stays until the reply is sent or cancelled.
    private(set) var replyingID: String?

    init(limit: Int) { self.limit = limit }

    var isEmpty: Bool { ids.isEmpty }

    mutating func add(_ id: String) {
        ids.removeAll { $0 == id }
        ids.insert(id, at: 0)
        if ids.count > limit { ids.removeLast(ids.count - limit) }
    }

    mutating func remove(_ id: String) {
        ids.removeAll { $0 == id }
        if replyingID == id { replyingID = nil }
    }

    mutating func beginReply(_ id: String) { replyingID = id }
    mutating func endReply() { replyingID = nil }
    func shouldExpire(_ id: String) -> Bool { replyingID != id }
}

/// Where on the screen the cards appear.
enum NoticeBannerPosition: String, CaseIterable {
    case topLeft, topCenter, topRight, bottomLeft, bottomCenter, bottomRight

    init(stored: String?) { self = stored.flatMap(NoticeBannerPosition.init(rawValue:)) ?? .topRight }

    var title: String {
        switch self {
        case .topLeft: "Superior esquerdo"
        case .topCenter: "Centro do topo"
        case .topRight: "Superior direito"
        case .bottomLeft: "Inferior esquerdo"
        case .bottomCenter: "Centro de baixo"
        case .bottomRight: "Inferior direito"
        }
    }

    var isTop: Bool { [.topLeft, .topCenter, .topRight].contains(self) }

    /// The screen edge a card slides in from: the side for corners, the top or bottom for the centre.
    var edge: Edge {
        switch self {
        case .topLeft, .bottomLeft: .leading
        case .topRight, .bottomRight: .trailing
        case .topCenter: .top
        case .bottomCenter: .bottom
        }
    }
}

/// The sound a card plays when it appears.
enum NoticeSound: String, CaseIterable {
    case none, glass, pop, purr, tink, submarine

    init(stored: String?) { self = stored.flatMap(NoticeSound.init(rawValue:)) ?? .glass }

    var title: String {
        switch self {
        case .none: "Sem som"
        case .glass: "Vidro"
        case .pop: "Pop"
        case .purr: "Ronrom"
        case .tink: "Tink"
        case .submarine: "Submarino"
        }
    }

    /// The macOS system sound behind each choice.
    var systemName: String? {
        switch self {
        case .none: nil
        case .glass: "Glass"
        case .pop: "Pop"
        case .purr: "Purr"
        case .tink: "Tink"
        case .submarine: "Submarine"
        }
    }

    @MainActor func play() {
        guard let systemName else { return }
        NSSound(named: NSSound.Name(systemName))?.play()
    }
}

/// Where the cards go on the screen the person is looking at, always fully inside it.
enum NoticeBannerPlacement {
    static func frame(size: CGSize, in screen: CGRect, position: NoticeBannerPosition = .topRight) -> CGRect {
        let width = min(size.width, max(0, screen.width - 16))
        let height = min(size.height, max(0, screen.height - 24))
        let x: CGFloat
        switch position {
        case .topLeft, .bottomLeft: x = screen.minX + 16
        case .topCenter, .bottomCenter: x = screen.midX - width / 2
        case .topRight, .bottomRight: x = screen.maxX - width - 16
        }
        let y = position.isTop ? screen.maxY - height - 12 : screen.minY + 12
        let lastX = max(screen.minX + 8, screen.maxX - width - 8)
        return CGRect(x: min(max(screen.minX + 8, x), lastX),
                      y: max(screen.minY + 8, min(y, screen.maxY - height)), width: width, height: height)
    }

    /// Where the stack waits just outside the screen before sliding in (and goes when it leaves): past the side edge for
    /// the corners, above or below the screen for the centre.
    static func offscreen(_ frame: CGRect, screen: CGRect, position: NoticeBannerPosition) -> CGRect {
        switch position.edge {
        case .leading: frame.offsetBy(dx: screen.minX - frame.maxX - 8, dy: 0)
        case .trailing: frame.offsetBy(dx: screen.maxX - frame.minX + 8, dy: 0)
        case .top: frame.offsetBy(dx: 0, dy: screen.maxY - frame.minY + 8)
        case .bottom: frame.offsetBy(dx: 0, dy: screen.minY - frame.maxY - 8)
        }
    }

    /// The screen under the pointer, else the fallback (the main screen is only where the key window is).
    static func screen(containing point: CGPoint, among screens: [CGRect], fallback: CGRect) -> CGRect {
        screens.first { $0.contains(point) } ?? fallback
    }
}

enum NoticeReplyDraft {
    /// The phone accepts replies of up to 1024 bytes.
    static func canSend(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.utf8.count <= 1024
    }
}

@MainActor
final class NoticeBannerState: ObservableObject {
    @Published var items: [NotificationSync.Notice] = []
    @Published var replying: String?
    @Published var draft = ""
    @Published var position = NoticeBannerPosition.topRight
    /// When each card's countdown last started (it restarts after a reply is cancelled).
    @Published var started: [String: Date] = [:]
    var seconds: Double = 7
    /// Off: cards appear and go without sliding or fading.
    @Published var animated = true
    @Published var schemeOverride: ColorScheme?
    var open: (NotificationSync.Notice) -> Void = { _ in }
    var close: (String) -> Void = { _ in }
    var beginReply: (String) -> Void = { _ in }
    var cancelReply: () -> Void = {}
    var send: (NotificationSync.Notice, String) -> Void = { _, _ in }
}

/// The thin bar under a card that empties until the card goes away by itself.
private struct NoticeCountdown: View {
    let started: Date
    let seconds: Double
    let color: Color
    @State private var left: CGFloat = 1

    var body: some View {
        GeometryReader { area in
            Capsule().fill(color).frame(width: area.size.width * left)
        }
        .frame(height: 2.5)
        .onAppear {
            let remaining = max(0, min(seconds, seconds - Date.now.timeIntervalSince(started)))
            left = remaining / max(seconds, 0.001)
            withAnimation(.linear(duration: remaining)) { left = 0 }
        }
    }
}

struct NoticeBannerView: View {
    @ObservedObject var state: NoticeBannerState
    /// A copy used only to measure the cards: it does not stretch to fill the panel.
    var measuring = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focusedReply: String?

    /// The newest card sits nearest the screen edge the stack is pinned to.
    private var ordered: [NotificationSync.Notice] { state.position.isTop ? state.items : state.items.reversed() }

    private var alignment: Alignment {
        switch state.position {
        case .topLeft: .topLeading
        case .topCenter: .top
        case .topRight: .topTrailing
        case .bottomLeft: .bottomLeading
        case .bottomCenter: .bottom
        case .bottomRight: .bottomTrailing
        }
    }

    private var motion: Bool { state.animated && !reduceMotion }

    var body: some View {
        Group {
            if measuring { stack.fixedSize(horizontal: false, vertical: true) }
            else {
                // Keep the stack anchored while the panel grows to fit a reply.
                stack.fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
                    .onChange(of: state.replying) { _, id in focusedReply = id }
            }
        }
        .environment(\.colorScheme, state.schemeOverride ?? scheme)
    }

    private var stack: some View {
        let palette = NexusPalette(scheme: state.schemeOverride ?? scheme)
        return VStack(spacing: 10) {
            ForEach(ordered) { notice in
                card(notice, palette)
                    .transition(motion ? .asymmetric(
                        insertion: .move(edge: state.position.edge).combined(with: .opacity),
                        removal: .opacity) : .identity)
            }
        }
        .padding(14)
        .foregroundStyle(palette.ink)
        .animation(motion ? .easeOut(duration: 0.24) : nil, value: state.items.map(\.id))
        .animation(motion ? .easeOut(duration: 0.18) : nil, value: state.replying)
    }

    private func card(_ notice: NotificationSync.Notice, _ palette: NexusPalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let isChat = notice.group == NotificationSync.chatGroup
        let accent = EditorialAccent.section(isChat ? .conversation : .notifications).color(in: state.schemeOverride ?? scheme)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Button {
                        guard state.replying == nil else { return }
                        state.open(notice)
                        state.close(notice.id)
                    } label: {
                        HStack(alignment: .top, spacing: 11) {
                            sourceIcon(notice, tint: accent, palette: palette)
                            message(notice, palette: palette)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorialTabStyle())
                    .accessibilityHint("Abre a notificação no masterSync")
                    .disabled(state.replying != nil)

                    Button { state.close(notice.id) } label: {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.muted)
                            .frame(width: 26, height: 26)
                            .background(palette.input, in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorialTabStyle())
                    .accessibilityLabel("Fechar aviso de \(notice.app)")
                    .help("Fechar aviso")
                }

                if notice.canReply {
                    Divider()
                    replyArea(notice, palette)
                }
            }
            .padding(13)

            if state.replying != notice.id, motion, let started = state.started[notice.id] {
                NoticeCountdown(started: started, seconds: state.seconds, color: accent)
                    .id(started)
                    .background(palette.line)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: 360, alignment: .leading)
        .background(palette.canvas, in: shape)
        .overlay { shape.strokeBorder(palette.track).allowsHitTesting(false) }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.22), radius: 10, y: 5)
        .accessibilityElement(children: .contain)
    }

    private func sourceIcon(_ notice: NotificationSync.Notice, tint: Color, palette: NexusPalette) -> some View {
        Group {
            if let icon = notice.icon {
                Image(nsImage: icon).resizable().scaledToFit().padding(4)
            } else {
                Image(systemName: notice.group == NotificationSync.chatGroup ? "bubble.left.and.bubble.right" : "bell")
                    .font(.system(size: 17, weight: .medium)).foregroundStyle(tint)
            }
        }
        .frame(width: 37, height: 37)
        .background(palette.input, in: RoundedRectangle(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.line) }
        .accessibilityHidden(true)
    }

    private func message(_ notice: NotificationSync.Notice, palette: NexusPalette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(notice.app).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(notice.date, style: .time).font(.system(size: 11, weight: .medium))
                    .monospacedDigit().fixedSize()
            }
            .foregroundStyle(palette.muted)

            Text(notice.title).font(.system(size: 16, weight: .semibold))
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            if !notice.body.isEmpty {
                Text(notice.body).font(.system(size: 13)).foregroundStyle(palette.muted)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func replyArea(_ notice: NotificationSync.Notice, _ palette: NexusPalette) -> some View {
        if state.replying == notice.id {
            HStack(spacing: 8) {
                TextField("Responder…", text: $state.draft)
                    .textFieldStyle(.plain).font(.system(size: 13))
                    .padding(.horizontal, 9).frame(height: 32)
                    .background(palette.input, in: RoundedRectangle(cornerRadius: 7))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(focusedReply == notice.id ? palette.ink : palette.track)
                    }
                    .focused($focusedReply, equals: notice.id)
                    .onSubmit { submit(notice) }

                let canSend = NoticeReplyDraft.canSend(state.draft)
                Button { submit(notice) } label: {
                    Text("Enviar").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.canvas).padding(.horizontal, 10).frame(height: 32)
                        .background(palette.ink, in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                }
                .buttonStyle(EditorialTabStyle())
                .opacity(canSend ? 1 : 0.45)
                .disabled(!canSend)
                Button { state.cancelReply() } label: {
                    Image(systemName: "xmark").frame(width: 26, height: 30).contentShape(Rectangle())
                }
                .buttonStyle(EditorialTabStyle())
                .foregroundStyle(palette.muted)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Cancelar resposta")
                .help("Cancelar resposta")
            }
        } else {
            Button {
                state.draft = ""
                state.beginReply(notice.id)
            } label: {
                Label("Responder", systemImage: "arrowshape.turn.up.left")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 8).frame(minHeight: 27)
                    .background(palette.input, in: RoundedRectangle(cornerRadius: 7))
                    .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(palette.line) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(EditorialTabStyle())
            .disabled(state.replying != nil)
        }
    }

    private func submit(_ notice: NotificationSync.Notice) {
        guard NoticeReplyDraft.canSend(state.draft) else { return }
        state.send(notice, state.draft)
    }
}

/// A panel that never activates the app but can take the keyboard, so the reply field can be typed in.
private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Android notifications (and chat messages) as cards on screen, above every app: the phone app's own icon, no macOS banner.
/// The stack slides in from outside the screen edge it is pinned to, and out again when the last card goes (unless
/// animations are off), with the chosen sound.
@MainActor
final class NoticeBannerController {
    private let state = NoticeBannerState()
    private var queue = NoticeBannerQueue(limit: 3)
    private var shown: [String: NotificationSync.Notice] = [:]
    private var timers: [String: Task<Void, Never>] = [:]
    private var panel: NSPanel?
    private var hosting: NSHostingView<NoticeBannerView>?
    private lazy var measure: NSHostingView<NoticeBannerView> = {
        let view = NSHostingView(rootView: NoticeBannerView(state: state, measuring: true))
        view.frame.size.width = Self.width
        return view
    }()
    private var replyWatcher: AnyCancellable?
    /// The panel is sliding out; a new card arriving meanwhile brings it straight back.
    private var hiding = false
    /// How long a card stays before it goes away by itself.
    var seconds: Double = 7 { didSet { state.seconds = seconds } }
    var sound = NoticeSound.glass
    var animated = true { didSet { state.animated = shouldAnimate } }
    var theme: String = "system" {
        didSet {
            guard theme != oldValue else { return }
            state.schemeOverride = theme == "dark" ? .dark : theme == "light" ? .light : nil
            fit(animated: false)
        }
    }
    private var shouldAnimate: Bool { animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// The screen the stack is on now: it slides in from, and out past, this screen's edge.
    private var screenFrame: CGRect = .zero
    var position = NoticeBannerPosition.topRight {
        didSet {
            guard position != oldValue else { return }
            state.position = position
            fit(animated: true)
        }
    }

    /// The width of the panel: a card plus room for its shadow.
    private static let width: CGFloat = 388

    init(open: @escaping (NotificationSync.Notice) -> Void, reply: @escaping (NotificationSync.Notice, String) -> Void) {
        state.open = open
        state.close = { [weak self] id in self?.close(id) }
        state.beginReply = { [weak self] id in
            guard let self else { return }
            queue.beginReply(id)
            state.replying = id
            panel?.makeKey()
        }
        state.cancelReply = { [weak self] in self?.endReply() }
        // The reply field makes the card taller: fit the window again once SwiftUI has laid it out.
        replyWatcher = state.$replying.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.fit(animated: true) }
        }
        state.send = { [weak self] notice, text in
            reply(notice, text)
            self?.close(notice.id)
        }
    }

    private func endReply() {
        let id = queue.replyingID
        queue.endReply()
        state.replying = nil
        state.draft = ""
        if let id, shown[id] != nil { startTimer(id) }
    }

    func show(_ notice: NotificationSync.Notice) {
        state.animated = shouldAnimate
        sound.play()
        queue.add(notice.id)
        shown[notice.id] = notice
        startTimer(notice.id)
        refresh()
    }

    /// A sample card, so the person can see the style and the position they chose.
    func preview() {
        show(NotificationSync.Notice(id: "preview." + UUID().uuidString, peer: "", remoteID: "", app: "masterSync",
                                     group: NoticeBannerController.previewGroup, title: "Exemplo de aviso",
                                     body: "É assim que as notificações do celular e as mensagens da Conversa aparecem.",
                                     date: .now, canReply: false, canDismiss: false, icon: nil))
    }

    static let previewGroup = "mastersync.preview"

    private func startTimer(_ id: String) {
        timers[id]?.cancel()
        state.started[id] = .now
        timers[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(self?.seconds ?? 7))
            guard !Task.isCancelled, let self, queue.shouldExpire(id) else { return }
            close(id)
        }
    }

    private func close(_ id: String) {
        timers[id]?.cancel()
        timers[id] = nil
        shown[id] = nil
        state.started[id] = nil
        queue.remove(id)
        if queue.replyingID == nil { state.replying = nil; state.draft = "" }
        refresh()
    }

    private func refresh() {
        state.items = queue.ids.compactMap { shown[$0] }
        guard !state.items.isEmpty else { hide(); return }
        let panel = panel ?? makePanel()
        self.panel = panel
        if !panel.isVisible || hiding {
            hiding = false
            // SwiftUI lays the new cards out on the next turn; measure then, and slide in from the edge.
            DispatchQueue.main.async { [weak self] in self?.appear(panel) }
        } else {
            fit(animated: true)
            // A removed card animates away first; shrink the window once it is gone.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.fit(animated: true) }
        }
    }

    private func appear(_ panel: NSPanel) {
        guard !state.items.isEmpty, let target = targetFrame() else { return }
        guard shouldAnimate else {
            panel.alphaValue = 1
            panel.setFrame(target, display: true)
            panel.orderFrontRegardless()
            return
        }
        if !panel.isVisible {
            // Waits just outside the screen, then slides in.
            panel.alphaValue = 0
            panel.setFrame(NoticeBannerPlacement.offscreen(target, screen: screenFrame, position: position), display: false)
            panel.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.32
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(target, display: true)
        }
    }

    private func hide() {
        guard let panel, panel.isVisible, !hiding else { return }
        guard shouldAnimate else { panel.orderOut(nil); return }
        hiding = true
        let away = NoticeBannerPlacement.offscreen(panel.frame, screen: screenFrame, position: position)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.20
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.75, 0)
            panel.animator().alphaValue = 0
            panel.animator().setFrame(away, display: true)
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self, self.hiding else { return }
                self.hiding = false
                panel.orderOut(nil)
            }
        })
    }

    private func targetFrame() -> CGRect? {
        guard let hosting else { return nil }
        let screens = NSScreen.screens
        let visible = NoticeBannerPlacement.screen(containing: NSEvent.mouseLocation, among: screens.map(\.frame),
                                                   fallback: NSScreen.main?.frame ?? .zero)
        let area = screens.first { $0.frame == visible }?.visibleFrame ?? NSScreen.main?.visibleFrame ?? visible
        screenFrame = visible
        hosting.layoutSubtreeIfNeeded()
        measure.layoutSubtreeIfNeeded()
        let size = CGSize(width: Self.width, height: max(70, measure.fittingSize.height))
        return NoticeBannerPlacement.frame(size: size, in: area, position: position)
    }

    private func fit(animated: Bool) {
        guard let panel, panel.isVisible, !hiding, let target = targetFrame(), target != panel.frame else { return }
        guard animated, shouldAnimate else { panel.setFrame(target, display: true); return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            panel.animator().setFrame(target, display: true)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = KeyablePanel(contentRect: CGRect(x: 0, y: 0, width: Self.width, height: 100), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The cards draw their own shadow, which follows their rounded corners.
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        let hosting = NSHostingView(rootView: NoticeBannerView(state: state))
        hosting.sizingOptions = []
        self.hosting = hosting
        panel.contentView = hosting
        return panel
    }
}
