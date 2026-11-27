import SwiftUI

/// Horizontal placement of content within a fixed width.
public nonisolated enum ContentAlignment: Equatable, Sendable {
    case left
    case center
    case right

    var swiftUI: Alignment {
        switch self {
        case .left: .leading
        case .center: .center
        case .right: .trailing
        }
    }
}

extension BarContent {
    /// Sets the font of text and symbols in this content.
    public func font(_ font: Font) -> some BarContent {
        ModifiedBarContent(base: self, modifier: FontModifier(font: font))
    }

    /// Sets the color or other style of text and symbols in this content.
    public func foregroundStyle<Style: ShapeStyle>(_ style: Style) -> some BarContent {
        ModifiedBarContent(base: self, modifier: ForegroundStyleModifier(style: style))
    }

    /// Adds `length` points of space on all four edges.
    ///
    /// Padding applied before a background expands the background; padding applied after adds space outside it. In a
    /// bar, where items fill the bar's height, vertical padding applied after a background makes the background shorter
    /// than the bar.
    public func padding(_ length: CGFloat) -> some BarContent {
        ModifiedBarContent(
            base: self,
            modifier: PaddingModifier(left: length, right: length, top: length, bottom: length)
        )
    }

    /// Adds `horizontal` points of space on both the left and the right.
    public func padding(horizontal: CGFloat) -> some BarContent {
        ModifiedBarContent(
            base: self,
            modifier: PaddingModifier(left: horizontal, right: horizontal, top: 0, bottom: 0)
        )
    }

    /// Adds `vertical` points of space on both the top and the bottom.
    public func padding(vertical: CGFloat) -> some BarContent {
        ModifiedBarContent(
            base: self,
            modifier: PaddingModifier(left: 0, right: 0, top: vertical, bottom: vertical)
        )
    }

    /// Adds horizontal and vertical space around this content.
    public func padding(horizontal: CGFloat, vertical: CGFloat) -> some BarContent {
        ModifiedBarContent(
            base: self,
            modifier: PaddingModifier(left: horizontal, right: horizontal, top: vertical, bottom: vertical)
        )
    }

    /// Adds space on the left and optionally on the right.
    public func padding(left: CGFloat, right: CGFloat = 0) -> some BarContent {
        ModifiedBarContent(base: self, modifier: PaddingModifier(left: left, right: right, top: 0, bottom: 0))
    }

    /// Adds space on the right.
    public func padding(right: CGFloat) -> some BarContent {
        ModifiedBarContent(base: self, modifier: PaddingModifier(left: 0, right: right, top: 0, bottom: 0))
    }

    /// Adds space on the top and optionally on the bottom.
    public func padding(top: CGFloat, bottom: CGFloat = 0) -> some BarContent {
        ModifiedBarContent(base: self, modifier: PaddingModifier(left: 0, right: 0, top: top, bottom: bottom))
    }

    /// Adds space on the bottom.
    public func padding(bottom: CGFloat) -> some BarContent {
        ModifiedBarContent(base: self, modifier: PaddingModifier(left: 0, right: 0, top: 0, bottom: bottom))
    }

    /// Adds space on all four edges individually.
    public func padding(left: CGFloat, right: CGFloat, top: CGFloat, bottom: CGFloat) -> some BarContent {
        ModifiedBarContent(base: self, modifier: PaddingModifier(left: left, right: right, top: top, bottom: bottom))
    }

    /// Fixes the width of this content, placing it inside by `alignment`.
    ///
    /// Fixing the width keeps neighboring items from shifting when text such as a clock changes.
    public func width(_ width: CGFloat, alignment: ContentAlignment = .center) -> some BarContent {
        ModifiedBarContent(base: self, modifier: WidthModifier(width: width, alignment: alignment))
    }

    /// Fixes the height of this content, centering it vertically in the space around it.
    ///
    /// In a bar, where items fill the bar's height, this makes a background or click area shorter than the bar.
    public func height(_ height: CGFloat) -> some BarContent {
        ModifiedBarContent(base: self, modifier: HeightModifier(height: height))
    }

    /// Fills the area behind the content with `style`, clipped to `shape`.
    ///
    /// A `Material` blurs what is behind the window.
    public func background<Style: ShapeStyle, S: Shape>(_ style: Style, in shape: S = Rectangle()) -> some BarContent {
        ModifiedBarContent(base: self, modifier: BackgroundModifier(style: style, shape: shape))
    }

    /// Draws the outline of `shape`, inset so that it stays within the content's bounds.
    public func border<Style: ShapeStyle, S: InsettableShape>(
        _ style: Style,
        width: CGFloat = 1,
        in shape: S = Rectangle()
    ) -> some BarContent {
        ModifiedBarContent(base: self, modifier: BorderModifier(style: style, width: width, shape: shape))
    }
}

extension PopupContent {
    /// Sets the font of text and symbols in this content.
    public func font(_ font: Font) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: FontModifier(font: font))
    }

    /// Sets the color or other style of text and symbols in this content.
    public func foregroundStyle<Style: ShapeStyle>(_ style: Style) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: ForegroundStyleModifier(style: style))
    }

    /// Adds `length` points of space on all four edges.
    ///
    /// Padding applied before a background expands the background; padding applied after adds space outside it.
    public func padding(_ length: CGFloat) -> some PopupContent {
        ModifiedPopupContent(
            base: self,
            modifier: PaddingModifier(left: length, right: length, top: length, bottom: length)
        )
    }

    /// Adds `horizontal` points of space on both the left and the right.
    public func padding(horizontal: CGFloat) -> some PopupContent {
        ModifiedPopupContent(
            base: self,
            modifier: PaddingModifier(left: horizontal, right: horizontal, top: 0, bottom: 0)
        )
    }

    /// Adds `vertical` points of space on both the top and the bottom.
    public func padding(vertical: CGFloat) -> some PopupContent {
        ModifiedPopupContent(
            base: self,
            modifier: PaddingModifier(left: 0, right: 0, top: vertical, bottom: vertical)
        )
    }

    /// Adds horizontal and vertical space around this content.
    public func padding(horizontal: CGFloat, vertical: CGFloat) -> some PopupContent {
        ModifiedPopupContent(
            base: self,
            modifier: PaddingModifier(left: horizontal, right: horizontal, top: vertical, bottom: vertical)
        )
    }

    /// Adds space on the left and optionally on the right.
    public func padding(left: CGFloat, right: CGFloat = 0) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: PaddingModifier(left: left, right: right, top: 0, bottom: 0))
    }

    /// Adds space on the right.
    public func padding(right: CGFloat) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: PaddingModifier(left: 0, right: right, top: 0, bottom: 0))
    }

    /// Adds space on the top and optionally on the bottom.
    public func padding(top: CGFloat, bottom: CGFloat = 0) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: PaddingModifier(left: 0, right: 0, top: top, bottom: bottom))
    }

    /// Adds space on the bottom.
    public func padding(bottom: CGFloat) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: PaddingModifier(left: 0, right: 0, top: 0, bottom: bottom))
    }

    /// Adds space on all four edges individually.
    public func padding(left: CGFloat, right: CGFloat, top: CGFloat, bottom: CGFloat) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: PaddingModifier(left: left, right: right, top: top, bottom: bottom))
    }

    /// Fixes the width of this content, placing it inside by `alignment`.
    public func width(_ width: CGFloat, alignment: ContentAlignment = .center) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: WidthModifier(width: width, alignment: alignment))
    }

    /// Fixes the height of this content, centering it vertically in the space around it.
    public func height(_ height: CGFloat) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: HeightModifier(height: height))
    }

    /// Fills the area behind the content with `style`, clipped to `shape`.
    ///
    /// A `Material` blurs what is behind the window.
    public func background<Style: ShapeStyle, S: Shape>(_ style: Style, in shape: S = Rectangle()) -> some PopupContent
    {
        ModifiedPopupContent(base: self, modifier: BackgroundModifier(style: style, shape: shape))
    }

    /// Draws the outline of `shape`, inset so that it stays within the content's bounds.
    public func border<Style: ShapeStyle, S: InsettableShape>(
        _ style: Style,
        width: CGFloat = 1,
        in shape: S = Rectangle()
    ) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: BorderModifier(style: style, width: width, shape: shape))
    }
}

extension BarLayout {
    /// Sets the font of text and symbols in this layout.
    public func font(_ font: Font) -> some BarLayout {
        ModifiedBarLayout(base: self, modifier: FontModifier(font: font))
    }

    /// Sets the color or other style of text and symbols in this layout.
    public func foregroundStyle<Style: ShapeStyle>(_ style: Style) -> some BarLayout {
        ModifiedBarLayout(base: self, modifier: ForegroundStyleModifier(style: style))
    }
}

extension BarScene {
    /// Sets the font of text and symbols in this bar.
    public func font(_ font: Font) -> some BarScene {
        ModifiedBarScene(base: self, modifier: FontModifier(font: font))
    }

    /// Sets the color or other style of text and symbols in this bar.
    public func foregroundStyle<Style: ShapeStyle>(_ style: Style) -> some BarScene {
        ModifiedBarScene(base: self, modifier: ForegroundStyleModifier(style: style))
    }

    /// Adds `length` points of space on all four edges.
    ///
    /// Padding applied before a background adds space inside the bar background; padding applied after adds space
    /// outside it. To inset the bar window itself from the screen edges, use ``BarScene/margin(_:)``.
    public func padding(_ length: CGFloat) -> some BarScene {
        ModifiedBarScene(
            base: self,
            modifier: PaddingModifier(left: length, right: length, top: length, bottom: length)
        )
    }

    /// Adds `horizontal` points of space on both the left and the right.
    public func padding(horizontal: CGFloat) -> some BarScene {
        ModifiedBarScene(
            base: self,
            modifier: PaddingModifier(left: horizontal, right: horizontal, top: 0, bottom: 0)
        )
    }

    /// Adds `vertical` points of space on both the top and the bottom.
    public func padding(vertical: CGFloat) -> some BarScene {
        ModifiedBarScene(
            base: self,
            modifier: PaddingModifier(left: 0, right: 0, top: vertical, bottom: vertical)
        )
    }

    /// Adds horizontal and vertical space.
    public func padding(horizontal: CGFloat, vertical: CGFloat) -> some BarScene {
        ModifiedBarScene(
            base: self,
            modifier: PaddingModifier(left: horizontal, right: horizontal, top: vertical, bottom: vertical)
        )
    }

    /// Adds space on the left and optionally on the right.
    public func padding(left: CGFloat, right: CGFloat = 0) -> some BarScene {
        ModifiedBarScene(base: self, modifier: PaddingModifier(left: left, right: right, top: 0, bottom: 0))
    }

    /// Adds space on the right.
    public func padding(right: CGFloat) -> some BarScene {
        ModifiedBarScene(base: self, modifier: PaddingModifier(left: 0, right: right, top: 0, bottom: 0))
    }

    /// Adds space on the top and optionally on the bottom.
    public func padding(top: CGFloat, bottom: CGFloat = 0) -> some BarScene {
        ModifiedBarScene(base: self, modifier: PaddingModifier(left: 0, right: 0, top: top, bottom: bottom))
    }

    /// Adds space on the bottom.
    public func padding(bottom: CGFloat) -> some BarScene {
        ModifiedBarScene(base: self, modifier: PaddingModifier(left: 0, right: 0, top: 0, bottom: bottom))
    }

    /// Adds space on all four edges individually.
    public func padding(left: CGFloat, right: CGFloat, top: CGFloat, bottom: CGFloat) -> some BarScene {
        ModifiedBarScene(base: self, modifier: PaddingModifier(left: left, right: right, top: top, bottom: bottom))
    }

    /// Fills the area behind the bar with `style`, clipped to `shape`.
    ///
    /// A `Material` blurs what is behind the bar.
    public func background<Style: ShapeStyle, S: Shape>(_ style: Style, in shape: S = Rectangle()) -> some BarScene {
        ModifiedBarScene(base: self, modifier: BackgroundModifier(style: style, shape: shape))
    }

    /// Draws the outline of `shape`, inset so that it stays within the bar's bounds.
    public func border<Style: ShapeStyle, S: InsettableShape>(
        _ style: Style,
        width: CGFloat = 1,
        in shape: S = Rectangle()
    ) -> some BarScene {
        ModifiedBarScene(base: self, modifier: BorderModifier(style: style, width: width, shape: shape))
    }
}
