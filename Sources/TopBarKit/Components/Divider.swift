import SwiftUI

/// A dividing line perpendicular to the current layout axis.
///
/// Inside a ``Bar`` or ``HBox``, draws a vertical line. Inside a popup or ``VBox``, draws a horizontal line.
public struct Divider: BarContent {
    /// Creates a divider.
    public init() {}

    @_documentation(visibility: internal)
    public var body: Never { fatalError() }

    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        SwiftUI.Divider()
    }
}
