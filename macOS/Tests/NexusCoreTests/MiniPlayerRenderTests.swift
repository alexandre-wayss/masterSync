import AppKit
import NexusCore
@testable import NexusMasterSync
import SwiftUI
import XCTest

@MainActor
final class MiniPlayerRenderTests: XCTestCase {
    private func sampleState(playing: Bool = true, hasDuration: Bool = true) -> MediaPlayerState {
        var message = Message("mediaStatus")
        message.name = "Abracadabra — uma faixa com um título longo para a janela compacta"
        message.artist = "Lady Gaga"
        message.albumName = "Mayhem"
        message.year = 2025
        message.trackNumber = 2
        message.trackCount = 14
        message.durationMs = hasDuration ? 223_000 : nil
        message.positionMs = 56_000
        message.speed = 1
        message.playing = playing
        message.artKey = "k"
        message.canSeek = true
        message.canLike = true
        message.liked = false
        message.hasQueue = true
        return MediaPlayerState(message: message, receivedAt: .now)
    }

    private func sampleArt() -> NSImage {
        let image = NSImage(size: NSSize(width: 160, height: 160))
        image.lockFocus()
        NSGradient(colors: [.darkGray, .lightGray])?.draw(in: NSRect(x: 0, y: 0, width: 160, height: 160), angle: 45)
        image.unlockFocus()
        return image
    }

    private func renderMini(expanded: Bool, scheme: ColorScheme, output: MediaOutput,
                            windowWidth: CGFloat? = nil, hasDuration: Bool = true) throws -> NSImage {
        let palette = NexusPalette(scheme: scheme)
        let player = MiniPlayer(
            state: sampleState(hasDuration: hasDuration), art: sampleArt(), phoneName: "Pixel 9 Pro", queue: [MediaQueueItem(id: 1, title: "Faixa um"), MediaQueueItem(id: 2, title: "Faixa dois")],
            queueActive: 1, output: output, connecting: false, canControl: true, canChooseOutput: true, expanded: expanded,
            volume: output == .mac ? 40 : nil, onVolume: { _ in }, onCommand: { _ in }, onSeek: { _ in }, onLike: { _ in },
            onOpenQueue: {}, onPick: { _ in }, onOutput: { _ in }, onToggleExpanded: {}, docked: windowWidth != nil)
        let view = player.padding(windowWidth == nil ? 28 : 0).padding(.trailing, windowWidth == nil ? 0 : 24)
            .frame(width: windowWidth, alignment: .trailing)
            .background(palette.canvas).environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return try XCTUnwrap(renderer.nsImage)
    }

    func testDockedPlaybackButtonStaysInRightCornerWithAndWithoutProgress() throws {
        for (width, hasDuration) in [(CGFloat(780), true), (1_470, true), (780, false), (1_470, false)] {
            let image = try renderMini(expanded: false, scheme: .dark, output: .phone,
                                       windowWidth: width, hasDuration: hasDuration)
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: XCTUnwrap(image.tiffRepresentation)))
            // The fixture renders at 2×. Measure from the right edge instead of the window center.
            let center = bitmap.pixelsWide - Int((24 + MiniPlayer.compactWidth / 2) * 2)
            // Sample the green fill on both sides of the pause glyph, away from the track details.
            let fill = ((center - 60)...(center + 60)).filter { x in
                guard let pixel = bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.deviceRGB) else {
                    return false
                }
                return pixel.greenComponent > 0.5 && pixel.greenComponent - pixel.redComponent > 0.3
            }
            let left = try XCTUnwrap(fill.first, "Playback fill missing at width \(width), duration \(hasDuration)")
            let right = try XCTUnwrap(fill.last)
            XCTAssertGreaterThan(right - left, 56)
            XCTAssertEqual(Double(left + right) / 2, Double(center), accuracy: 2)
            if let png = bitmap.representation(using: .png, properties: [:]), hasDuration {
                try? png.write(to: URL(fileURLWithPath: "/private/tmp/claude-501/redesign/mini-player-direita-\(Int(width)).png"))
            }
        }
    }

    func testMiniPlayerRendersCollapsedAndExpanded() throws {
        for (name, scheme) in [("claro", ColorScheme.light), ("escuro", ColorScheme.dark)] {
            let mini = try renderMini(expanded: false, scheme: scheme, output: .mac)
            XCTAssertEqual(mini.size.width, 416, accuracy: 1)
            XCTAssertGreaterThan(mini.size.height, 90)
            let full = try renderMini(expanded: true, scheme: scheme, output: .mac)
            XCTAssertGreaterThan(full.size.height, 380)
            let phone = try renderMini(expanded: true, scheme: scheme, output: .phone)
            XCTAssertGreaterThan(phone.size.height, 380)
            for (suffix, image) in [("mini", mini), ("completo", full)] {
                if let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: "/private/tmp/claude-501/redesign/mini-player-\(name)-\(suffix).png"))
                }
            }
        }
    }
}
