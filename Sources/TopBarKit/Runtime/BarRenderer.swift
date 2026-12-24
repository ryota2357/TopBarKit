import SwiftUI

enum ContentAxis {
    case horizontal
    case vertical
}

extension EnvironmentValues {
    // True inside a `Bar` and false inside a popup, so that an `Item` is as tall as the bar's inner height in a bar and
    // as tall as its text in a popup. Everything else lays out as in SwiftUI.
    @Entry var fillsBarHeight = false
    @Entry var contentAxis = ContentAxis.horizontal
    // Mirrors `.foregroundStyle(_:)` so popups can inherit it without snapshotting the entire SwiftUI `EnvironmentValues`.
    // OpenAppleMacros, which the Nix build uses, requires a default value even for optionals.
    @Entry var inheritedForegroundStyle: AnyShapeStyle? = nil
    @Entry var defaultRegionMenuBarBehavior = SystemMenuBarBehavior.stay
}

struct AxisStack<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.contentAxis) private var axis

    var body: some View {
        switch axis {
        case .horizontal:
            HStack(spacing: 0) { content }
        case .vertical:
            VStack(alignment: .leading, spacing: 0) { content }
        }
    }
}

struct BarLayoutView<Layout: BarLayout>: View {
    let layout: Layout

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                layout._makeView(for: .left, menuBarBehavior: nil)
            }
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                layout._makeView(for: .right, menuBarBehavior: nil)
            }
        }
    }
}

// Takes a pre-built `View` instead of a `BarContent` stored property so SwiftUI doesn't install components'
// `DynamicProperty` state a second time outside `ComponentView`.
struct RegionView<Content: View>: View {
    let menuBarBehavior: SystemMenuBarBehavior?
    @ViewBuilder let content: Content
    @Environment(\.defaultRegionMenuBarBehavior) private var defaultMenuBarBehavior

    var body: some View {
        HStack(spacing: 0) {
            content
        }
        .modifier(MenuBarFadeModifier(behavior: menuBarBehavior ?? defaultMenuBarBehavior))
    }
}

struct MenuBarFadeModifier: ViewModifier {
    let behavior: SystemMenuBarBehavior
    @Environment(\.isSystemMenuBarShown) private var isSystemMenuBarShown

    func body(content: Content) -> some View {
        let isHidden: Bool
        let animation: Animation?
        switch behavior.kind {
        case .stay:
            isHidden = false
            animation = nil
        case .hide(let fadeOut, let fadeIn):
            isHidden = isSystemMenuBarShown
            let fade = isSystemMenuBarShown ? fadeOut : fadeIn
            animation = fade == .zero ? nil : .linear(duration: fade / .seconds(1))
        }
        // Always return the same view structure for `.stay` and `.hide` so switching behaviors preserves view identity
        // (and with it `@State`, open popups, and trigger subscriptions).
        return
            content
            .animation(animation) { $0.opacity(isHidden ? 0 : 1) }
            .allowsHitTesting(!isHidden)
    }
}

struct FontModifier: ViewModifier {
    let font: Font

    func body(content: Content) -> some View {
        content.font(font)
    }
}

struct ForegroundStyleModifier<Style: ShapeStyle>: ViewModifier {
    let style: Style

    func body(content: Content) -> some View {
        content
            .foregroundStyle(style)
            .environment(\.inheritedForegroundStyle, AnyShapeStyle(style))
    }
}

struct PaddingModifier: ViewModifier {
    let left: CGFloat
    let right: CGFloat
    let top: CGFloat
    let bottom: CGFloat

    func body(content: Content) -> some View {
        content.padding(EdgeInsets(top: top, leading: left, bottom: bottom, trailing: right))
    }
}

struct WidthModifier: ViewModifier {
    let width: CGFloat
    let alignment: ContentAlignment

    func body(content: Content) -> some View {
        content.frame(width: max(0, width), alignment: alignment.swiftUI)
    }
}

struct HeightModifier: ViewModifier {
    let height: CGFloat

    func body(content: Content) -> some View {
        content.frame(height: max(0, height))
    }
}

struct BackgroundModifier<Style: ShapeStyle, S: Shape>: ViewModifier {
    let style: Style
    let shape: S

    func body(content: Content) -> some View {
        content.background(style, in: shape)
    }
}

struct BorderModifier<Style: ShapeStyle, S: InsettableShape>: ViewModifier {
    let style: Style
    let width: CGFloat
    let shape: S

    func body(content: Content) -> some View {
        content.overlay { shape.strokeBorder(style, lineWidth: width) }
    }
}

struct ClickModifier: ViewModifier {
    let action: @MainActor () -> Void

    func body(content: Content) -> some View {
        Button(action: action) {
            content.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
