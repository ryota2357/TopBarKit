import SwiftUI

/// A single line of text or an SF Symbol.
///
/// Text stays on one line: when it doesn't fit in the available width—such as with ``BarContent/width(_:alignment:)``
/// or ``PopupContent/width(_:alignment:)``—it is truncated with an ellipsis instead of wrapping.
///
/// Inside a ``Bar``, an item is as tall as the bar's inner height, with its content centered vertically, as if it were
/// framed with `frame(maxHeight: .infinity)` in SwiftUI. So a background, border, or click handler applied to it fills
/// the bar, and vertical padding applied after a background—or ``BarContent/height(_:)``—makes it shorter. Inside a
/// popup, an item is as tall as its content.
public struct Item: BarContent {
    fileprivate enum Content {
        case text(String)
        case symbol(String)
    }

    private let content: Content

    /// Creates an item that displays `text` verbatim.
    public init(_ text: String) {
        content = .text(text)
    }

    /// Creates an item that displays the named SF Symbol, sized by the current font.
    public init(symbol name: String) {
        content = .symbol(name)
    }

    @_documentation(visibility: internal)
    public var body: Never { fatalError() }

    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        ItemView(content: content)
    }
}

private struct ItemView: View {
    let content: Item.Content
    @Environment(\.fillsBarHeight) private var fillsBarHeight

    var body: some View {
        Group {
            switch content {
            case .text(let text): Text(verbatim: text).lineLimit(1)
            case .symbol(let name): Image(systemName: name)
            }
        }
        .frame(maxHeight: fillsBarHeight ? .infinity : nil)
    }
}
