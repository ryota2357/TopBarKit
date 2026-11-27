/// How a bar or region behaves while the system menu bar is shown.
public nonisolated struct SystemMenuBarBehavior: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case hide(fadeOut: Duration, fadeIn: Duration)
        case stay
    }

    let kind: Kind

    /// Fades out over 150 milliseconds when the system menu bar appears, and back in over 100 milliseconds when it
    /// hides.
    public static let hide = hide(fadeOut: .milliseconds(150), fadeIn: .milliseconds(100))

    /// Stays shown under the system menu bar.
    public static let stay = SystemMenuBarBehavior(kind: .stay)

    /// Fades out over `fadeOut` when the system menu bar appears, and back in over `fadeIn` when it hides.
    ///
    /// Zero or negative durations switch without animation.
    public static func hide(fadeOut: Duration, fadeIn: Duration) -> SystemMenuBarBehavior {
        SystemMenuBarBehavior(kind: .hide(fadeOut: max(.zero, fadeOut), fadeIn: max(.zero, fadeIn)))
    }
}

extension BarScene {
    /// Sets how this bar behaves while the system menu bar is shown. If set more than once, the innermost one takes
    /// effect.
    ///
    /// The default is ``SystemMenuBarBehavior/hide``, which fades the whole bar including its background and border. If
    /// a ``Region`` is set to ``SystemMenuBarBehavior/stay``, the background and border stay too, and only the other
    /// regions fade.
    public func whileSystemMenuBarShown(_ behavior: SystemMenuBarBehavior) -> some BarScene {
        SystemMenuBarScene(base: self, behavior: behavior)
    }
}

extension BarLayout {
    /// Sets how regions in this layout behave while the system menu bar is shown. If set more than once, the innermost
    /// one takes effect.
    ///
    /// Regions that don't set it follow the bar. When the bar fades as a whole, a region's own fade runs on top of the
    /// bar's, so the region can disappear earlier or come back later than the bar, but not the other way around.
    ///
    /// ```swift
    /// Bar {
    ///     Region(.left) { Item(symbol: "apple.logo") }
    ///         .whileSystemMenuBarShown(.hide(fadeOut: .zero, fadeIn: .milliseconds(200)))
    ///     Region(.right) { Item("12:34") }
    ///         .whileSystemMenuBarShown(.stay)
    /// }
    /// ```
    public func whileSystemMenuBarShown(_ behavior: SystemMenuBarBehavior) -> some BarLayout {
        SystemMenuBarLayout(base: self, behavior: behavior)
    }
}
