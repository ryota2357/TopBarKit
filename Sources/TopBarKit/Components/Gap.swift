import SwiftUI

/// Empty space of a fixed length along the current layout axis.
///
/// Inside a ``Bar`` or ``HBox``, adds horizontal space. Inside a popup or ``VBox``, adds vertical space between rows.
public struct Gap: BarContent {
    let length: CGFloat

    /// Creates empty space of `length` points along the current layout axis.
    public init(_ length: CGFloat) {
        self.length = length
    }

    @_documentation(visibility: internal)
    public var body: Never { fatalError() }

    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        GapView(length: length)
    }
}

private struct GapView: View {
    let length: CGFloat
    @Environment(\.contentAxis) private var axis

    var body: some View {
        let clamped = max(0, length)
        switch axis {
        case .horizontal:
            Color.clear.frame(width: clamped, height: 0)
        case .vertical:
            Color.clear.frame(width: 0, height: clamped)
        }
    }
}
