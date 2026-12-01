import AppKit
import NexusCore
@testable import NexusMasterSync
import SwiftUI
import XCTest

@MainActor
final class AppsKeyboardTests: XCTestCase {
    func testSearchCommandsNavigateAndOpenTheSelectedResult() async throws {
        _ = NSApplication.shared
        let apps = [
            AndroidApp(component: "com.example.beta/.Main", label: "Beta"),
            AndroidApp(component: "com.example.alfa/.Main", label: "Alfa")
        ]
        let data = AppsScreenData(phoneName: "Android", apps: apps, listLoaded: true, pins: [], icons: [:],
                                  active: true, launcherAvailable: true, canLaunch: true,
                                  needsWirelessSetup: false, session: nil)
        var opened: [String] = []
        let actions = AppsScreenActions(open: { opened.append($0.id) })
        let host = NSHostingView(rootView: AppsScreen(data: data, actions: actions).frame(width: 800, height: 650))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 650),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))

        let field = try XCTUnwrap(findSearchField(in: host))
        let delegate = try XCTUnwrap(field.delegate)
        let editor = NSTextView()
        func command(_ selector: Selector) -> Bool {
            delegate.control?(field, textView: editor, doCommandBy: selector) ?? false
        }

        XCTAssertTrue(command(#selector(NSResponder.moveDown(_:))))
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(command(#selector(NSResponder.insertNewline(_:))))
        XCTAssertEqual(opened, [apps[0].id])

        field.stringValue = "ALF"
        delegate.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: field))
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(command(#selector(NSResponder.insertNewline(_:))))
        XCTAssertEqual(opened.last, apps[1].id)

        XCTAssertTrue(command(#selector(NSResponder.cancelOperation(_:))))
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(field.stringValue, "")
    }

    private func findSearchField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.placeholderString == "Buscar apps…" { return field }
        return view.subviews.lazy.compactMap { self.findSearchField(in: $0) }.first
    }
}
