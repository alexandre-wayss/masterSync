import AppKit

/// Closing the window leaves the app running in the menu bar only (no Dock icon); opening it brings the Dock icon back.
enum DockPresence {
    struct WindowInfo {
        let isVisible: Bool
        let isMiniaturized: Bool
        let isPanel: Bool
        let isNormalLevel: Bool
        let canBecomeMain: Bool

        init(isVisible: Bool, isMiniaturized: Bool, isPanel: Bool, isNormalLevel: Bool, canBecomeMain: Bool) {
            self.isVisible = isVisible
            self.isMiniaturized = isMiniaturized
            self.isPanel = isPanel
            self.isNormalLevel = isNormalLevel
            self.canBecomeMain = canBecomeMain
        }

        @MainActor init(_ window: NSWindow) {
            self.init(isVisible: window.isVisible, isMiniaturized: window.isMiniaturized, isPanel: window is NSPanel,
                      isNormalLevel: window.level == .normal, canBecomeMain: window.canBecomeMain)
        }

        /// A window of the app that the person opened and can see in the Dock: not a pop-up, card or the menu bar panel.
        var keepsTheDockIcon: Bool {
            (isVisible || isMiniaturized) && !isPanel && isNormalLevel && canBecomeMain
        }
    }

    static func policy(for windows: [WindowInfo]) -> NSApplication.ActivationPolicy {
        windows.contains(where: \.keepsTheDockIcon) ? .regular : .accessory
    }
}

/// Watches the app's windows and switches between Dock + menu bar and menu bar only.
@MainActor
final class DockPresenceController {
    static let shared = DockPresenceController()
    private var observers: [NSObjectProtocol] = []
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        let center = NotificationCenter.default
        for name in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
                     NSWindow.didBecomeMainNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // Closing is still in progress when the notification fires: look again on the next turn.
                Task { @MainActor in self?.update() }
            })
        }
    }

    /// Call before opening the window from the menu bar, so the Dock icon is back when it appears.
    func showDockIcon() {
        NSApp.setActivationPolicy(.regular)
    }

    func update() {
        let policy = DockPresence.policy(for: NSApp.windows.map(DockPresence.WindowInfo.init))
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
    }
}
