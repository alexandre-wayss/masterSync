import AppKit
@testable import NexusMasterSync
import XCTest

final class DockPresenceTests: XCTestCase {
    private func window(visible: Bool = true, minimized: Bool = false, panel: Bool = false,
                        normalLevel: Bool = true, canBecomeMain: Bool = true) -> DockPresence.WindowInfo {
        DockPresence.WindowInfo(isVisible: visible, isMiniaturized: minimized, isPanel: panel,
                                isNormalLevel: normalLevel, canBecomeMain: canBecomeMain)
    }

    func testAnOpenWindowKeepsTheDockIcon() {
        XCTAssertEqual(DockPresence.policy(for: [window()]), .regular)
    }

    func testNoWindowsMeansMenuBarOnly() {
        XCTAssertEqual(DockPresence.policy(for: []), .accessory)
    }

    func testAMinimizedWindowStillKeepsTheDockIcon() {
        XCTAssertEqual(DockPresence.policy(for: [window(visible: false, minimized: true)]), .regular)
    }

    func testClosedHiddenWindowsDoNotCount() {
        XCTAssertEqual(DockPresence.policy(for: [window(visible: false)]), .accessory)
    }

    func testThePopupsAndTheMenuBarPanelDoNotKeepTheDockIcon() {
        let panel = window(panel: true)
        let floating = window(normalLevel: false)
        let notMain = window(canBecomeMain: false)
        XCTAssertEqual(DockPresence.policy(for: [panel, floating, notMain]), .accessory)
    }

    func testOneRealWindowAmongPopupsIsEnough() {
        XCTAssertEqual(DockPresence.policy(for: [window(panel: true), window()]), .regular)
    }
}
