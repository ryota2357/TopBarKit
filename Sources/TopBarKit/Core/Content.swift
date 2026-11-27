import SwiftUI

/// Content shown inside a popup.
///
/// Combine primitives such as ``Item``, ``HBox``, ``VBox``, ``Gap``, and ``Divider`` in ``body`` to build reusable
/// popup sections or rows. Multiple items in ``body`` stack vertically, left-aligned with no spacing, as a single box.
///
/// Each conforming type is a unit of redrawing and owns its `@State` while mounted:
///
/// ```swift
/// struct VolumeSection: PopupContent {
///     @State private var volume = "50%"
///
///     var body: some PopupContent {
///         Item("Volume").font(.headline)
///         Gap(4)
///         Item(volume)
///             .onTrigger("volume-change") { trigger in volume = trigger["level"] ?? volume }
///     }
/// }
/// ```
public protocol PopupContent: DynamicProperty {
    associatedtype Body: PopupContent

    @_documentation(visibility: internal)
    associatedtype _View: View

    /// The content of this component.
    @ContentBuilder var body: Body { get }

    @_documentation(visibility: internal)
    func _makeView() -> _View
}

/// Content shown inside a ``Region`` of a ``Bar``, or inside a popup.
///
/// Every ``BarContent`` is also a ``PopupContent``, sharing its redrawing and `@State` scoping. Multiple items in
/// ``PopupContent/body`` lay out horizontally from left to right with no spacing as a single box, so modifiers apply
/// to the whole component:
///
/// ```swift
/// struct TimeItem: BarContent {
///     var body: some BarContent {
///         Item(symbol: "clock")
///         Gap(6)
///         Item("12:34")
///     }
/// }
/// ```
public protocol BarContent: PopupContent where Body: BarContent {}

/// Builds ``BarContent`` or ``PopupContent`` from a list of items, `if`/`else`, and `switch`.
///
/// To repeat content for each element of a collection, use ``ForEach``.
@resultBuilder
public enum ContentBuilder {
    @_documentation(visibility: internal)
    public static func buildBlock() -> _EmptyNode {
        _EmptyNode()
    }

    @_documentation(visibility: internal)
    public static func buildExpression<Content: PopupContent>(_ content: Content) -> Content {
        content
    }

    // Chosen only when no other `buildExpression` accepts the value, so that the error names what is expected instead
    // of the closest other overload, such as the one for `ForEach`.
    @_documentation(visibility: internal)
    @available(
        *,
        unavailable,
        message: "only BarContent or PopupContent, such as Item, HBox, or ForEach, can be placed here"
    )
    public static func buildExpression<Value>(_ value: Value) -> _EmptyNode {
        fatalError()
    }

    @_documentation(visibility: internal)
    public static func buildPartialBlock<Content: PopupContent>(first: Content) -> Content {
        first
    }

    @_documentation(visibility: internal)
    public static func buildPartialBlock<Accumulated: PopupContent, Next: PopupContent>(
        accumulated: Accumulated,
        next: Next
    ) -> _PairNode<Accumulated, Next> {
        _PairNode(first: accumulated, second: next)
    }

    @_documentation(visibility: internal)
    public static func buildOptional<Content: PopupContent>(
        _ content: Content?
    ) -> _ConditionalNode<Content, _EmptyNode> {
        content.map { .first($0) } ?? .second(_EmptyNode())
    }

    @_documentation(visibility: internal)
    public static func buildEither<TrueContent: PopupContent, FalseContent: PopupContent>(
        first: TrueContent
    ) -> _ConditionalNode<TrueContent, FalseContent> {
        .first(first)
    }

    @_documentation(visibility: internal)
    public static func buildEither<TrueContent: PopupContent, FalseContent: PopupContent>(
        second: FalseContent
    ) -> _ConditionalNode<TrueContent, FalseContent> {
        .second(second)
    }
}

extension PopupContent {
    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        ComponentView(content: self)
    }
}

// Evaluates `content.body` inside its own SwiftUI `body` so observation tracking and `@State` are scoped to the
// component, and wraps its contents in a single stack matching its axis so modifiers apply to the component as one box.
private struct ComponentView<Content: PopupContent>: View {
    let content: Content

    var body: some View {
        AxisStack {
            content.body._makeView()
        }
        .environment(\.contentAxis, axis)
    }

    // Looked up at run time because a generic component can conform to `BarContent` only conditionally, which a
    // protocol requirement witnessed by its `PopupContent` conformance can't reflect.
    private var axis: ContentAxis {
        Content.self is any BarContent.Type ? .horizontal : .vertical
    }
}

// Safe even if SwiftUI adds this conformance itself, because there is no value of `Never` to call it on.
// swift-format-ignore: AvoidRetroactiveConformances
extension Never: @retroactive DynamicProperty {}

extension Never: BarContent {
    @_documentation(visibility: internal)
    public func _makeView() -> Never {
        fatalError()
    }
}

@_documentation(visibility: internal)
public struct _EmptyNode {}

extension _EmptyNode: BarContent {
    public var body: Never { fatalError() }

    public func _makeView() -> EmptyView {
        EmptyView()
    }
}

@_documentation(visibility: internal)
public struct _PairNode<First, Second> {
    let first: First
    let second: Second
}

extension _PairNode: DynamicProperty where First: PopupContent, Second: PopupContent {}

extension _PairNode: PopupContent where First: PopupContent, Second: PopupContent {
    public var body: Never { fatalError() }

    @ViewBuilder
    public func _makeView() -> some View {
        first._makeView()
        second._makeView()
    }
}

extension _PairNode: BarContent where First: BarContent, Second: BarContent {}

@_documentation(visibility: internal)
public struct _ConditionalNode<TrueNode, FalseNode> {
    enum Storage {
        case first(TrueNode)
        case second(FalseNode)
    }

    let storage: Storage

    static func first(_ node: TrueNode) -> Self {
        Self(storage: .first(node))
    }

    static func second(_ node: FalseNode) -> Self {
        Self(storage: .second(node))
    }
}

extension _ConditionalNode: DynamicProperty where TrueNode: PopupContent, FalseNode: PopupContent {}

extension _ConditionalNode: PopupContent where TrueNode: PopupContent, FalseNode: PopupContent {
    public var body: Never { fatalError() }

    @ViewBuilder
    public func _makeView() -> some View {
        switch storage {
        case .first(let content): content._makeView()
        case .second(let content): content._makeView()
        }
    }
}

extension _ConditionalNode: BarContent where TrueNode: BarContent, FalseNode: BarContent {}

// Modifiers apply to `base` as one box, even when it consists of several views, such as the result of a function marked
// with `@ContentBuilder`.
struct ModifiedBarContent<Base: BarContent, Modifier: ViewModifier>: BarContent {
    let base: Base
    let modifier: Modifier

    var body: Never { fatalError() }

    func _makeView() -> some View {
        AxisStack { base._makeView() }.modifier(modifier)
    }
}

struct ModifiedPopupContent<Base: PopupContent, Modifier: ViewModifier>: PopupContent {
    let base: Base
    let modifier: Modifier

    var body: Never { fatalError() }

    func _makeView() -> some View {
        AxisStack { base._makeView() }.modifier(modifier)
    }
}
