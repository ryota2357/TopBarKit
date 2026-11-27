import AppKit
import SkyLightBridge
import SwiftUI

final class BarWindow {
    // Below apps' windows, so that the bar never covers them.
    private static let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.backstopMenu)))

    // AppKit puts the screen with the system menu bar first.
    private static var menuBarScreen: NSScreen? {
        NSScreen.screens.first
    }

    private let panel: OverlayPanel
    private var settings: BarSettings
    private var screenObserver: (any NSObjectProtocol)?

    init<Root: TopBar>(
        showing bar: Root,
        in stickySpace: StickySpace,
        menuBarSensor: SystemMenuBarSensor,
        triggerCenter: TriggerCenter
    ) throws(BarLaunchError) {
        guard let screen = Self.menuBarScreen else {
            throw .noScreen
        }
        settings = BarSettings()
        panel = OverlayPanel(level: Self.level, stickySpace: stickySpace)

        let settingsBox = SettingsBox()
        let rootView = BarRootView(bar: bar, settingsBox: settingsBox) { [weak self] settings in
            guard let self, self.settings != settings else { return }
            self.settings = settings
            if let screenFrame = Self.menuBarScreen?.frame {
                updateFrame(on: screenFrame)
            }
        }
        .modifier(SystemMenuBarEnvironment(sensor: menuBarSensor))
        .environment(\.hostingPanel, WeakPanelReference(panel: panel))
        .environment(\.triggerCenter, triggerCenter)
        let hostingView = NSHostingView(rootView: rootView)
        // The panel's size follows the bar's settings, not the size of the contents.
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        // Force an initial SwiftUI body evaluation inside the hosting view so `@State` on `TopBar` is installed and
        // `settingsBox.latest` holds the real initial height/margin before showing the panel. Reading through
        // `settingsBox` instead of waiting for `onChange(initial:)` avoids an initial flash at the default height,
        // because `onChange(initial:)` doesn't fire during `fittingSize`.
        _ = hostingView.fittingSize
        if let initialSettings = settingsBox.latest {
            settings = initialSettings
        }
        updateFrame(on: screen.frame)
        panel.show()

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let screen = Self.menuBarScreen else { return }
                self.updateFrame(on: screen.frame)
            }
        }
    }

    isolated deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        panel.contentView = nil
        panel.close()
    }

    static func barFrame(on screenFrame: CGRect, for settings: BarSettings) -> CGRect {
        let height = max(0, settings.height)
        let left = max(0, settings.margin.left)
        let right = max(0, settings.margin.right)
        let top = max(0, settings.margin.top)
        return CGRect(
            x: screenFrame.minX + left,
            y: screenFrame.maxY - top - height,
            width: max(0, screenFrame.width - left - right),
            height: height
        )
    }

    private func updateFrame(on screenFrame: CGRect) {
        panel.setFrame(Self.barFrame(on: screenFrame, for: settings), display: true)
    }
}

private final class SettingsBox {
    var latest: BarSettings?
}

private struct BarRootView<Root: TopBar>: View {
    let bar: Root
    let settingsBox: SettingsBox
    let onSettingsChange: (BarSettings) -> Void

    var body: some View {
        let resolved = bar.body._makeBar()
        settingsBox.latest = resolved.settings
        let behavior = resolved.settings.menuBarBehavior
        // Without a staying region, the bar fades as a whole, so that its background doesn't remain behind the system
        // menu bar. Otherwise the background stays too, and each remaining region fades by itself.
        let (barBehavior, defaultRegionBehavior): (SystemMenuBarBehavior, SystemMenuBarBehavior) =
            resolved.hasStayingRegion ? (.stay, behavior) : (behavior, .stay)
        return resolved.content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(MenuBarFadeModifier(behavior: barBehavior))
            .modifier(TriggerListModifier(triggers: resolved.layoutTriggers))
            .environment(\.defaultRegionMenuBarBehavior, defaultRegionBehavior)
            // Left and right in TopBarKit are leading and trailing in SwiftUI.
            .environment(\.layoutDirection, .leftToRight)
            .onChange(of: resolved.settings, initial: true) { _, settings in
                onSettingsChange(settings)
            }
    }
}
