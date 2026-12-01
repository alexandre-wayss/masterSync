import NexusCore
@testable import NexusMasterSync
import XCTest

@MainActor
final class GalleryRefreshTests: XCTestCase {
    private func media(_ ids: [Int]) -> String {
        ids.map { #"{"id":"\#($0)","name":"IMG_\#($0).jpg","mime":"image/jpeg","album":"Câmera","at":\#(1_700_000_000 + $0),"size":1000}"# }
            .joined(separator: ",")
    }

    private func page(id: String, ids: [Int], more: Bool = false) throws -> Message {
        try JSONDecoder().decode(Message.self, from: Data(#"{"type":"galleryPage","id":"\#(id)","media":[\#(media(ids))],"more":\#(more)}"#.utf8))
    }

    private func makeGallery() -> (GalleryModel, () -> String) {
        let gallery = GalleryModel()
        var lastList = ""
        gallery.send = { _, message in if message.type == "galleryList" { lastList = message.id ?? "" } }
        gallery.select("phone", advanced: true, background: false)
        return (gallery, { lastList })
    }

    func testRefreshKeepsTheListVisibleUntilTheNewOneArrives() throws {
        let (gallery, lastList) = makeGallery()
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [3, 2, 1]), from: "phone")
        XCTAssertEqual(gallery.items.map(\.id), ["3", "2", "1"])
        gallery.refresh()
        XCTAssertEqual(gallery.items.map(\.id), ["3", "2", "1"], "a lista não pode sumir enquanto atualiza")
        XCTAssertTrue(gallery.loading)
    }

    func testRefreshReplacesTheListWithTheFreshOneWithoutDuplicates() throws {
        let (gallery, lastList) = makeGallery()
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [3, 2, 1]), from: "phone")
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [5, 4, 3, 2, 1]), from: "phone")
        XCTAssertEqual(gallery.items.map(\.id), ["5", "4", "3", "2", "1"])
    }

    func testRefreshDropsPhotosThatWereDeletedOnThePhone() throws {
        let (gallery, lastList) = makeGallery()
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [3, 2, 1]), from: "phone")
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [3, 1]), from: "phone")
        XCTAssertEqual(gallery.items.map(\.id), ["3", "1"])
    }

    func testLaterPagesStillAppend() throws {
        let (gallery, lastList) = makeGallery()
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [9, 8], more: true), from: "phone")
        gallery.page()
        gallery.receive(try page(id: lastList(), ids: [7, 6]), from: "phone")
        XCTAssertEqual(gallery.items.map(\.id), ["9", "8", "7", "6"])
    }

    func testAFailedRefreshKeepsWhatWasShown() throws {
        let (gallery, lastList) = makeGallery()
        gallery.refresh()
        gallery.receive(try page(id: lastList(), ids: [2, 1]), from: "phone")
        gallery.refresh()
        // The phone never answers the second request: the old list stays, nothing is emptied.
        XCTAssertEqual(gallery.items.map(\.id), ["2", "1"])
    }

    func testTrashOnlyRemovesConfirmedPhotosFromTheRequestedBatch() throws {
        let (gallery, _) = makeGallery()
        gallery.select("phone", advanced: true, background: false, trashSupported: true, trashAllowed: true)
        let photos = try XCTUnwrap(page(id: "", ids: [1, 2, 3]).media)
        gallery.loadForSnapshot(items: photos, albums: [], thumbnails: [:])
        var request: Message?
        gallery.send = { _, message in
            if message.type == "galleryTrash" { request = message }
        }

        gallery.trash(Array(photos.prefix(2)), deviceID: "phone")
        let sent = try XCTUnwrap(request)
        XCTAssertEqual(sent.mediaIds, ["1", "2"])
        XCTAssertTrue(gallery.trashInProgress)

        var result = Message("galleryTrashResult")
        result.id = "unrelated"
        result.mediaIds = ["1", "3"]
        gallery.receive(result, from: "phone")
        XCTAssertEqual(gallery.items.map(\.id), ["1", "2", "3"])

        result.id = sent.id
        gallery.receive(result, from: "phone")
        XCTAssertEqual(gallery.items.map(\.id), ["2", "3"])
        XCTAssertEqual(gallery.trashedIDs, ["1"])
        XCTAssertFalse(gallery.trashInProgress)
    }

    func testStalenessRule() {
        let now = Date(timeIntervalSince1970: 1000)
        XCTAssertTrue(GalleryModel.isStale(lastLoad: nil, now: now, maxAge: 20))
        XCTAssertFalse(GalleryModel.isStale(lastLoad: now.addingTimeInterval(-5), now: now, maxAge: 20))
        XCTAssertTrue(GalleryModel.isStale(lastLoad: now.addingTimeInterval(-21), now: now, maxAge: 20))
    }
}
