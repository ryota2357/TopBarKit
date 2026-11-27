import AppKit
import SkyLightBridge
import SwiftUI

class OverlayPanel: NSPanel {
    let stickySpace: StickySpace

    init(level: NSWindow.Level, stickySpace: StickySpace) {
        self.stickySpace = stickySpace
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        // In a sticky space, having none of the flags for showing on every Space is what makes the panel fade out
        // during Mission Control. With them, it would stay shown above Mission Control.
        collectionBehavior = []
    }

    func show() {
        if canBecomeKey {
            makeKeyAndOrderFront(nil)
        } else {
            orderFrontRegardless()
        }
        // `StickySpace.add` requires the window to already be on screen.
        stickySpace.add(self)
    }

    // By default, AppKit pushes windows below the system menu bar's level out from under the menu bar, whereas
    // TopBarKit positions its panels explicitly—placing the bar under the menu bar on purpose.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

struct WeakPanelReference {
    weak var panel: OverlayPanel?
}

extension EnvironmentValues {
    // Weak, because the panel owns the view.
    @Entry var hostingPanel = WeakPanelReference()
}
