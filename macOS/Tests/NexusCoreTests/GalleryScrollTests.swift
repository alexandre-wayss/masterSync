import AppKit
import NexusCore
@testable import NexusMasterSync
import SwiftUI
import Testing

@MainActor
struct GalleryScrollTests {
    @Test func albumsAndPhotosScrollIndependently() async throws {
        _ = NSApplication.shared
        let gallery = GalleryModel()
        let decoder = JSONDecoder()
        let albums = try (1...40).map { index in
            try decoder.decode(MediaAlbum.self, from: Data(#"{"id":"\#(index)","name":"Álbum \#(index)"}"#.utf8))
        }
        let items = try (1...40).map { index in
            try decoder.decode(MediaEntry.self, from: Data(#"{"id":"\#(index)","name":"Foto \#(index).jpg","mime":"image/jpeg","album":"Câmera","at":1764000000,"size":1024}"#.utf8))
        }
        gallery.loadForSnapshot(items: items, albums: albums, thumbnails: [:])
        let transfers = FileTransfers(storage: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
                                      send: { _, _ in })
        let browser = GalleryBrowser(gallery: gallery, files: transfers, canTransfer: true, grouping: .constant(.none), deviceID: "phone")
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 944, height: 520),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let host = NSHostingView(rootView: browser)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))

        let panes = scrollViews(in: host).filter { $0.hasVerticalScroller }
            .sorted { $0.bounds.width < $1.bounds.width }
        try #require(panes.count == 2)
        let albumPane = panes[0]
        let photoPane = panes[1]
        let albumHeight = try #require(albumPane.documentView?.frame.height)
        #expect(albumPane.bounds.height > 320)
        #expect(albumHeight > albumPane.contentView.bounds.height)

        // AppKit must keep showing the scrollbar before any input, even in overlay mode.
        albumPane.scrollerStyle = .overlay
        #expect(albumPane.scrollerStyle == .legacy)
        let scrollbar = try #require(albumPane.verticalScroller)
        #expect(!scrollbar.isHidden)
        #expect(scrollbar.alphaValue == 1)
        #expect(scrollbar.knobProportion > 0 && scrollbar.knobProportion < 1)

        // Move the album pane and check that the neighboring photo pane stays put.
        let photoOrigin = photoPane.contentView.bounds.origin
        let albumOrigin = albumPane.contentView.bounds.origin
        albumPane.contentView.scroll(to: NSPoint(x: albumOrigin.x, y: albumOrigin.y + 150))
        #expect(albumPane.contentView.bounds.origin.y > albumOrigin.y)
        #expect(photoPane.contentView.bounds.origin == photoOrigin)

        gallery.loadForSnapshot(items: items, albums: Array(albums.prefix(1)), thumbnails: [:])
        try await Task.sleep(for: .milliseconds(100))
        #expect(albumPane.verticalScroller?.isHidden == true)
    }

    private func scrollViews(in view: NSView) -> [NSScrollView] {
        (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrollViews(in:))
    }
}
