import CoreGraphics
@testable import NexusMasterSync
import XCTest

final class RemoteStageLayoutTests: XCTestCase {
    func testPortraitUsesHeightWithoutStretching() {
        let size = RemoteStage.fit(in: CGSize(width: 750, height: 430), ratio: 9.0 / 20, border: 3)
        XCTAssertEqual(size.height, 424, accuracy: 0.001)
        XCTAssertEqual(size.width / size.height, 9.0 / 20, accuracy: 0.001)
    }

    func testLandscapeUsesWidthWithoutCropping() {
        let size = RemoteStage.fit(in: CGSize(width: 750, height: 430), ratio: 20.0 / 9, border: 3)
        XCTAssertEqual(size.width, 744, accuracy: 0.001)
        XCTAssertEqual(size.width / size.height, 20.0 / 9, accuracy: 0.001)
    }
}
