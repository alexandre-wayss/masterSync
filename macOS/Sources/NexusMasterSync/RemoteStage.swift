import AppKit
import SwiftUI

/// Sizes the chrome around the input surface without remapping the video or its input.
struct RemoteStage: View {
    @ObservedObject var display: PhoneDisplayModel
    let liveControl: Bool
    let frame: NSImage?
    let separateWindow: Bool
    let waiting: Bool
    let previewRequested: Bool
    let sculpture: EditorialSculptureState
    let canDrop: Bool
    let sendFiles: ([URL]) -> Bool
    let gesture: (CGPoint, CGPoint) -> Void
    @State private var targetingDrop = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ratio: CGFloat {
        let size = liveControl ? display.videoSize : frame?.size ?? .zero
        return size.width > 0 && size.height > 0 ? size.width / size.height : 9.0 / 20
    }

    var body: some View {
        GeometryReader { area in
            let border: CGFloat = 3
            let size = Self.fit(in: area.size, ratio: ratio, border: border)
            let showingVideo = liveControl || frame != nil
            let radius = showingVideo ? 2 : min(20, size.width * 0.08, size.height * 0.08)
            content
                .frame(width: size.width, height: size.height)
                .background(.black)
                .clipShape(RoundedRectangle(cornerRadius: showingVideo ? 0 : radius))
                .padding(border)
                .background {
                    RoundedRectangle(cornerRadius: radius + border)
                        .fill(scheme == .dark ? Color(white: 0.19) : Color(white: 0.39))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: radius + border)
                        .strokeBorder(targetingDrop ? NexusPalette(scheme: scheme).secondary : .white.opacity(0.23),
                                      lineWidth: targetingDrop ? 2 : 1)
                        .allowsHitTesting(false)
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.30 : 0.16), radius: 12, y: 6)
                .dropDestination(for: URL.self) { urls, _ in
                    targetingDrop = false
                    return canDrop && sendFiles(urls)
                } isTargeted: { targetingDrop = $0 && canDrop }
                .accessibilityHint(targetingDrop ? "Solte para enviar os arquivos" : "")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    nonisolated static func fit(in viewport: CGSize, ratio: CGFloat, border: CGFloat) -> CGSize {
        let width = max(1, viewport.width - 2 * border)
        let height = max(1, viewport.height - 2 * border)
        // Fit the full source frame inside the available rectangle in either orientation.
        let fittedWidth = min(width, height * ratio)
        return CGSize(width: fittedWidth, height: fittedWidth / ratio)
    }

    @ViewBuilder private var content: some View {
        if liveControl {
            // This view owns the live input surface. Keep it mounted across orientation and immersive changes.
            PhoneDisplay(model: display).accessibilityLabel("Tela interativa do Android")
        } else if let frame {
            GeometryReader { canvas in
                let width = canvas.size.width
                let height = canvas.size.height
                Image(nsImage: frame).resizable().scaledToFit()
                    .frame(width: width, height: height)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onEnded { drag in
                        guard width > 0, height > 0 else { return }
                        gesture(CGPoint(x: drag.startLocation.x / width, y: drag.startLocation.y / height),
                                CGPoint(x: drag.location.x / width, y: drag.location.y / height))
                    })
                    .accessibilityLabel("Prévia da tela do Android")
            }
        } else {
            GeometryReader { area in
                VStack(spacing: 8) {
                    if !separateWindow {
                        EditorialSculpture(state: sculpture)
                            .frame(width: min(165, area.size.width * 0.85),
                                   height: min(118, area.size.height * 0.34))
                            .environment(\.colorScheme, .dark)
                            .accessibilityHidden(true)
                    }
                    if waiting && !reduceMotion { ProgressView().controlSize(.small) }
                    Text(waiting ? (previewRequested ? "Autorize no Android" : "Conectando ao Android…") :
                         separateWindow ? "Controle em janela separada" :
                         sculpture.active ? "Pronto para controlar" : "Aguardando conexão")
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: waiting)
                }
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(white: 0.075))
            }
        }
    }
}

/// Keeps the full and compact toolbar variants on the native Label accessibility path.
struct AnyRemoteLabelStyle: LabelStyle {
    let iconOnly: Bool
    static let icons = Self(iconOnly: true)
    static let full = Self(iconOnly: false)

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            if !iconOnly { configuration.title }
        }
    }
}
