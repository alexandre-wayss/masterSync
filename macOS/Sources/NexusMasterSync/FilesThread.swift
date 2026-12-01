import SwiftUI

// The pieces of Arquivos: "O fio" between the Mac and the phone, the section's monochrome buttons and switch,
// and the bridge at the top of the screen that hosts them. Nothing here is shared with other sections.

/// What the thread is showing. Every moving part is a function of the real transfer; nothing loops for decoration
/// except the indeterminate "searching" packet, used when the app has no byte count (reading or downloading folders).
enum FilesThreadMode: Equatable {
    case offline
    case idle
    case targeting
    case moving(fraction: Double, sending: Bool)
    case searching(sending: Bool)
    case done(sending: Bool)
    case failed(at: Double, sending: Bool)

    var animates: Bool {
        switch self {
        case .offline, .idle, .failed: false
        default: true
        }
    }
}

/// A metallic filament with the file drawn as the small blocks it travels in. Blocks light as bytes land, a packet
/// rides the head of the line in the direction of travel (Mac at the left), a confirmation ring pulses once at the
/// destination when done, and the line breaks where a failed transfer stopped.
struct FilesThread: View {
    var mode: FilesThreadMode
    var showsCells = true
    var showsPercent = true
    var height: CGFloat = 34
    /// Draws in the opposite ink, for use on an ink-filled bar.
    var inverted = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var from: Double = 0
    @State private var to: Double = 0
    @State private var changedAt = Date.distantPast
    @State private var modeChangedAt = Date.distantPast
    @State private var landed = 0
    @State private var landedAt = Date.distantPast

    private var target: Double {
        switch mode {
        case .moving(let fraction, _): min(1, max(0, fraction))
        case .done: 1
        case .failed(let at, _): min(1, max(0, at))
        default: 0
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion || !mode.animates)) { timeline in
            Canvas(rendersAsynchronously: false) { context, size in
                draw(in: &context, size: size, now: timeline.date)
            }
        }
        .frame(height: height)
        .onAppear { from = target; to = target }
        .onChange(of: target) { _, new in
            from = shown(at: .now)
            to = new
            changedAt = .now
        }
        .onChange(of: mode) { old, new in
            if case .done = new, old != new { modeChangedAt = .now }
            if case .failed = new, old != new { modeChangedAt = .now }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        switch mode {
        case .offline: "Sem conexão com o celular"
        case .idle: "Pronto para enviar"
        case .targeting: "Solte para enviar"
        case .moving(let fraction, let sending): "\(sending ? "Enviando" : "Recebendo"), \(Int(fraction * 100)) por cento"
        case .searching(let sending): sending ? "Enviando" : "Lendo o celular"
        case .done: "Concluído"
        case .failed(let at, _): "Falhou em \(Int(at * 100)) por cento"
        }
    }

    /// The fraction drawn now, eased from the last reported value to the new one so blocks slide rather than jump.
    private func shown(at now: Date) -> Double {
        // Before the first change (and in snapshots, drawn before onAppear) the reported value is drawn as is.
        if reduceMotion || changedAt == .distantPast { return target }
        let t = min(1, max(0, now.timeIntervalSince(changedAt) / 0.35))
        let eased = 1 - pow(1 - t, 3)
        return from + (to - from) * eased
    }

    // MARK: Drawing

    private var ink: Color { inverted ? (scheme == .dark ? .black : .white) : (scheme == .dark ? Color(white: 0.957) : Color(white: 0.063)) }
    private var canvasColor: Color { inverted ? (scheme == .dark ? Color(white: 0.957) : Color(white: 0.063)) : (scheme == .dark ? .black : .white) }
    private var track: Color { ink.opacity(scheme == .dark ? 0.18 : 0.16) }
    private var halo: Color { ink.opacity(0.12) }

    private var metal: Gradient {
        if inverted { return Gradient(colors: [ink.opacity(0.45), ink.opacity(0.45)]) }
        return scheme == .dark
            ? Gradient(stops: [.init(color: Color(white: 0.18), location: 0), .init(color: Color(white: 0.74), location: 0.22),
                               .init(color: Color(white: 0.36), location: 0.46), .init(color: Color(white: 0.95), location: 0.70),
                               .init(color: Color(white: 0.43), location: 0.88), .init(color: Color(white: 0.17), location: 1)])
            : Gradient(stops: [.init(color: Color(white: 0.81), location: 0), .init(color: Color(white: 0.29), location: 0.22),
                               .init(color: Color(white: 0.66), location: 0.46), .init(color: Color(white: 0.12), location: 0.70),
                               .init(color: Color(white: 0.55), location: 0.88), .init(color: Color(white: 0.83), location: 1)])
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, now: Date) {
        let w = size.width, y = size.height / 2
        guard w > 24 else { return }
        let fraction = shown(at: now)
        let sending: Bool = switch mode {
        case .moving(_, let s), .searching(let s), .done(let s), .failed(_, let s): s
        default: true
        }
        // x for a progress value, in the direction of travel.
        func headX(_ p: Double) -> CGFloat { sending ? CGFloat(p) * w : w - CGFloat(p) * w }
        let t = now.timeIntervalSinceReferenceDate

        // The filament.
        func line(_ x0: CGFloat, _ x1: CGFloat) -> Path {
            var path = Path(); path.move(to: CGPoint(x: x0, y: y)); path.addLine(to: CGPoint(x: x1, y: y)); return path
        }
        let metalShading = GraphicsContext.Shading.linearGradient(metal, startPoint: .init(x: 0, y: y), endPoint: .init(x: w, y: y))
        let dashed = StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [6, 6])
        switch mode {
        case .offline:
            context.stroke(line(1, w - 1), with: .color(track), style: dashed)
        case .failed(let at, _):
            let breakX = headX(at)
            let (solidA, solidB) = sending ? (CGFloat(1), breakX - 12) : (breakX + 12, w - 1)
            let (dashA, dashB) = sending ? (breakX + 12, w - 1) : (CGFloat(1), breakX - 12)
            if solidB > solidA { context.stroke(line(solidA, solidB), with: metalShading, style: StrokeStyle(lineWidth: 2, lineCap: .round)) }
            if dashB > dashA { context.stroke(line(dashA, dashB), with: .color(track), style: dashed) }
        default:
            var lineContext = context
            if mode == .idle { lineContext.opacity = 0.55 }
            lineContext.stroke(line(1, w - 1), with: metalShading, style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }

        // A glint sliding along the metal while data moves (or files hover over the bridge).
        let glints: Bool = switch mode {
        case .moving, .targeting, .searching: !reduceMotion && !inverted
        default: false
        }
        if glints {
            let period = 2.2, span: CGFloat = 140
            let phase = CGFloat((t.truncatingRemainder(dividingBy: period)) / period)
            let travel = (w + span) * phase - span
            let x = sending ? travel : w - travel - span
            let glint = Gradient(colors: [.white.opacity(0), .white.opacity(scheme == .dark ? 0.55 : 0.85), .white.opacity(0)])
            context.stroke(line(max(1, x), min(w - 1, x + span)),
                           with: .linearGradient(glint, startPoint: .init(x: x, y: y), endPoint: .init(x: x + span, y: y)),
                           style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }

        // The blocks.
        let count = max(6, min(40, Int(w / 26)))
        let cell: CGFloat = 8
        let landedNow: Int = switch mode {
        case .done: count
        case .moving, .failed: Int(fraction * Double(count))
        default: 0
        }
        if showsCells, mode != .offline {
            let step = (w - cell) / CGFloat(count - 1)
            for index in 0..<count {
                let position = sending ? index : count - 1 - index
                let cx = cell / 2 + step * CGFloat(position)
                let rect = CGRect(x: cx - cell / 2, y: y - cell / 2, width: cell, height: cell)
                let shape = Path(roundedRect: rect, cornerRadius: 2)
                if index < landedNow {
                    if index == landedNow - 1, !reduceMotion, case .moving = mode {
                        let age = now.timeIntervalSince(landedAt)
                        if age < 0.42 {
                            let k = 1 - age / 0.42
                            context.fill(Path(roundedRect: rect.insetBy(dx: -4, dy: -4), cornerRadius: 6), with: .color(halo.opacity(1.6 * k)))
                        }
                    }
                    context.fill(shape, with: .color(ink))
                } else {
                    context.fill(shape, with: .color(canvasColor))
                    context.stroke(shape, with: .color(track), lineWidth: 1)
                }
            }
        }

        // The packet at the head of the line.
        func packet(at x: CGFloat, size: CGFloat, breathing: Bool) {
            let breath = breathing && !reduceMotion ? (sin(t * .pi / 0.9) + 1) / 2 : 0.5
            let ring = size / 2 + 3 + CGFloat(breath) * 4
            context.fill(Path(ellipseIn: CGRect(x: x - ring, y: y - ring, width: ring * 2, height: ring * 2)),
                         with: .color(halo.opacity(1 - breath * 0.6)))
            context.fill(Path(roundedRect: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size), cornerRadius: 3),
                         with: .color(ink))
        }
        switch mode {
        case .moving(let reported, _):
            let x = min(max(headX(fraction), 6.5), w - 6.5)
            packet(at: x, size: 13, breathing: true)
            if showsPercent {
                let label = Text("\(Int(reported * 100))%").font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(ink)
                context.draw(label, at: CGPoint(x: min(max(x, 18), w - 18), y: y - 15), anchor: .center)
            }
        case .searching:
            let period = 2.4
            let raw = (t.truncatingRemainder(dividingBy: period)) / period
            let eased = raw < 0.5 ? 4 * raw * raw * raw : 1 - pow(-2 * raw + 2, 3) / 2
            let p = reduceMotion ? 0.5 : eased
            packet(at: min(max(headX(p), 6), w - 6), size: inverted ? 9 : 12, breathing: false)
        case .done:
            let endX = sending ? w - 10 : 10
            let age = now.timeIntervalSince(modeChangedAt)
            if !reduceMotion, age < 1.6 {
                let k = CGFloat(age / 1.6)
                let eased = 1 - pow(1 - k, 3)
                let r = 5 + 20 * eased
                context.stroke(Path(ellipseIn: CGRect(x: endX - r, y: y - r, width: r * 2, height: r * 2)),
                               with: .color(ink.opacity(Double(0.9 * (1 - k)))), lineWidth: 1.5)
            }
            context.fill(Path(ellipseIn: CGRect(x: endX - 10, y: y - 10, width: 20, height: 20)), with: .color(ink))
            var check = Path()
            check.move(to: CGPoint(x: endX - 4.2, y: y + 0.2))
            check.addLine(to: CGPoint(x: endX - 1.2, y: y + 3.2))
            check.addLine(to: CGPoint(x: endX + 4.4, y: y - 3.4))
            context.stroke(check, with: .color(canvasColor), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        case .failed(let at, _):
            let x = headX(at)
            let coral = EditorialAccent.coral.color(in: scheme)
            context.fill(Path(ellipseIn: CGRect(x: x - 9, y: y - 9, width: 18, height: 18)), with: .color(canvasColor))
            context.stroke(Path(ellipseIn: CGRect(x: x - 9, y: y - 9, width: 18, height: 18)), with: .color(coral), lineWidth: 1.5)
            var cross = Path()
            cross.move(to: CGPoint(x: x - 3.2, y: y - 3.2)); cross.addLine(to: CGPoint(x: x + 3.2, y: y + 3.2))
            cross.move(to: CGPoint(x: x + 3.2, y: y - 3.2)); cross.addLine(to: CGPoint(x: x - 3.2, y: y + 3.2))
            context.stroke(cross, with: .color(coral), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        default: break
        }

        // Remember when another block lands, for its small pulse. Deferred out of the drawing pass.
        if landedNow != landed, case .moving = mode {
            DispatchQueue.main.async {
                if landedNow > landed { landedAt = .now }
                landed = landedNow
            }
        }
    }
}

// MARK: Buttons and switch

/// The section's buttons, in the Visão geral language: ink-filled for the main action, a hairline outline for the
/// others, plain text for quiet links.
struct FilesButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, quiet }
    var kind: Kind = .secondary
    var small = false

    func makeBody(configuration: Configuration) -> some View { FilesButtonBody(configuration: configuration, kind: kind, small: small) }

    private struct FilesButtonBody: View {
        let configuration: Configuration
        let kind: Kind
        let small: Bool
        @Environment(\.colorScheme) private var scheme
        @Environment(\.isEnabled) private var enabled
        @Environment(\.isFocused) private var focused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        var body: some View {
            let palette = NexusPalette(scheme: scheme)
            let shape = RoundedRectangle(cornerRadius: small ? 8 : 10, style: .continuous)
            configuration.label
                .font(.system(size: small || kind == .quiet ? 12.5 : 13.5, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, kind == .quiet ? 6 : small ? 10 : 14)
                .frame(minHeight: small || kind == .quiet ? 28 : 36)
                .foregroundStyle(kind == .primary ? palette.canvas : kind == .quiet ? (hovered ? palette.ink : palette.muted) : palette.ink)
                .background {
                    switch kind {
                    case .primary: shape.fill(palette.ink)
                    case .secondary: shape.fill(hovered && enabled ? palette.track.opacity(0.5) : .clear)
                    case .quiet: shape.fill(hovered && enabled ? palette.track.opacity(0.35) : .clear)
                    }
                }
                .overlay { if kind == .secondary { shape.strokeBorder(palette.track) } }
                .overlay { if focused { shape.inset(by: -3).strokeBorder(palette.ink.opacity(0.6), lineWidth: 2) } }
                .contentShape(shape)
                .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.38)
                .onHover { hovered = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
        }
    }
}

/// A 32×18 switch: ink when on, a quiet track when off.
struct FilesSwitch: View {
    @Binding var isOn: Bool
    var label: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = NexusPalette(scheme: scheme)
        Button { isOn.toggle() } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? palette.ink : palette.track)
                Circle().fill(palette.canvas).frame(width: 14, height: 14).padding(2)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            }
            .frame(width: 32, height: 18)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85), value: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(label, isOn: $isOn).toggleStyle(.switch) }
    }
}

// MARK: The bridge

/// What the top of Arquivos says and shows. Built by FilesScreen from the live model, or directly by snapshot tests.
struct FilesBridgeState: Equatable {
    enum Status: Equatable { case connected, connecting, offline, unavailable }

    var phone: String
    var status: Status
    var headline: String
    var detail: String
    var detailIsError = false
    var thread: FilesThreadMode
    var macCaption: String
    var phoneCaption: String
}

/// The bridge's buttons: what they do in the current state. A nil action leaves that button out.
struct FilesBridgeActions {
    var primary: (title: String, icon: String?, action: (() -> Void)?)?
    var secondary: [(title: String, action: () -> Void)] = []
    var quiet: (title: String, action: () -> Void)?
}

struct FilesBridge: View {
    let state: FilesBridgeState
    let actions: FilesBridgeActions
    var targeting = false
    /// One line, no headline: used under the storage tab to leave room for the folders.
    var compact = false
    var narrow = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var palette: NexusPalette { NexusPalette(scheme: scheme) }

    var body: some View {
        Group {
            if compact { compactBody } else { fullBody }
        }
        .padding(.horizontal, targeting ? 16 : 0)
        .padding(.top, targeting ? 14 : 0)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.track.opacity(targeting ? 0.32 : 0))
        }
        .padding(.horizontal, targeting ? -16 : 0)
        .padding(.top, targeting ? -14 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: targeting)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: state.headline)
    }

    private var fullBody: some View {
        VStack(alignment: .leading, spacing: 22) {
            let layout = narrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 24))
            layout {
                VStack(alignment: .leading, spacing: 8) {
                    Text(state.headline)
                        .font(.system(size: narrow ? 28 : 38, weight: .bold))
                        .tracking(narrow ? -0.9 : -1.3)
                        .lineLimit(3).truncationMode(.tail).minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .contentTransition(.opacity)
                    statusLine
                    if !state.detail.isEmpty {
                        Text(state.detail)
                            .font(.system(size: 14.5))
                            .foregroundStyle(state.detailIsError ? EditorialAccent.coral.color(in: scheme) : palette.muted)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                if !narrow { Spacer(minLength: 0) }
                buttons
            }
            bridgeLine(endWidth: narrow ? 104 : 150)
        }
        .padding(.bottom, 28)
    }

    private var compactBody: some View {
        HStack(spacing: 16) {
            bridgeLine(endWidth: narrow ? 96 : 150)
            if let primary = actions.primary, !narrow {
                Button { primary.action?() } label: { buttonLabel(primary.title, primary.icon) }
                    .buttonStyle(FilesButtonStyle(kind: .primary)).disabled(primary.action == nil)
            }
        }
        .padding(.bottom, 22)
    }

    private var statusLine: some View {
        let text: String = switch state.status {
        case .connected:
            switch state.thread {
            case .moving(_, let sending): sending ? "Enviando pela rede local" : "Recebendo pela rede local"
            default: "Conectado pela rede local"
            }
        case .connecting: "Conectando…"
        case .offline: "Desconectado"
        case .unavailable: "Arquivos desligado"
        }
        return HStack(spacing: 7) {
            Label(text, systemImage: state.status == .offline ? "wifi.slash" : "wifi").lineLimit(1)
            if state.status == .connected {
                Circle().fill(EditorialAccent.green.color(in: scheme)).frame(width: 7, height: 7).accessibilityHidden(true)
            }
        }
        .font(.system(size: 14, weight: .medium))
        .foregroundStyle(palette.muted)
    }

    private func buttonLabel(_ title: String, _ icon: String?) -> some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon).font(.system(size: 12.5, weight: .semibold)) }
            Text(title)
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            if let quiet = actions.quiet {
                Button(quiet.title, action: quiet.action).buttonStyle(FilesButtonStyle(kind: .quiet))
            }
            ForEach(Array(actions.secondary.enumerated()), id: \.offset) { _, item in
                Button(item.title, action: item.action).buttonStyle(FilesButtonStyle(kind: .secondary))
            }
            if let primary = actions.primary {
                Button { primary.action?() } label: { buttonLabel(primary.title, primary.icon) }
                    .buttonStyle(FilesButtonStyle(kind: .primary)).disabled(primary.action == nil)
            }
        }
        .padding(.top, narrow ? 0 : 6)
        .fixedSize()
    }

    private func bridgeLine(endWidth: CGFloat) -> some View {
        HStack(spacing: 16) {
            endpoint(icon: "laptopcomputer", title: "Este Mac", caption: state.macCaption, trailing: false)
                .frame(width: endWidth, alignment: .leading)
            FilesThread(mode: state.thread)
                .frame(maxWidth: .infinity)
            endpoint(icon: "iphone", title: state.phone, caption: state.phoneCaption, trailing: true)
                .frame(width: endWidth, alignment: .trailing)
                .opacity(state.status == .offline || state.status == .connecting ? 0.42 : 1)
        }
    }

    private func endpoint(icon: String, title: String, caption: String, trailing: Bool) -> some View {
        HStack(spacing: 10) {
            if !trailing { Image(systemName: icon).font(.system(size: 19, weight: .light)).frame(width: 24) }
            VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(caption).font(.system(size: 11)).foregroundStyle(palette.muted).lineLimit(1).truncationMode(.middle)
            }
            if trailing { Image(systemName: icon).font(.system(size: 19, weight: .light)).frame(width: 24) }
        }
        .accessibilityElement(children: .combine)
    }
}
