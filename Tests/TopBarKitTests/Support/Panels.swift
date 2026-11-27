import AppKit
import Foundation
import SwiftUI
import Testing

// GUI tests share process-wide NSApp windows and NSEvent monitors, so they must not run concurrently.
@Suite(.requiresGUISession, .serialized) enum GUITests {}

extension Trait where Self == ConditionTrait {
    // Gates tests that create windows or post events, which require a logged-in GUI session and appear on screen.
    static var requiresGUISession: Self {
        .enabled(
            if: ProcessInfo.processInfo.environment["TOPBARKIT_GUI_TESTS"] != nil,
            "set TOPBARKIT_GUI_TESTS=1 to run tests that show windows"
        )
    }
}

func withPanel(_ view: some View, size: CGSize, body: (NSPanel) throws -> Void) rethrows {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    let panel = NSPanel(
        contentRect: CGRect(origin: CGPoint(x: 100, y: 100), size: size),
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: false
    )
    panel.isReleasedWhenClosed = false
    panel.contentView = NSHostingView(rootView: view)
    panel.orderFrontRegardless()
    spinMainRunLoop()
    defer {
        panel.contentView = nil
        panel.close()
    }
    try body(panel)
}

// `point` is in points from the panel's top-left corner.
func click(_ panel: NSPanel, at point: CGPoint, sourceLocation: SourceLocation = #_sourceLocation) throws {
    let location = CGPoint(x: point.x, y: panel.frame.height - point.y)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = try #require(
            NSEvent.mouseEvent(
                with: type,
                location: location,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            ),
            sourceLocation: sourceLocation
        )
        NSApp.sendEvent(event)
    }
    spinMainRunLoop()
}
