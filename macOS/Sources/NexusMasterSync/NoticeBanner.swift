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
private final class NoticeBannerState: ObservableObject {
    @Published var items: [NotificationSync.Notice] = []
    @Published var replying: String?
    @Published var draft = ""
    @Published var position = NoticeBannerPosition.topRight
    /// When each card's countdown last started (it restarts after a reply is cancelled).
    @Published var started: [String: Date] = [:]
    var seconds: Double = 7
    /// Off: cards appear and go without sliding or fading.
    @Published var animated = true
    var open: (NotificationSync.Notice) -> Void = { _ in }
    var close: (String) -> Void = { _ in }
    var beginReply: (String) -> Void = { _ in }
    var cancelReply: () -> Void = {}
    var send: (NotificationSync.Notice, String) -> Void = { _, _ in }
}

/// The thin bar under a card that empties until the card goes away by itself.
private struct NoticeCountdown: View {
    let seconds: Double
    let color: Color
    @State private var left: CGFloat = 1

    var body: some View {
        GeometryReader { area in
            Capsule().fill(color).frame(width: area.size.width * left)
        }
        .frame(height: 2.5)
        .onAppear { withAnimation(.linear(duration: seconds)) { left = 0 } }
    }
}

private struct NoticeBannerView: View {
    @ObservedObject var state: NoticeBannerState
    /// A copy used only to measure the cards: it does not stretch to fill the panel.
    var measuring = false
    @Environment(\.colorScheme) private var scheme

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

    var body: some View {
        if measuring { stack.fixedSize(horizontal: false, vertical: true) }
        else {
            // Pinned to the anchored edge, so the cards stay put while the panel grows or shrinks.
            stack.fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        }
    }

    private var stack: some View {
        let palette = NexusPalette(scheme: scheme)
        return VStack(spacing: 10) {
            ForEach(ordered) { notice in
                card(notice, palette)
                    .transition(state.animated ? .asymmetric(
                        insertion: .move(edge: state.position.edge).combined(with: .opacity)
                            .combined(with: .scale(scale: 0.94, anchor: state.position.isTop ? .top : .bottom)),
                        removal: .opacity.combined(with: .scale(scale: 0.9))) : .identity)
            }
        }
        .padding(14)
        .foregroundStyle(palette.ink)
        .animation(state.animated ? .spring(response: 0.42, dampingFraction: 0.8) : nil, value: state.items.map(\.id))
        .animation(state.animated ? .easeInOut(duration: 0.2) : nil, value: state.replying)
    }

    private func card(_ notice: NotificationSync.Notice, _ palette: NexusPalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let hue = NexusPalette.hueColor(NexusPalette.stableHue(notice.group))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Group {
                    if let icon = notice.icon {
                        Image(nsImage: icon).resizable().scaledToFit().padding(5)
                    } else {
                        Text(String(notice.app.prefix(1)).uppercased()).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    }
                }
                .frame(width: 44, height: 44)
                .background(notice.icon == nil ? AnyShapeStyle(LinearGradient(colors: [hue, hue.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                                                : AnyShapeStyle(palette.panel2),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: (notice.icon == nil ? hue : .black).opacity(0.3), radius: 6, y: 3)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(notice.app.uppercased()).font(.system(size: 10.5, weight: .semibold)).tracking(0.6)
                            .foregroundStyle(palette.accent).lineLimit(1)
                        Text("agora").font(.system(size: 10.5)).foregroundStyle(palette.muted)
                    }
                    Text(notice.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    if !notice.body.isEmpty {
                        Text(notice.body).font(.system(size: 12.5)).foregroundStyle(palette.muted).lineLimit(3)
                    }
                    if notice.canReply { replyArea(notice, palette) }
                }
                Spacer(minLength: 0)
                Button { state.cancelReply(); state.close(notice.id) } label: {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).foregroundStyle(palette.muted)
                        .frame(width: 22, height: 22).background(palette.panel2, in: Circle())
                }
                .buttonStyle(.plain).accessibilityLabel("Fechar aviso de \(notice.app)")
            }
            .padding(.horizontal, 14).padding(.top, 13).padding(.bottom, 11)
            if state.replying != notice.id, state.animated, let started = state.started[notice.id] {
                NoticeCountdown(seconds: state.seconds, color: palette.accent.opacity(0.75))
                    .id(started)
                    .padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
        .frame(width: 360, alignment: .leading)
        .background(.ultraThinMaterial, in: shape)
        .background(palette.windowTint, in: shape)
        // A soft glow of the accent colour from the top corner.
        .background(LinearGradient(colors: [palette.accent.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center), in: shape)
        .overlay {
            shape.strokeBorder(LinearGradient(colors: [palette.accent.opacity(0.45), palette.edge],
                                              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
        .contentShape(shape)
        .onTapGesture { if state.replying == nil { state.open(notice); state.close(notice.id) } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(notice.app): \(notice.title). \(notice.body)")
    }

    @ViewBuilder private func replyArea(_ notice: NotificationSync.Notice, _ palette: NexusPalette) -> some View {
        if state.replying == notice.id {
            HStack(spacing: 6) {
                TextField("Responder…", text: $state.draft)
                    .textFieldStyle(.plain).font(.system(size: 12.5))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(palette.input, in: Capsule())
                    .overlay { Capsule().strokeBorder(palette.line) }
                    .onSubmit { submit(notice) }
                Button("Enviar") { submit(notice) }
                    .buttonStyle(NexusPillStyle(prominent: true, compact: true))
                    .disabled(!NoticeReplyDraft.canSend(state.draft))
                Button("Cancelar") { state.cancelReply() }
                    .buttonStyle(.plain).font(.system(size: 11.5)).foregroundStyle(palette.muted)
            }
            .padding(.top, 6)
            .transition(.opacity.combined(with: .move(edge: .top)))
        } else {
            Button("Responder") { state.draft = ""; state.beginReply(notice.id) }
                .buttonStyle(NexusPillStyle(compact: true)).padding(.top, 6)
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
    var animated = true { didSet { state.animated = animated } }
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
        guard animated else {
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
            context.duration = 0.55
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(target, display: true)
        }
    }

    private func hide() {
        guard let panel, panel.isVisible, !hiding else { return }
        guard animated else { panel.orderOut(nil); return }
        hiding = true
        let away = NoticeBannerPlacement.offscreen(panel.frame, screen: screenFrame, position: position)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.35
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
        guard animated, self.animated else { panel.setFrame(target, display: true); return }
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
