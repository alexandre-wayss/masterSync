@testable import NexusMasterSync
import XCTest

final class MiniPlayerTests: XCTestCase {
    func testNoMediaIsHidden() {
        XCTAssertEqual(MiniPlayerPresentation().view(hasMedia: false), .hidden)
        var expanded = MiniPlayerPresentation()
        expanded.expanded = true
        XCTAssertEqual(expanded.view(hasMedia: false), .hidden)
    }

    func testMediaStartsMini() {
        XCTAssertEqual(MiniPlayerPresentation().view(hasMedia: true), .mini)
    }

    func testExpandAndCollapse() {
        var presentation = MiniPlayerPresentation()
        presentation.toggleExpanded()
        XCTAssertEqual(presentation.view(hasMedia: true), .full)
        presentation.toggleExpanded()
        XCTAssertEqual(presentation.view(hasMedia: true), .mini)
    }

    func testMediaDisappearingHides() {
        let presentation = MiniPlayerPresentation()
        XCTAssertEqual(presentation.view(hasMedia: true), .mini)
        XCTAssertEqual(presentation.view(hasMedia: false), .hidden)
    }
}
