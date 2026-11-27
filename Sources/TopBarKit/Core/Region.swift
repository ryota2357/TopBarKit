import SwiftUI

/// The layout of regions inside a ``Bar``.
///
/// You don't conform to this protocol directly. Instead, compose ``Region`` values inside a ``Bar``.
public protocol BarLayout {
    @_documentation(visibility: internal)
    associatedtype _View: View

    @_documentation(visibility: internal)
    func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?)
    @_documentation(visibility: internal)
    func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> _View
}

/// A horizontal region of a ``Bar``. Contents in a region are laid out from left to right.
public nonisolated enum BarRegion: Hashable, Sendable {
    /// Aligned to the left edge of the bar.
    case left

    /// Aligned to the right edge of the bar.
    case right
}

/// Contents placed in a region of a ``Bar``.
///
/// Items are laid out from left to right with no spacing; use ``Gap`` for spacing. Multiple declarations of the same
/// region are concatenated in order:
///
/// ```swift
/// Bar {
///     Region(.left) { Item(symbol: "apple.logo") }
///     Region(.right) { Item("12:34") }
/// }
/// ```
public struct Region<Content: BarContent>: BarLayout {
    let region: BarRegion
    let content: Content

    /// Creates a region containing the given content.
    public init(_ region: BarRegion, @ContentBuilder _ content: () -> Content) {
        self.region = region
        self.content = content()
    }

    @_documentation(visibility: internal)
    public func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {
        if menuBarBehavior == .stay {
            metadata.hasStayingRegion = true
        }
    }

    @_documentation(visibility: internal)
    @ViewBuilder
    public func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> some View {
        if region == target {
            RegionView(menuBarBehavior: menuBarBehavior) {
                content._makeView()
            }
        }
    }
}

/// Builds a ``BarLayout`` from a list of regions, `if`/`else`, and `switch`.
@resultBuilder
public enum BarLayoutBuilder {
    @_documentation(visibility: internal)
    public static func buildBlock() -> _EmptyNode {
        _EmptyNode()
    }

    @_documentation(visibility: internal)
    public static func buildPartialBlock<Layout: BarLayout>(first: Layout) -> Layout {
        first
    }

    @_documentation(visibility: internal)
    public static func buildPartialBlock<Accumulated: BarLayout, Next: BarLayout>(
        accumulated: Accumulated,
        next: Next
    ) -> _PairNode<Accumulated, Next> {
        _PairNode(first: accumulated, second: next)
    }

    @_documentation(visibility: internal)
    public static func buildOptional<Layout: BarLayout>(
        _ layout: Layout?
    ) -> _ConditionalNode<Layout, _EmptyNode> {
        layout.map { .first($0) } ?? .second(_EmptyNode())
    }

    @_documentation(visibility: internal)
    public static func buildEither<TrueLayout: BarLayout, FalseLayout: BarLayout>(
        first: TrueLayout
    ) -> _ConditionalNode<TrueLayout, FalseLayout> {
        .first(first)
    }

    @_documentation(visibility: internal)
    public static func buildEither<TrueLayout: BarLayout, FalseLayout: BarLayout>(
        second: FalseLayout
    ) -> _ConditionalNode<TrueLayout, FalseLayout> {
        .second(second)
    }
}

@_documentation(visibility: internal)
public struct _LayoutMetadata {
    var hasStayingRegion = false
    var triggers: [TriggerBinding] = []
}

extension _EmptyNode: BarLayout {
    public func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {}

    public func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> EmptyView {
        EmptyView()
    }
}

extension _PairNode: BarLayout where First: BarLayout, Second: BarLayout {
    public func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {
        first._collectMetadata(into: &metadata, menuBarBehavior: menuBarBehavior)
        second._collectMetadata(into: &metadata, menuBarBehavior: menuBarBehavior)
    }

    @ViewBuilder
    public func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> some View {
        first._makeView(for: target, menuBarBehavior: menuBarBehavior)
        second._makeView(for: target, menuBarBehavior: menuBarBehavior)
    }
}

extension _ConditionalNode: BarLayout where TrueNode: BarLayout, FalseNode: BarLayout {
    public func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {
        switch storage {
        case .first(let child): child._collectMetadata(into: &metadata, menuBarBehavior: menuBarBehavior)
        case .second(let child): child._collectMetadata(into: &metadata, menuBarBehavior: menuBarBehavior)
        }
    }

    @ViewBuilder
    public func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> some View {
        switch storage {
        case .first(let child): child._makeView(for: target, menuBarBehavior: menuBarBehavior)
        case .second(let child): child._makeView(for: target, menuBarBehavior: menuBarBehavior)
        }
    }
}

struct ModifiedBarLayout<Base: BarLayout, Modifier: ViewModifier>: BarLayout {
    let base: Base
    let modifier: Modifier

    func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {
        base._collectMetadata(into: &metadata, menuBarBehavior: menuBarBehavior)
    }

    func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> some View {
        base._makeView(for: target, menuBarBehavior: menuBarBehavior).modifier(modifier)
    }
}

struct SystemMenuBarLayout<Base: BarLayout>: BarLayout {
    let base: Base
    let behavior: SystemMenuBarBehavior

    func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {
        base._collectMetadata(into: &metadata, menuBarBehavior: behavior)
    }

    func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> some View {
        base._makeView(for: target, menuBarBehavior: behavior)
    }
}

struct TriggerBarLayout<Base: BarLayout>: BarLayout {
    let base: Base
    let name: String
    let action: @MainActor (Trigger) -> Void

    func _collectMetadata(into metadata: inout _LayoutMetadata, menuBarBehavior: SystemMenuBarBehavior?) {
        base._collectMetadata(into: &metadata, menuBarBehavior: menuBarBehavior)
        metadata.triggers.append(TriggerBinding(name: name, action: action))
    }

    func _makeView(for target: BarRegion, menuBarBehavior: SystemMenuBarBehavior?) -> Base._View {
        base._makeView(for: target, menuBarBehavior: menuBarBehavior)
    }
}
