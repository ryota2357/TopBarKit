import AppKit
import SkyLightBridge
import SwiftUI
import Testing

@testable import TopBarKit

@Suite struct PopupFrameTests {
    private let screen = CGRect(x: 100, y: 50, width: 1000, height: 800)

    @Test func `places popup below the anchor aligned to its left edge`() {
        let anchor = CGRect(x: 200, y: 818, width: 50, height: 32)
        let frame = popupFrame(anchor: anchor, size: CGSize(width: 200, height: 100), distance: 4, in: screen)
        #expect(frame == CGRect(x: 200, y: 714, width: 200, height: 100))
    }

    @Test func `clamps popup to the right edge of the screen`() {
        let anchor = CGRect(x: 1000, y: 818, width: 50, height: 32)
        let frame = popupFrame(anchor: anchor, size: CGSize(width: 200, height: 100), distance: 4, in: screen)
        #expect(frame.maxX == screen.maxX)
    }

    @Test func `clamps popup to the bottom edge of the screen`() {
        let anchor = CGRect(x: 200, y: 100, width: 50, height: 32)
        let frame = popupFrame(anchor: anchor, size: CGSize(width: 200, height: 100), distance: 4, in: screen)
        #expect(frame.minY == screen.minY)
    }

    @Test func `keeps top and left edges on screen when popup exceeds screen size`() {
        let anchor = CGRect(x: 200, y: 818, width: 50, height: 32)
        let frame = popupFrame(anchor: anchor, size: CGSize(width: 1200, height: 1000), distance: 4, in: screen)
        #expect(frame.minX == screen.minX)
        #expect(frame.maxY == screen.maxY)
    }

    @Test func `overlaps the anchor for negative distance and clamps to the top edge`() {
        let anchor = CGRect(x: 200, y: 700, width: 50, height: 32)
        let overlapping = popupFrame(anchor: anchor, size: CGSize(width: 200, height: 100), distance: -10, in: screen)
        #expect(overlapping.maxY == anchor.minY + 10)

        let clamped = popupFrame(anchor: anchor, size: CGSize(width: 200, height: 100), distance: -500, in: screen)
        #expect(clamped.maxY == screen.maxY)
    }
}

@Suite struct PopupDismissalTests {
    private final class StubWindow {
        let parent: StubWindow?

        init(parent: StubWindow? = nil) {
            self.parent = parent
        }
    }

    private let bar = StubWindow()
    private let anchor = CGRect(x: 100, y: 768, width: 50, height: 32)
    private let onAnchor = CGPoint(x: 120, y: 780)

    private func shouldClose(
        _ popup: StubWindow,
        onMouseDown type: NSEvent.EventType = .leftMouseDown,
        in clickedWindow: StubWindow?,
        at location: CGPoint
    ) -> Bool {
        shouldClosePopup(
            popup,
            onMouseDown: type,
            in: clickedWindow,
            at: location,
            anchor: anchor,
            parentOf: \.parent
        )
    }

    @Test func `mouse down in another app closes the popup`() {
        let popup = StubWindow(parent: bar)
        #expect(shouldClose(popup, in: nil, at: onAnchor))
    }

    @Test func `mouse down in the popup or a nested popup keeps it open`() {
        let popup = StubWindow(parent: bar)
        let child = StubWindow(parent: popup)
        #expect(!shouldClose(popup, in: popup, at: .zero))
        #expect(!shouldClose(popup, in: child, at: .zero))
    }

    @Test func `mouse down in the parent popup closes the nested popup`() {
        let popup = StubWindow(parent: bar)
        let child = StubWindow(parent: popup)
        #expect(shouldClose(child, in: popup, at: .zero))
    }

    @Test func `left mouse down on the anchor keeps the popup open`() {
        let popup = StubWindow(parent: bar)
        #expect(!shouldClose(popup, in: bar, at: onAnchor))
    }

    @Test func `right mouse down on the anchor closes the popup`() {
        let popup = StubWindow(parent: bar)
        #expect(shouldClose(popup, onMouseDown: .rightMouseDown, in: bar, at: onAnchor))
    }

    @Test func `left mouse down outside the anchor closes the popup`() {
        let popup = StubWindow(parent: bar)
        let outsideAnchor = CGPoint(x: anchor.maxX + 10, y: onAnchor.y)
        #expect(shouldClose(popup, in: bar, at: outsideAnchor))
    }

    @Test func `left mouse down at anchor coordinates in another window closes the popup`() {
        let popup = StubWindow(parent: bar)
        let otherBar = StubWindow()
        #expect(shouldClose(popup, in: otherBar, at: onAnchor))
    }
}

extension GUITests {
    @Suite struct PopupLiveUpdateTests {
        @Test func `updates open popup on anchor state change without resetting popup state`() async throws {
            _ = NSApplication.shared
            NSApp.setActivationPolicy(.accessory)
            let stickySpace = try StickySpace()
            let panel = OverlayPanel(level: .normal, stickySpace: stickySpace)
            panel.setFrame(CGRect(x: 100, y: 500, width: 200, height: 32), display: false)

            let triggerCenter = TriggerCenter()
            var rendered: (label: String, counter: Int)?
            let bar = Bar {
                Region(.left) {
                    LivePopupAnchor { label, counter in
                        rendered = (label, counter)
                    }
                }
            }._makeBar()
            panel.contentView = NSHostingView(
                rootView: bar.content
                    .environment(\.hostingPanel, WeakPanelReference(panel: panel))
                    .environment(\.triggerCenter, triggerCenter)
            )
            panel.show()
            defer {
                withExtendedLifetime(stickySpace) {
                    panel.contentView = nil
                    panel.close()
                }
            }

            await flushMainLoop()
            #expect(rendered?.label == "before")
            #expect(rendered?.counter == 0)

            triggerCenter.dispatch(Trigger(name: "bump"))
            await flushMainLoop()
            #expect(rendered?.label == "before")
            #expect(rendered?.counter == 1)

            triggerCenter.dispatch(Trigger(name: "update", values: ["label": "after"]))
            await flushMainLoop()
            #expect(rendered?.label == "after")
            #expect(rendered?.counter == 1)
        }
    }
}

private struct LivePopupAnchor: BarContent {
    let onRender: (String, Int) -> Void
    @State private var isOpen = true
    @State private var label = "before"

    var body: some BarContent {
        // `label` is read only inside the popup closure, not in the anchor itself.
        Item("anchor")
            .onTrigger("update") { trigger in
                label = trigger["label"] ?? label
            }
            .popup(isPresented: $isOpen) {
                LivePopupContent(label: label, onRender: onRender)
            }
    }
}

private struct LivePopupContent: PopupContent {
    let label: String
    let onRender: (String, Int) -> Void
    @State private var counter = 0

    var body: some PopupContent {
        let _ = onRender(label, counter)
        Item("\(label)-\(counter)")
            .onTrigger("bump") { _ in
                counter += 1
            }
    }
}
