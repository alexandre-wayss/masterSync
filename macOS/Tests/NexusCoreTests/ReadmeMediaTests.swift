import AppKit
import NexusCore
@testable import NexusMasterSync
import SwiftUI
import XCTest

/// Builds the window pictures for the README: the real top navigation of the window over each screen filled with made-up data.
/// Uses NSHostingView in an offscreen window (not ImageRenderer), so native controls such as search fields and menus are drawn.
///
///   NEXUS_README_MEDIA=1 swift test --package-path macOS --filter ReadmeMediaTests
///   scripts/make-readme-media.sh
@MainActor
final class ReadmeMediaTests: XCTestCase {
    static let outputDirectory = "/private/tmp/claude-501/readme"
    static let width: CGFloat = 1240
    static let height: CGFloat = 790
    /// Title row (36) plus the section tabs.
    static let chromeHeight: CGFloat = 68
    static let scale: CGFloat = 2

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NEXUS_README_MEDIA"] == "1", "Só gera as imagens do README com NEXUS_README_MEDIA=1")
    }

    /// Draws a view in an offscreen window at 2x and returns the bitmap.
    func snapshot<V: View>(_ view: V, scheme: ColorScheme, width: CGFloat, height: CGFloat) throws -> NSBitmapImageRep {
        let palette = NexusPalette(scheme: scheme)
        let framed = view.frame(width: width, height: height, alignment: .top).background(palette.canvas)
            .environment(\.colorScheme, scheme).environment(\.nexusFlatBackdrop, true).foregroundStyle(palette.ink)
        let host = NSHostingView(rootView: framed)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = host
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * Self.scale), pixelsHigh: Int(height * Self.scale),
                                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = NSSize(width: width, height: height)
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }

    /// The window's own title row and tabs, with the given section selected and window buttons where macOS puts them.
    func chrome(section: NexusMasterSync.Section, scheme: ColorScheme) throws -> NSBitmapImageRep {
        let model = NexusModel()
        model.section = section
        let lights = HStack(spacing: 8) {
            ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.78, blue: 0.25)], id: \.self) {
                Circle().fill($0).frame(width: 12, height: 12)
            }
        }
        let view = Dashboard(model: model).overlay(alignment: .topLeading) { lights.padding(.leading, 20).padding(.top, 12) }
        return try snapshot(view, scheme: scheme, width: Self.width, height: Self.height)
    }

    func save(section: NexusMasterSync.Section, screen: some View, name: String, scheme: ColorScheme) throws {
        let top = try chrome(section: section, scheme: scheme)
        let body = try snapshot(screen, scheme: scheme, width: Self.width, height: Self.height - Self.chromeHeight)
        let canvas = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(Self.width * Self.scale),
                                                    pixelsHigh: Int(Self.height * Self.scale), bitsPerSample: 8, samplesPerPixel: 4,
                                                    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        canvas.size = NSSize(width: Self.width, height: Self.height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)
        let bodyHeight = Self.height - Self.chromeHeight
        top.draw(in: NSRect(x: 0, y: bodyHeight, width: Self.width, height: Self.chromeHeight),
                 from: NSRect(x: 0, y: Self.height - Self.chromeHeight, width: Self.width, height: Self.chromeHeight),
                 operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        body.draw(in: NSRect(x: 0, y: 0, width: Self.width, height: bodyHeight))
        NSGraphicsContext.restoreGraphicsState()
        try FileManager.default.createDirectory(atPath: Self.outputDirectory, withIntermediateDirectories: true)
        let png = try XCTUnwrap(canvas.representation(using: .png, properties: [:]))
        try png.write(to: URL(fileURLWithPath: "\(Self.outputDirectory)/\(name)-\(scheme == .dark ? "escuro" : "claro").png"))
    }

    func testWindowPictures() throws {
        let shell = ShellRenderTests()
        let inner = Self.width - 52
        let bodyHeight = Self.height - Self.chromeHeight
        let (gallery, _) = try shell.sampleMedia(count: 30)
        // Shows "~/Downloads/Recebidos" only when that folder does not exist, so no real received file ends up in a picture.
        let usual = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads/Recebidos")
        let (files, pixel) = try shell.filesFixture(shownFolder: FileManager.default.fileExists(atPath: usual.path) ? nil : usual)
        let sms = try shell.smsFixture()
        let model = NexusModel()
        var granted = Message("permissions")
        granted.files = true
        model.loadForSnapshot(peer: Peer(id: "readme-phone", name: "Pixel 9 Pro", model: "Pixel 9 Pro", credential: Data()), permissions: granted)
        let filesWasOn = model.filesEnabled
        model.filesEnabled = true
        defer { model.filesEnabled = filesWasOn }
        for scheme in [ColorScheme.dark, .light] {
            try save(section: .overview, screen: OverviewScreen(data: shell.overviewData(connected: true), actions: OverviewActions(),
                                                                 extras: AnyView(EmptyView()), availableWidth: inner, availableHeight: bodyHeight - 14)
                .padding(.horizontal, 26).padding(.top, 4), name: "visao-geral", scheme: scheme)
            try save(section: .sms, screen: SmsScreen(model: model, sms: sms, availableOverride: true)
                .padding(.horizontal, 26).padding(.bottom, 26), name: "sms", scheme: scheme)
            try save(section: .gallery, screen: GalleryBrowser(gallery: gallery, files: shell.makeTransfers(), canTransfer: true,
                                                               grouping: .constant(.day), deviceID: "phone")
                .padding(.horizontal, 26).padding(.top, 4).padding(.bottom, 26), name: "fotos", scheme: scheme)
            try save(section: .files, screen: FilesScreen(model: model, files: files, pixel: pixel, chooseFiles: {})
                .padding(.horizontal, 26).padding(.top, 4), name: "arquivos", scheme: scheme)
            try save(section: .files, screen: FilesScreen(model: model, files: files, pixel: pixel, chooseFiles: {}, initialTab: .pixel, pixelAvailable: true)
                .padding(.horizontal, 26).padding(.top, 4), name: "armazenamento", scheme: scheme)
            try save(section: .apps, screen: AppsScreen(data: shell.appsData(loaded: true, session: true), actions: AppsScreenActions())
                .padding(.horizontal, 26).padding(.top, 4), name: "apps", scheme: scheme)
        }
    }
}
