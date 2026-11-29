@testable import NexusMasterSync
import XCTest

final class NoticeBannerPlacementTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 25, width: 1440, height: 850)

    func testSitsInTheTopRightCornerUnderTheMenuBar() {
        let frame = NoticeBannerPlacement.frame(size: CGSize(width: 372, height: 90), in: screen)
        XCTAssertEqual(frame.maxX, screen.maxX - 16)
        XCTAssertEqual(frame.maxY, screen.maxY - 12)
        XCTAssertEqual(frame.size, CGSize(width: 372, height: 90))
    }

    func testStaysInsideASecondDisplayThatDoesNotStartAtZero() {
        let second = CGRect(x: 1440, y: -200, width: 1920, height: 1080)
        let frame = NoticeBannerPlacement.frame(size: CGSize(width: 372, height: 300), in: second)
        XCTAssertTrue(second.contains(frame), "\(frame) deveria caber em \(second)")
        XCTAssertEqual(frame.maxX, second.maxX - 16)
    }

    func testATooTallCardIsCutToTheScreenInsteadOfLeavingIt() {
        let frame = NoticeBannerPlacement.frame(size: CGSize(width: 372, height: 5_000), in: screen)
        XCTAssertTrue(screen.contains(frame))
    }

    func testATooWideCardOnATinyScreenStillFits() {
        let tiny = CGRect(x: 0, y: 0, width: 300, height: 400)
        let frame = NoticeBannerPlacement.frame(size: CGSize(width: 372, height: 90), in: tiny)
        XCTAssertTrue(tiny.contains(frame))
    }

    func testTheScreenUnderThePointerWinsOverTheMainOne() {
        let left = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let right = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        XCTAssertEqual(NoticeBannerPlacement.screen(containing: CGPoint(x: 2000, y: 500), among: [left, right], fallback: left), right)
        XCTAssertEqual(NoticeBannerPlacement.screen(containing: CGPoint(x: 100, y: 500), among: [left, right], fallback: right), left)
        XCTAssertEqual(NoticeBannerPlacement.screen(containing: CGPoint(x: 9_999, y: 9_999), among: [left, right], fallback: left), left)
    }
}
