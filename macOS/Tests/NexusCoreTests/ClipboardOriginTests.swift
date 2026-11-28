import AppKit
import NexusCore
@testable import NexusMasterSync
import XCTest

@MainActor
final class ClipboardOriginTests: XCTestCase {
    private func make() -> (ClipboardSync, NSPasteboard) {
        let board = NSPasteboard.withUniqueName()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sync = ClipboardSync(file: file, board: board)
        sync.recordHistory = true
        return (sync, board)
    }

    private func copy(_ text: String, to board: NSPasteboard, types: [String] = []) {
        board.clearContents()
        board.setString(text, forType: .string)
        for type in types { board.setData(Data(), forType: .init(type)) }
    }

    func testMacCopyShowsEvenWhenSyncIsOffAndIsNotSent() {
        let (sync, board) = make()
        defer { board.releaseGlobally() }
        var sent: [String] = []
        sync.forward = { sent.append($0) }
        copy("do mac", to: board)
        sync.tick(sync: false, imagePeer: nil, observe: true)
        XCTAssertEqual(sync.lastMac?.text, "do mac")
        XCTAssertEqual(sync.lastMac?.source, .mac)
        XCTAssertTrue(sent.isEmpty, "com a sincronização desligada nada vai para o celular")
        XCTAssertEqual(sync.items.first?.source, .mac)
    }

    func testMacCopyIsSentWhenSyncIsOn() {
        let (sync, board) = make()
        defer { board.releaseGlobally() }
        var sent: [String] = []
        sync.forward = { sent.append($0) }
        copy("para o celular", to: board)
        sync.tick(sync: true, imagePeer: nil, observe: true)
        XCTAssertEqual(sent, ["para o celular"])
        XCTAssertEqual(sync.lastMac?.text, "para o celular")
    }

    func testNothingIsReadWhenTheFeatureIsNotInUse() {
        let (sync, board) = make()
        defer { board.releaseGlobally() }
        copy("segredo", to: board)
        sync.tick(sync: false, imagePeer: nil, observe: false)
        XCTAssertNil(sync.lastMac)
        XCTAssertTrue(sync.items.isEmpty)
    }

    func testConcealedCopiesAreNeverShown() {
        let (sync, board) = make()
        defer { board.releaseGlobally() }
        copy("senha", to: board, types: ["org.nspasteboard.ConcealedType"])
        sync.tick(sync: true, imagePeer: nil, observe: true)
        XCTAssertNil(sync.lastMac)
    }

    func testAndroidCopyIsKeptSeparatelyFromTheMacOne() {
        let (sync, board) = make()
        defer { board.releaseGlobally() }
        copy("no mac", to: board)
        sync.tick(sync: true, imagePeer: nil, observe: true)
        var message = Message("clipboard")
        message.text = "no celular"
        sync.receive(message)
        XCTAssertEqual(sync.lastMac?.text, "no mac")
        XCTAssertEqual(sync.lastAndroid?.text, "no celular")
        XCTAssertEqual(sync.lastAndroid?.source, .android)
    }

    func testOldHistoryFilesWithoutASourceStillLoad() throws {
        let json = #"[{"id":"a","text":"antigo","date":0,"pinned":false}]"#
        let items = try JSONDecoder().decode([ClipboardItem].self, from: Data(json.utf8))
        XCTAssertEqual(items.first?.text, "antigo")
        XCTAssertNil(items.first?.source)
    }
}
