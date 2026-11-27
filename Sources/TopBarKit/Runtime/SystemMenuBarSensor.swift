import AppKit
import Observation
import SwiftUI

// Tells whether the system menu bar is shown through a zero-length status item, whose window occlusion state follows
// the menu bar on the desktop, on full-screen Spaces, and when opened from the keyboard.
@Observable
final class SystemMenuBarSensor {
    // Known limitation: on notched MacBooks with a crowded menu bar, a zero-length `NSStatusItem` can be pushed behind
    // the notch and never report `.visible`.
    private(set) var isMenuBarShown: Bool

    @ObservationIgnored private let statusItem: NSStatusItem
    @ObservationIgnored private var occlusionObserver: (any NSObjectProtocol)?

    init?() {
        let statusItem = NSStatusBar.system.statusItem(withLength: 0)
        guard let window = statusItem.button?.window else {
            NSStatusBar.system.removeStatusItem(statusItem)
            return nil
        }
        self.statusItem = statusItem
        isMenuBarShown = window.occlusionState.contains(.visible)
        occlusionObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification,
            object: window,
            queue: nil
        ) { [weak self, weak window] _ in
            MainActor.assumeIsolated {
                guard let self, let window else { return }
                self.isMenuBarShown = window.occlusionState.contains(.visible)
            }
        }
    }

    isolated deinit {
        if let occlusionObserver {
            NotificationCenter.default.removeObserver(occlusionObserver)
        }
        NSStatusBar.system.removeStatusItem(statusItem)
    }
}

extension EnvironmentValues {
    @Entry var isSystemMenuBarShown = false
}

// Passes `SystemMenuBarSensor.isMenuBarShown` down as `EnvironmentValues.isSystemMenuBarShown` so only views reading
// it redraw when it changes.
struct SystemMenuBarEnvironment: ViewModifier {
    let sensor: SystemMenuBarSensor

    func body(content: Content) -> some View {
        content.environment(\.isSystemMenuBarShown, sensor.isMenuBarShown)
    }
}
