import SwiftUI

/// Closes the enclosing popup. Call it as a function: `dismissPopup()`.
///
/// Read this action from the environment inside a popup's content:
///
/// ```swift
/// struct SleepRow: BarContent {
///     @Environment(\.dismissPopup) private var dismissPopup
///
///     var body: some BarContent {
///         Item("Sleep").onClick {
///             sleep()
///             dismissPopup()
///         }
///     }
/// }
/// ```
public struct PopupDismissAction {
    let close: @MainActor () -> Void

    /// Closes the enclosing popup.
    public func callAsFunction() {
        close()
    }
}

extension EnvironmentValues {
    /// Closes the enclosing popup, or does nothing outside a popup.
    @Entry public var dismissPopup = PopupDismissAction(close: {})
}

extension BarContent {
    /// Shows `content` below this content, separated by `distance` points, while `isPresented` is `true`.
    ///
    /// The popup aligns to this content's left edge, stays within the screen, stacks `content` vertically with no
    /// spacing, and inherits this content's font and foreground style. Negative `distance` overlaps this content.
    /// Clicking outside, pressing Escape, calling ``EnvironmentValues/dismissPopup``, or closing an enclosing popup
    /// dismisses it and sets `isPresented` to `false`. Popups can be nested.
    ///
    /// ```swift
    /// struct CalendarItem: BarContent {
    ///     @State private var isOpen = false
    ///
    ///     var body: some BarContent {
    ///         Item(date)
    ///             .onClick { isOpen.toggle() }
    ///             .onTrigger("toggle-calendar") { _ in isOpen.toggle() }
    ///             .popup(isPresented: $isOpen) {
    ///                 CalendarMenu()
    ///                     .padding(8)
    ///                     .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
    ///             }
    ///     }
    /// }
    /// ```
    public func popup<Content: PopupContent>(
        isPresented: Binding<Bool>,
        distance: CGFloat = 4,
        @ContentBuilder _ content: @escaping @MainActor () -> Content
    ) -> some BarContent {
        ModifiedBarContent(
            base: self,
            modifier: PresentedPopupModifier(
                isPresented: isPresented,
                distance: distance,
                makeContent: content
            )
        )
    }

    /// Shows `content` below this content, separated by `distance` points, toggling it on click.
    ///
    /// See ``BarContent/popup(isPresented:distance:_:)`` for positioning, inheritance, and dismissal behavior.
    ///
    /// ```swift
    /// Item(symbol: "apple.logo")
    ///     .popup {
    ///         AppleMenu()
    ///             .padding(8)
    ///             .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
    ///     }
    /// ```
    public func popup<Content: PopupContent>(
        distance: CGFloat = 4,
        @ContentBuilder _ content: @escaping @MainActor () -> Content
    ) -> some BarContent {
        ModifiedBarContent(
            base: self,
            modifier: TogglePopupModifier(distance: distance, makeContent: content)
        )
    }
}

extension PopupContent {
    /// Shows `content` below this content, separated by `distance` points, while `isPresented` is `true`.
    ///
    /// See ``BarContent/popup(isPresented:distance:_:)`` for positioning, inheritance, and dismissal behavior.
    public func popup<Content: PopupContent>(
        isPresented: Binding<Bool>,
        distance: CGFloat = 4,
        @ContentBuilder _ content: @escaping @MainActor () -> Content
    ) -> some PopupContent {
        ModifiedPopupContent(
            base: self,
            modifier: PresentedPopupModifier(
                isPresented: isPresented,
                distance: distance,
                makeContent: content
            )
        )
    }

    /// Shows `content` below this content, separated by `distance` points, toggling it on click.
    ///
    /// See ``BarContent/popup(isPresented:distance:_:)`` for positioning, inheritance, and dismissal behavior.
    public func popup<Content: PopupContent>(
        distance: CGFloat = 4,
        @ContentBuilder _ content: @escaping @MainActor () -> Content
    ) -> some PopupContent {
        ModifiedPopupContent(
            base: self,
            modifier: TogglePopupModifier(distance: distance, makeContent: content)
        )
    }
}
