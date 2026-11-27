import SwiftUI

/// Contents laid out side by side with no spacing as a single box.
///
/// Use `HBox` to apply a modifier to several items together, or to lay out a horizontal row inside a popup or ``VBox``.
/// Use ``Gap`` for spacing between items:
///
/// ```swift
/// HBox {
///     Item(date)
///     Gap(8)
///     Item(time)
/// }
/// .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
/// ```
public struct HBox<Content: PopupContent>: PopupContent {
    let content: Content

    /// Creates a horizontal box containing the given content.
    public init(@ContentBuilder _ content: () -> Content) {
        self.content = content()
    }

    @_documentation(visibility: internal)
    public var body: Never { fatalError() }

    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        HStack(spacing: 0) {
            content._makeView()
        }
        .environment(\.contentAxis, .horizontal)
    }
}

extension HBox: BarContent where Content: BarContent {}
