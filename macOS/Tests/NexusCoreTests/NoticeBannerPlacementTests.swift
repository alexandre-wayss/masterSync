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

    func testEachPositionSitsWhereItsNameSays() {
        let size = CGSize(width: 372, height: 90)
        let topCenter = NoticeBannerPlacement.frame(size: size, in: screen, position: .topCenter)
        XCTAssertEqual(topCenter.midX, screen.midX)
        XCTAssertEqual(topCenter.maxY, screen.maxY - 12)
        let bottomRight = NoticeBannerPlacement.frame(size: size, in: screen, position: .bottomRight)
        XCTAssertEqual(bottomRight.maxX, screen.maxX - 16)
        XCTAssertEqual(bottomRight.minY, screen.minY + 12)
        let bottomLeft = NoticeBannerPlacement.frame(size: size, in: screen, position: .bottomLeft)
        XCTAssertEqual(bottomLeft.minX, screen.minX + 16)
        XCTAssertEqual(bottomLeft.minY, screen.minY + 12)
        let topLeft = NoticeBannerPlacement.frame(size: size, in: screen, position: .topLeft)
        XCTAssertEqual(topLeft.minX, screen.minX + 16)
        XCTAssertEqual(topLeft.maxY, screen.maxY - 12)
        let bottomCenter = NoticeBannerPlacement.frame(size: size, in: screen, position: .bottomCenter)
        XCTAssertEqual(bottomCenter.midX, screen.midX)
    }

    func testEveryPositionStaysOnATinyScreen() {
        let tiny = CGRect(x: 0, y: 0, width: 300, height: 400)
        for position in NoticeBannerPosition.allCases {
            let frame = NoticeBannerPlacement.frame(size: CGSize(width: 372, height: 900), in: tiny, position: position)
            XCTAssertTrue(tiny.contains(frame), "\(position): \(frame)")
        }
    }

    func testAStoredPositionIsReadBackAndUnknownFallsBackToTopRight() {
        XCTAssertEqual(NoticeBannerPosition(stored: "bottomCenter"), .bottomCenter)
        XCTAssertEqual(NoticeBannerPosition(stored: "nope"), .topRight)
        XCTAssertEqual(NoticeBannerPosition(stored: nil), .topRight)
    }

    func testTheStackWaitsFullyOutsideTheScreenBeforeSlidingIn() {
        let full = CGRect(x: 0, y: 0, width: 1440, height: 900)
        for position in NoticeBannerPosition.allCases {
            let target = NoticeBannerPlacement.frame(size: CGSize(width: 388, height: 140), in: screen, position: position)
            let start = NoticeBannerPlacement.offscreen(target, screen: full, position: position)
            XCTAssertFalse(start.intersects(full), "\(position): \(start)")
            // It only travels along one axis, so it slides straight in.
            XCTAssertTrue(start.minX == target.minX || start.minY == target.minY, "\(position)")
        }
        let right = NoticeBannerPlacement.offscreen(CGRect(x: 1036, y: 700, width: 388, height: 140), screen: full, position: .topRight)
        XCTAssertEqual(right.minX, full.maxX + 8)
        let bottom = NoticeBannerPlacement.offscreen(CGRect(x: 526, y: 37, width: 388, height: 140), screen: full, position: .bottomCenter)
        XCTAssertEqual(bottom.maxY, full.minY - 8)
    }

    func testAStoredSoundIsReadBackAndTheDefaultIsGlass() {
        XCTAssertEqual(NoticeSound(stored: "none"), NoticeSound.none)
        XCTAssertNil(NoticeSound.none.systemName)
        XCTAssertEqual(NoticeSound(stored: "pop").systemName, "Pop")
        XCTAssertEqual(NoticeSound(stored: nil), .glass)
        XCTAssertEqual(NoticeSound(stored: "nope"), .glass)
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
