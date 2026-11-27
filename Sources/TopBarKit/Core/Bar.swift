import SwiftUI

/// A bar and its configuration.
///
/// You don't conform to this protocol directly. Instead, return a ``Bar`` and its modifiers from ``TopBar/body``.
public protocol BarScene {
    @_documentation(visibility: internal)
    associatedtype _Content: View

    @_documentation(visibility: internal)
    func _makeBar() -> _ResolvedBar<_Content>
}

/// A status bar displayed at the top of the screen.
///
/// Place content in the left and right regions using ``Region``. By default, the bar is 32 points tall with no screen
/// margin, and sits below other apps' windows and the system menu bar.
public struct Bar<Layout: BarLayout>: BarScene {
    let layout: Layout

    /// Creates a bar with the given region layout.
    public init(@BarLayoutBuilder _ layout: () -> Layout) {
        self.layout = layout()
    }

    @_documentation(visibility: internal)
    public func _makeBar() -> _ResolvedBar<some View> {
        var metadata = _LayoutMetadata()
        layout._collectMetadata(into: &metadata, menuBarBehavior: nil)
        let content = BarLayoutView(layout: layout)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.fillsBarHeight, true)
            .environment(\.contentAxis, .horizontal)
        return _ResolvedBar(
            content: content,
            settings: BarSettings(),
            hasStayingRegion: metadata.hasStayingRegion,
            layoutTriggers: metadata.triggers
        )
    }
}

extension BarScene {
    /// Sets the height of the bar in points (default `32`). If set more than once, the innermost one takes effect.
    public func height(_ height: CGFloat) -> some BarScene {
        HeightBarScene(base: self, height: height)
    }

    /// Insets the bar from the left, right, and top edges of the screen.
    ///
    /// If an edge is set by multiple `margin` modifiers, the innermost one takes effect.
    public func margin(_ length: CGFloat) -> some BarScene {
        MarginBarScene(base: self, left: length, right: length, top: length)
    }

    /// Insets the bar from the left and right edges of the screen.
    public func margin(horizontal: CGFloat) -> some BarScene {
        MarginBarScene(base: self, left: horizontal, right: horizontal, top: nil)
    }

    /// Insets the bar from the left, right, and top edges of the screen.
    public func margin(horizontal: CGFloat, top: CGFloat) -> some BarScene {
        MarginBarScene(base: self, left: horizontal, right: horizontal, top: top)
    }

    /// Insets the bar from the top edge of the screen.
    public func margin(top: CGFloat) -> some BarScene {
        MarginBarScene(base: self, left: nil, right: nil, top: top)
    }

    /// Insets the bar from the specified screen edges.
    ///
    /// Edges passed as `nil` remain unset so an outer `margin` modifier can still set them.
    public func margin(left: CGFloat, right: CGFloat? = nil, top: CGFloat? = nil) -> some BarScene {
        MarginBarScene(base: self, left: left, right: right, top: top)
    }

    /// Insets the bar from the specified screen edges.
    ///
    /// If `top` is `nil`, an outer `margin` modifier can still set it.
    public func margin(right: CGFloat, top: CGFloat? = nil) -> some BarScene {
        MarginBarScene(base: self, left: nil, right: right, top: top)
    }
}

@_documentation(visibility: internal)
public struct _ResolvedBar<Content: View> {
    let content: Content
    var settings: BarSettings
    let hasStayingRegion: Bool
    let layoutTriggers: [TriggerBinding]

    func mapContent<NewContent: View>(_ transform: (Content) -> NewContent) -> _ResolvedBar<NewContent> {
        _ResolvedBar<NewContent>(
            content: transform(content),
            settings: settings,
            hasStayingRegion: hasStayingRegion,
            layoutTriggers: layoutTriggers
        )
    }
}

struct BarMargins: Equatable {
    var left: CGFloat = 0
    var right: CGFloat = 0
    var top: CGFloat = 0
}

struct BarSettings: Equatable {
    static let defaultHeight: CGFloat = 32

    var explicitHeight: CGFloat?
    var explicitLeftMargin: CGFloat?
    var explicitRightMargin: CGFloat?
    var explicitTopMargin: CGFloat?
    var explicitMenuBarBehavior: SystemMenuBarBehavior?

    var height: CGFloat {
        explicitHeight ?? Self.defaultHeight
    }

    var margin: BarMargins {
        BarMargins(
            left: explicitLeftMargin ?? 0,
            right: explicitRightMargin ?? 0,
            top: explicitTopMargin ?? 0
        )
    }

    var menuBarBehavior: SystemMenuBarBehavior {
        explicitMenuBarBehavior ?? .hide
    }
}

private struct HeightBarScene<Base: BarScene>: BarScene {
    let base: Base
    let height: CGFloat

    func _makeBar() -> _ResolvedBar<Base._Content> {
        var bar = base._makeBar()
        if bar.settings.explicitHeight == nil {
            bar.settings.explicitHeight = height
        }
        return bar
    }
}

private struct MarginBarScene<Base: BarScene>: BarScene {
    let base: Base
    let left: CGFloat?
    let right: CGFloat?
    let top: CGFloat?

    func _makeBar() -> _ResolvedBar<Base._Content> {
        var bar = base._makeBar()
        if bar.settings.explicitLeftMargin == nil {
            bar.settings.explicitLeftMargin = left
        }
        if bar.settings.explicitRightMargin == nil {
            bar.settings.explicitRightMargin = right
        }
        if bar.settings.explicitTopMargin == nil {
            bar.settings.explicitTopMargin = top
        }
        return bar
    }
}

struct SystemMenuBarScene<Base: BarScene>: BarScene {
    let base: Base
    let behavior: SystemMenuBarBehavior

    func _makeBar() -> _ResolvedBar<Base._Content> {
        var bar = base._makeBar()
        if bar.settings.explicitMenuBarBehavior == nil {
            bar.settings.explicitMenuBarBehavior = behavior
        }
        return bar
    }
}

struct ModifiedBarScene<Base: BarScene, Modifier: ViewModifier>: BarScene {
    let base: Base
    let modifier: Modifier

    func _makeBar() -> _ResolvedBar<some View> {
        base._makeBar().mapContent { $0.modifier(modifier) }
    }
}
