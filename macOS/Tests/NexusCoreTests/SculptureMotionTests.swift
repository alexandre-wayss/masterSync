@testable import NexusMasterSync
import XCTest

final class SculptureMotionTests: XCTestCase {
    private func sample(_ motion: inout SculptureMotion, _ time: Double,
                        mode: SculptureAnimation = .full, fraction: Float = 0,
                        transfer: Bool = false) -> SculptureMotion.Pose {
        motion.sample(at: time, mode: mode, targetGap: 0.025, isConnecting: false,
                      fraction: fraction, transferring: transfer, charging: false, mediaSpeed: 0)
    }

    func testEntranceSettlesWithoutRestartingTheIdleCycle() {
        var motion = SculptureMotion()
        motion.reset(gap: 0.025)
        motion.begin(entrance: true)
        let entry = sample(&motion, 0)
        XCTAssertGreaterThan(entry.gap, 0.4)
        XCTAssertTrue(entry.active)
        for time in 1...17 { _ = sample(&motion, Double(time) / 10) }
        let idle = sample(&motion, 1.8)
        XCTAssertEqual(idle.gap, 0.025, accuracy: 0.001)
        XCTAssertFalse(idle.active)
        let later = sample(&motion, 1.9)
        XCTAssertNotEqual(idle.roll, later.roll)
    }

    func testHigherPriorityFadesAnAccentAndDropsAnIncomingBurst() {
        var motion = SculptureMotion()
        _ = sample(&motion, 0)
        motion.receive(.notice)
        for time in 1...3 {
            motion.receive(.notice)
            _ = sample(&motion, Double(time) / 10)
        }
        motion.receive(.error)
        motion.receive(.notice)
        let outgoing = sample(&motion, 0.4)
        XCTAssertEqual(outgoing.effect.x, Float(SculptureEvent.notice.rawValue))
        _ = sample(&motion, 0.5)
        let error = sample(&motion, 0.6)
        XCTAssertEqual(error.effect.x, Float(SculptureEvent.error.rawValue))
        XCTAssertLessThan(error.effect.y, 0)
        for time in 7...21 { _ = sample(&motion, Double(time) / 10) }
        XCTAssertEqual(sample(&motion, 2.2).effect.y, 0)
    }

    func testProgressDrivesTheParticlesAndReducedMotionSuppressesThem() {
        var motion = SculptureMotion()
        let start = sample(&motion, 0, transfer: true)
        for time in 1...9 { _ = sample(&motion, Double(time) / 10, fraction: 0.8, transfer: true) }
        let later = sample(&motion, 1, fraction: 0.8, transfer: true)
        XCTAssertGreaterThan(later.transfer.x, start.transfer.x)
        XCTAssertGreaterThan(later.transfer.y, start.transfer.y)
        XCTAssertGreaterThan(later.orbit, 0.9)
        let fading = sample(&motion, 1.08)
        XCTAssertGreaterThan(fading.transfer.y, 0)
        XCTAssertLessThan(fading.transfer.y, later.transfer.y)
        XCTAssertGreaterThan(fading.orbit, 0)
        XCTAssertLessThan(fading.orbit, later.orbit)
        let reducedMode = SculptureAnimation.full.respecting(reduceMotion: true)
        let reduced = sample(&motion, 1.1, mode: reducedMode, fraction: 0.8, transfer: true)
        XCTAssertEqual(reduced.transfer, .zero)
        XCTAssertEqual(reduced.orbit, 0)
        XCTAssertEqual(reduced.tilt, .zero)
        XCTAssertEqual(reduced.gap, 0.025)
        XCTAssertEqual(reducedMode.frameRate(active: true), 0)
    }

    func testReducedMotionKeepsTheSameChromePoseAcrossConnectionChanges() {
        var motion = SculptureMotion()
        let open = motion.sample(at: 0, mode: .off, targetGap: 0.29, isConnecting: false,
                                 fraction: 0, transferring: false, charging: false, mediaSpeed: 0)
        let connected = sample(&motion, 1, mode: .off)
        XCTAssertEqual(open.gap, connected.gap)
        XCTAssertEqual(open.tilt, connected.tilt)
        XCTAssertEqual(open.sheen, connected.sheen)
    }

    func testScannerLightFollowsReceivedBytesAndFadesAfterVerification() {
        var motion = SculptureMotion()
        func scan(_ time: Double, fraction: Float, active: Bool) -> SculptureMotion.Pose {
            motion.sample(at: time, mode: .full, targetGap: 0.025, isConnecting: false,
                          fraction: fraction, transferring: active, charging: false, mediaSpeed: 0, scanning: active)
        }
        _ = scan(0, fraction: 0.2, active: true)
        let early = scan(0.1, fraction: 0.2, active: true)
        let later = scan(0.2, fraction: 0.8, active: true)
        XCTAssertGreaterThan(later.scanner.x, early.scanner.x)
        XCTAssertGreaterThan(later.scanner.y, 0)
        XCTAssertEqual(later.orbit, 0)
        let ending = scan(0.3, fraction: 0, active: false)
        XCTAssertEqual(ending.scanner.x, later.scanner.x, accuracy: 0.001)
        XCTAssertLessThan(ending.scanner.y, later.scanner.y)
    }

    func testTransferOrbitStaysVisibleDuringVerificationAtTheReportedFraction() {
        var motion = SculptureMotion()
        for step in 0...12 {
            _ = sample(&motion, Double(step) / 10, fraction: 0.9, transfer: true)
        }
        let verifying = motion.sample(at: 1.3, mode: .full, targetGap: 0.025, isConnecting: false,
                                      fraction: 1, transferring: false, charging: false, mediaSpeed: 0,
                                      verifyingTransfer: true)
        XCTAssertGreaterThan(verifying.orbit, 0.5)
        XCTAssertGreaterThan(verifying.transfer.x, 0.9)
        XCTAssertLessThanOrEqual(verifying.transfer.x, 1)
    }

    func testAConfirmedTorchOffCanReplaceTorchOn() {
        var motion = SculptureMotion()
        _ = sample(&motion, 0)
        motion.receive(.torchOn)
        _ = sample(&motion, 0.10)
        motion.receive(.torchOff)
        for step in 2...4 { _ = sample(&motion, Double(step) / 10) }
        let off = sample(&motion, 0.50)
        XCTAssertEqual(off.effect.x, Float(SculptureEvent.torchOff.rawValue))
        XCTAssertLessThan(off.effect.y, 0)
    }

    func testSuspensionFreezesTheClockAndDiscardsStaleFeedback() {
        var motion = SculptureMotion()
        motion.receive(.sms)
        _ = sample(&motion, 0)
        let before = sample(&motion, 0.08)
        motion.suspend()
        let after = sample(&motion, 30)
        XCTAssertEqual(before.roll, after.roll)
        XCTAssertEqual(after.effect.y, 0)
    }

    func testVisibilityRequiresAnIntersectionWithTheViewport() {
        XCTAssertTrue(SculptureViewport.isVisible(.init(x: 0, y: -30, width: 200, height: 50), height: 500))
        XCTAssertFalse(SculptureViewport.isVisible(.init(x: 0, y: -50, width: 200, height: 50), height: 500))
        XCTAssertFalse(SculptureViewport.isVisible(.init(x: 0, y: 500, width: 200, height: 50), height: 500))
    }
}
