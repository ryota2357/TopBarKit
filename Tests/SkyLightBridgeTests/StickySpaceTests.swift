import AppKit
import Foundation
import Testing

@testable import SkyLightBridge

@Suite struct StickySpaceTests {
    @Test func `resolves required SkyLight functions`() {
        #expect(throws: Never.self) { try StickySpace.Functions() }
    }

    @Test nonisolated func `creation error is usable off the main actor`() {
        let error: any Sendable = StickySpace.CreationError.refused
        #expect(error as? StickySpace.CreationError == .refused)
        #expect(StickySpace.CreationError.missingFunction(name: "f") != .refused)
    }

    @Test(.requiresGUISession)
    func `creates a sticky space and adds a window to it`() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        let space = try StickySpace()
        let panel = NSPanel(
            contentRect: CGRect(x: 100, y: 100, width: 100, height: 40),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.orderFrontRegardless()
        defer {
            // Keep `space` alive until the window is closed, per `StickySpace`'s lifetime contract.
            withExtendedLifetime(space) {
                panel.close()
            }
        }

        space.add(panel)
    }
}

extension Trait where Self == ConditionTrait {
    // Gates tests that create windows or post events, which require a logged-in GUI session and appear on screen.
    fileprivate static var requiresGUISession: Self {
        .enabled(
            if: ProcessInfo.processInfo.environment["TOPBARKIT_GUI_TESTS"] != nil,
            "set TOPBARKIT_GUI_TESTS=1 to run tests that show windows"
        )
    }
}
