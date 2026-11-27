import SwiftUI

/// Content repeated for each element of a collection.
///
/// Like a `for` loop, `ForEach` places its items inline with its neighbors where it is written, and takes no modifiers.
/// To apply a modifier such as a background or click handler to all of its items together, wrap it in an ``HBox`` or
/// ``VBox``:
///
/// ```swift
/// HBox {
///     ForEach(["1", "2", "3"], id: \.self) { name in
///         Item(name)
///     }
/// }
/// .background(.ultraThinMaterial, in: .capsule)
/// ```
///
/// Each element is identified by its `id`, so the state of the content made for an element follows that element when
/// the collection changes.
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: PopupContent> {
    let data: Data
    let id: KeyPath<Data.Element, ID>
    let content: @MainActor (Data.Element) -> Content

    /// Creates content for each element of `data`, identified by the value at `id`.
    public init(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @ContentBuilder content: @escaping @MainActor (Data.Element) -> Content
    ) {
        self.data = data
        self.id = id
        self.content = content
    }
}

extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID {
    /// Creates content for each element of `data`, identified by its `id`.
    public init(_ data: Data, @ContentBuilder content: @escaping @MainActor (Data.Element) -> Content) {
        self.init(data, id: \.id, content: content)
    }
}

extension ContentBuilder {
    // `ForEach` isn't content itself, so that the modifiers of content don't reach it; it becomes content only here.
    @_documentation(visibility: internal)
    public static func buildExpression<Data, ID, Content>(
        _ forEach: ForEach<Data, ID, Content>
    ) -> _ForEachNode<Data, ID, Content> {
        _ForEachNode(forEach: forEach)
    }
}

@_documentation(visibility: internal)
public struct _ForEachNode<Data: RandomAccessCollection, ID: Hashable, Content: PopupContent>: PopupContent {
    let forEach: ForEach<Data, ID, Content>

    public var body: Never { fatalError() }

    public func _makeView() -> some View {
        SwiftUI.ForEach(forEach.data, id: forEach.id) { forEach.content($0)._makeView() }
    }
}

extension _ForEachNode: BarContent where Content: BarContent {}
