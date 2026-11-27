import AppKit
import SwiftUI

struct TogglePopupModifier<PopupBody: PopupContent>: ViewModifier {
    let distance: CGFloat
    let makeContent: @MainActor () -> PopupBody

    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .modifier(ClickModifier(action: { isPresented.toggle() }))
            .modifier(
                PresentedPopupModifier(
                    isPresented: $isPresented,
                    distance: distance,
                    makeContent: makeContent
                )
            )
    }
}

struct PresentedPopupModifier<PopupBody: PopupContent>: ViewModifier {
    @Binding var isPresented: Bool
    let distance: CGFloat
    let makeContent: @MainActor () -> PopupBody

    @State private var presenter = PopupPresenter<PopupRootView<PopupBody>>()
    @Environment(\.font) private var font
    @Environment(\.inheritedForegroundStyle) private var foregroundStyle
    @Environment(\.triggerCenter) private var triggerCenter
    @Environment(\.hostingPanel) private var hostingPanel

    func body(content: Content) -> some View {
        // The popup lives in a separate `NSHostingView`, so push refreshed root views whenever the anchor re-evaluates
        // while open. Keeping the same `Root` type preserves `@State` inside the popup.
        if presenter.isOpen {
            presenter.scheduleUpdate(distance: distance, makeRootView: makeRootViewBuilder())
        }
        return
            content
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .global)
            } action: { anchorFrame in
                presenter.anchorFrameInSwiftUIGlobal = anchorFrame
            }
            .onChange(of: isPresented, initial: true) { _, shouldOpen in
                if shouldOpen {
                    open()
                } else {
                    presenter.close()
                }
            }
            .onDisappear {
                presenter.close()
            }
    }

    private func open() {
        guard !presenter.isOpen else { return }
        guard let anchorPanel = hostingPanel.panel else {
            isPresented = false
            return
        }
        let isPresentedBinding = $isPresented
        presenter.open(
            from: anchorPanel,
            distance: distance,
            onClose: {
                isPresentedBinding.wrappedValue = false
            },
            makeRootView: makeRootViewBuilder()
        )
    }

    // Extract values before escaping closures so `self` (and `@State presenter`) is not captured into the panel.
    private func makeRootViewBuilder() -> @MainActor (OverlayPanel) -> PopupRootView<PopupBody> {
        let isPresentedBinding = $isPresented
        let makeContent = self.makeContent
        let dismiss = PopupDismissAction {
            isPresentedBinding.wrappedValue = false
        }
        let inheritedFont = font
        let inheritedStyle = foregroundStyle
        let inheritedTriggers = triggerCenter
        return { popupPanel in
            PopupRootView(
                makeContent: makeContent,
                font: inheritedFont,
                foregroundStyle: inheritedStyle,
                dismiss: dismiss,
                hostingPanel: WeakPanelReference(panel: popupPanel),
                triggerCenter: inheritedTriggers
            )
        }
    }
}

// Builds the popup's content inside its own `body` so observable values read while building it redraw the popup.
private struct PopupRootView<PopupBody: PopupContent>: View {
    let makeContent: () -> PopupBody
    let font: Font?
    let foregroundStyle: AnyShapeStyle?
    let dismiss: PopupDismissAction
    let hostingPanel: WeakPanelReference
    let triggerCenter: TriggerCenter?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            makeContent()._makeView()
        }
        .font(font)
        .modifier(OptionalForegroundStyleModifier(style: foregroundStyle))
        .environment(\.dismissPopup, dismiss)
        .environment(\.hostingPanel, hostingPanel)
        .environment(\.triggerCenter, triggerCenter)
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.fillsBarHeight, false)
        .environment(\.contentAxis, .vertical)
    }
}

private struct OptionalForegroundStyleModifier: ViewModifier {
    let style: AnyShapeStyle?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let style {
            content
                .foregroundStyle(style)
                .environment(\.inheritedForegroundStyle, style)
        } else {
            content
        }
    }
}

// Unlike the bar, a popup can become the key window so it can take text input.
private final class PopupPanel: OverlayPanel {
    private(set) weak var anchorPanel: OverlayPanel?

    init(openedFrom anchorPanel: OverlayPanel) {
        self.anchorPanel = anchorPanel
        super.init(level: .popUpMenu, stickySpace: anchorPanel.stickySpace)
    }

    override var canBecomeKey: Bool { true }
}

func shouldClosePopup<Window: AnyObject>(
    _ popup: Window,
    onMouseDown type: NSEvent.EventType,
    in clickedWindow: Window?,
    at location: CGPoint,
    anchor: CGRect,
    parentOf: (Window) -> Window?
) -> Bool {
    guard let clickedWindow else { return true }
    if isWindow(clickedWindow, inHierarchyOf: popup, parentOf: parentOf) {
        return false
    }
    // Left clicks on the anchor are handled by the anchor itself (such as toggling the popup).
    let isAnchorLeftClick = type == .leftMouseDown && clickedWindow === parentOf(popup) && anchor.contains(location)
    return !isAnchorLeftClick
}

private func isWindow<Window: AnyObject>(
    _ window: Window,
    inHierarchyOf ancestor: Window,
    parentOf: (Window) -> Window?
) -> Bool {
    var current: Window? = window
    while let candidate = current {
        if candidate === ancestor { return true }
        current = parentOf(candidate)
    }
    return false
}

private final class PopupHostingView<Root: View>: NSHostingView<Root> {
    var onContentSizeInvalidation: (() -> Void)?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        onContentSizeInvalidation?()
    }
}

func popupFrame(anchor: CGRect, size: CGSize, distance: CGFloat, in screenFrame: CGRect) -> CGRect {
    let x = max(screenFrame.minX, min(anchor.minX, screenFrame.maxX - size.width))
    let y = min(screenFrame.maxY - size.height, max(screenFrame.minY, anchor.minY - distance - size.height))
    return CGRect(origin: CGPoint(x: x, y: y), size: size)
}

final class PopupPresenter<Root: View> {
    private final class Presentation {
        let panel: PopupPanel
        let hostingView: PopupHostingView<Root>
        weak var anchorPanel: OverlayPanel?
        var distance: CGFloat
        var hasShown = false
        var isFitScheduled = false
        var pendingRootViewUpdate: (@MainActor (OverlayPanel) -> Root)?
        let eventMonitors: [Any]
        let anchorPanelObserver: any NSObjectProtocol
        let screenObserver: any NSObjectProtocol
        let onClose: @MainActor () -> Void

        init(
            panel: PopupPanel,
            hostingView: PopupHostingView<Root>,
            anchorPanel: OverlayPanel,
            distance: CGFloat,
            eventMonitors: [Any],
            anchorPanelObserver: any NSObjectProtocol,
            screenObserver: any NSObjectProtocol,
            onClose: @escaping @MainActor () -> Void
        ) {
            self.panel = panel
            self.hostingView = hostingView
            self.anchorPanel = anchorPanel
            self.distance = distance
            self.eventMonitors = eventMonitors
            self.anchorPanelObserver = anchorPanelObserver
            self.screenObserver = screenObserver
            self.onClose = onClose
        }
    }

    var anchorFrameInSwiftUIGlobal: CGRect? {
        didSet {
            guard anchorFrameInSwiftUIGlobal != oldValue, let presentation else { return }
            if !presentation.hasShown {
                showIfAnchored()
            } else {
                scheduleFit()
            }
        }
    }

    private var presentation: Presentation?

    var isOpen: Bool { presentation != nil }

    func open(
        from anchorPanel: OverlayPanel,
        distance: CGFloat,
        onClose: @escaping @MainActor () -> Void,
        makeRootView: (OverlayPanel) -> Root
    ) {
        close(notify: false)
        let panel = PopupPanel(openedFrom: anchorPanel)
        let hostingView = PopupHostingView(rootView: makeRootView(panel))
        hostingView.sizingOptions = [.intrinsicContentSize]
        panel.contentView = hostingView
        hostingView.onContentSizeInvalidation = { [weak self] in
            // SwiftUI can invalidate the size while it is updating the view, so measure after the update.
            self?.scheduleFit()
        }

        presentation = Presentation(
            panel: panel,
            hostingView: hostingView,
            anchorPanel: anchorPanel,
            distance: distance,
            eventMonitors: monitorEventsThatClose(panel),
            anchorPanelObserver: NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification,
                object: anchorPanel,
                queue: nil
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            },
            screenObserver: NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: nil
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleFit() }
            },
            onClose: onClose
        )

        showIfAnchored()
    }

    func scheduleUpdate(
        distance: CGFloat,
        makeRootView: @escaping @MainActor (OverlayPanel) -> Root
    ) {
        guard let presentation else { return }
        if presentation.distance != distance {
            presentation.distance = distance
            scheduleFit()
        }
        let isUpdateScheduled = presentation.pendingRootViewUpdate != nil
        presentation.pendingRootViewUpdate = makeRootView
        guard !isUpdateScheduled else { return }
        DispatchQueue.main.async { [weak self] in
            guard let presentation = self?.presentation, let makeRootView = presentation.pendingRootViewUpdate else {
                return
            }
            presentation.pendingRootViewUpdate = nil
            presentation.hostingView.rootView = makeRootView(presentation.panel)
        }
    }

    func close() {
        close(notify: true)
    }

    private func close(notify: Bool) {
        guard let presentation else { return }
        self.presentation = nil
        let wasKey = presentation.panel.isKeyWindow
        let parent = presentation.panel.anchorPanel
        presentation.eventMonitors.forEach(NSEvent.removeMonitor)
        NotificationCenter.default.removeObserver(presentation.anchorPanelObserver)
        NotificationCenter.default.removeObserver(presentation.screenObserver)
        presentation.panel.contentView = nil
        presentation.panel.close()
        if wasKey, let parent, parent.canBecomeKey, parent.isVisible {
            parent.makeKey()
        }
        if notify {
            presentation.onClose()
        }
    }

    isolated deinit {
        close(notify: false)
    }

    // Waits until `anchorFrameInSwiftUIGlobal` arrives from `onGeometryChange` so a popup starting with
    // `isPresented == true` doesn't briefly appear at the screen origin before the anchor's position is known.
    private func showIfAnchored() {
        guard let presentation, !presentation.hasShown, anchorFrameInSwiftUIGlobal != nil else { return }
        fitPanelToContents()
        presentation.panel.show()
        presentation.hasShown = true
    }

    private func scheduleFit() {
        guard let presentation, presentation.hasShown, !presentation.isFitScheduled else { return }
        presentation.isFitScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self, let presentation = self.presentation else { return }
            presentation.isFitScheduled = false
            self.fitPanelToContents()
        }
    }

    private func fitPanelToContents() {
        guard
            let presentation,
            let anchorFrameInSwiftUIGlobal,
            let anchorPanel = presentation.anchorPanel
        else { return }
        let anchor = anchorPanel.screenRect(fromSwiftUIGlobal: anchorFrameInSwiftUIGlobal)
        let screenFrame = anchorPanel.screen?.frame ?? anchorPanel.frame
        let size = presentation.hostingView.fittingSize
        let frame = popupFrame(anchor: anchor, size: size, distance: presentation.distance, in: screenFrame)
        let aligned = presentation.panel.backingAlignedRect(frame, options: .alignAllEdgesNearest)
        guard presentation.panel.frame != aligned else { return }
        presentation.panel.setFrame(aligned, display: true)
    }

    private func closeIfNeeded(onMouseDown type: NSEvent.EventType, in window: NSWindow?) {
        guard let presentation else { return }
        let anchor =
            anchorFrameInSwiftUIGlobal.flatMap { presentation.anchorPanel?.screenRect(fromSwiftUIGlobal: $0) } ?? .zero
        if shouldClosePopup(
            presentation.panel,
            onMouseDown: type,
            in: window,
            at: NSEvent.mouseLocation,
            anchor: anchor,
            parentOf: { ($0 as? PopupPanel)?.anchorPanel }
        ) {
            close()
        }
    }

    private func monitorEventsThatClose(_ panel: PopupPanel) -> [Any] {
        let mouseDown: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let clickInOtherApp = NSEvent.addGlobalMonitorForEvents(matching: mouseDown) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        let clickInThisApp = NSEvent.addLocalMonitorForEvents(matching: mouseDown) { [weak self] event in
            self?.closeIfNeeded(onMouseDown: event.type, in: event.window)
            return event
        }
        let escapeKeyCode: UInt16 = 53
        let escapeKey = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == escapeKeyCode, event.window === panel else { return event }
            self?.close()
            return nil
        }
        return [clickInOtherApp, clickInThisApp, escapeKey].compactMap { $0 }
    }
}

extension NSWindow {
    fileprivate func screenRect(fromSwiftUIGlobal rect: CGRect) -> CGRect {
        guard let contentView else { return rect }
        return convertToScreen(contentView.convert(rect, to: nil))
    }
}
