import SwiftUI

/// Contents stacked from top to bottom, left-aligned with no spacing, as a single box.
///
/// Available only inside popups (including inside an ``HBox`` within a popup). Use ``Gap`` for spacing between rows:
///
/// ```swift
/// VBox {
///     Item("Wi-Fi").font(.headline)
///     Gap(6)
///     Divider()
/// }
/// .padding(8)
/// .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
/// ```
public struct VBox<Content: PopupContent>: PopupContent {
    let content: Content

    /// Creates a vertical box containing the given content.
    public init(@ContentBuilder _ content: () -> Content) {
        self.content = content()
    }

    @_documentation(visibility: internal)
    public var body: Never { fatalError() }

    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content._makeView()
        }
        .environment(\.contentAxis, .vertical)
    }
}
