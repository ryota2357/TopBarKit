import SwiftUI

/// A draggable slider for selecting a value from a bounded linear range.
///
/// Inside a ``Bar``, the slider's hit area fills the bar's inner height with its track and knob centered vertically;
/// inside a popup, it sizes to fit the track and knob. By default, a slider is 100 points wide with a 6-point capsule
/// track (`.quaternary`), and draws both its filled track and 12-point circular knob in the current foreground style.
///
/// Use ``BarContent/width(_:alignment:)`` or ``PopupContent/width(_:alignment:)`` to change the width, and chain
/// styling modifiers directly on `Slider`:
///
/// ```swift
/// Slider(value: $volume.level)
///     .trackStyle(.white.opacity(0.25))
///     .fillStyle(.cyan)
///     .trackHeight(6)
///     .knob(diameter: 12)
///     .knobStyle(.white)
///     .width(150)
/// ```
///
/// An SF Symbol can also serve as the knob, sized by the current font:
///
/// ```swift
/// Slider(value: $brightness)
///     .knob(symbol: "sun.max.fill")
///     .font(.system(size: 12))
/// ```
///
/// Clicking anywhere on the slider moves the knob there, and dragging updates the value continuously.
public struct Slider<TrackStyle: ShapeStyle, FillStyle: ShapeStyle, KnobStyle: ShapeStyle>: BarContent {
    private var configuration: SliderConfiguration
    private let trackStyle: TrackStyle
    private let fillStyle: FillStyle
    private let knobStyle: KnobStyle

    private init(
        configuration: SliderConfiguration,
        trackStyle: TrackStyle,
        fillStyle: FillStyle,
        knobStyle: KnobStyle
    ) {
        self.configuration = configuration
        self.trackStyle = trackStyle
        self.fillStyle = fillStyle
        self.knobStyle = knobStyle
    }

    @_documentation(visibility: internal)
    public var body: Never { fatalError() }

    @_documentation(visibility: internal)
    public func _makeView() -> some View {
        SliderView(configuration: configuration, trackStyle: trackStyle, fillStyle: fillStyle, knobStyle: knobStyle)
    }
}

extension Slider
where TrackStyle == HierarchicalShapeStyle, FillStyle == ForegroundStyle, KnobStyle == ForegroundStyle {
    /// Creates a slider for selecting a value within `bounds`.
    ///
    /// Pass a positive finite `step` to snap values to discrete increments, or `nil` for continuous selection.
    /// `onEditingChanged` is called with `true` when dragging starts and with `false` when it ends or is cancelled.
    /// A slider with empty or non-finite bounds displays no progress and ignores input.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double? = nil,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(
            configuration: SliderConfiguration(
                value: value,
                scale: SliderScale(bounds: bounds, step: step),
                onEditingChanged: onEditingChanged
            ),
            trackStyle: .quaternary,
            fillStyle: .foreground,
            knobStyle: .foreground
        )
    }
}

extension Slider {
    /// Sets the style of the unfilled track (default `.quaternary`).
    public func trackStyle<Style: ShapeStyle>(_ style: Style) -> Slider<Style, FillStyle, KnobStyle> {
        Slider<Style, FillStyle, KnobStyle>(
            configuration: configuration,
            trackStyle: style,
            fillStyle: fillStyle,
            knobStyle: knobStyle
        )
    }

    /// Sets the style of the filled track (default `.foreground`).
    public func fillStyle<Style: ShapeStyle>(_ style: Style) -> Slider<TrackStyle, Style, KnobStyle> {
        Slider<TrackStyle, Style, KnobStyle>(
            configuration: configuration,
            trackStyle: trackStyle,
            fillStyle: style,
            knobStyle: knobStyle
        )
    }

    /// Sets the style of the knob (default `.foreground`).
    public func knobStyle<Style: ShapeStyle>(_ style: Style) -> Slider<TrackStyle, FillStyle, Style> {
        Slider<TrackStyle, FillStyle, Style>(
            configuration: configuration,
            trackStyle: trackStyle,
            fillStyle: fillStyle,
            knobStyle: style
        )
    }

    /// Sets the track height in points (default `6`, minimum `1`).
    public func trackHeight(_ height: CGFloat) -> Slider {
        var copy = self
        copy.configuration.trackHeight = max(1, height)
        return copy
    }

    /// Sets the corner radius of the track in points.
    ///
    /// By default, the track is a capsule (half the track height). Larger values are clamped to half the track height.
    public func trackCornerRadius(_ radius: CGFloat) -> Slider {
        var copy = self
        copy.configuration.trackCorners = .rounded(max(0, radius))
        return copy
    }

    /// Displays a circular knob of the given diameter in points (default `12`).
    public func knob(diameter: CGFloat) -> Slider {
        var copy = self
        copy.configuration.knob = .circle(diameter: max(0, diameter))
        return copy
    }

    /// Displays the named SF Symbol as the knob, sized by the current font.
    public func knob(symbol name: String) -> Slider {
        var copy = self
        copy.configuration.knob = .symbol(name)
        return copy
    }

    /// Hides the knob while keeping the slider draggable.
    public func knobHidden() -> Slider {
        var copy = self
        copy.configuration.knob = .hidden
        return copy
    }
}

private struct SliderConfiguration {
    nonisolated enum TrackCorners {
        case capsule
        case rounded(CGFloat)

        func radius(forHeight height: CGFloat) -> CGFloat {
            let maxRadius = height / 2
            switch self {
            case .capsule: return maxRadius
            case .rounded(let value): return min(value, maxRadius)
            }
        }
    }

    enum Knob {
        case circle(diameter: CGFloat)
        case symbol(String)
        case hidden
    }

    let value: Binding<Double>
    let scale: SliderScale?
    let onEditingChanged: @MainActor (Bool) -> Void
    var trackHeight: CGFloat = 6
    var trackCorners = TrackCorners.capsule
    var knob = Knob.circle(diameter: 12)
}

private struct SliderView<TrackStyle: ShapeStyle, FillStyle: ShapeStyle, KnobStyle: ShapeStyle>: View {
    let configuration: SliderConfiguration
    let trackStyle: TrackStyle
    let fillStyle: FillStyle
    let knobStyle: KnobStyle

    @Environment(\.fillsBarHeight) private var fillsBarHeight
    // Measured for drag hit-testing; `SliderLayout` computes the same geometry from its bounds.
    @State private var geometry = SliderGeometry()
    @State private var isEditing = false
    // Resets when a drag ends or is cancelled; `DragGesture.onEnded` is not called on cancellation.
    @GestureState private var isPressed = false

    var body: some View {
        SliderLayout(
            trackHeight: configuration.trackHeight,
            fraction: configuration.scale?.fraction(of: configuration.value.wrappedValue) ?? 0
        ) {
            TrackShape(corners: configuration.trackCorners).fill(trackStyle)
            TrackFillShape(corners: configuration.trackCorners).fill(fillStyle)
            knob
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    geometry.knobWidth = $0
                }
        }
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            geometry.width = $0
        }
        .frame(maxHeight: fillsBarHeight ? .infinity : nil)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($isPressed) { _, isPressed, _ in isPressed = true }
                .onChanged { gesture in
                    guard configuration.scale != nil else { return }
                    if !isEditing {
                        isEditing = true
                        configuration.onEditingChanged(true)
                    }
                    setValue(atX: gesture.location.x)
                }
                .onEnded { gesture in setValue(atX: gesture.location.x) }
        )
        .onChange(of: isPressed) { _, isPressed in
            if !isPressed, isEditing {
                isEditing = false
                configuration.onEditingChanged(false)
            }
        }
    }

    // Always returns one subview so `SliderLayout` can index track, fill, and knob positionally.
    @ViewBuilder
    private var knob: some View {
        switch configuration.knob {
        case .circle(let diameter):
            Circle()
                .fill(knobStyle)
                .frame(width: diameter, height: diameter)
        case .symbol(let name):
            Image(systemName: name)
                .foregroundStyle(knobStyle)
        case .hidden:
            Color.clear
                .frame(width: 0, height: 0)
        }
    }

    private func setValue(atX x: CGFloat) {
        guard let scale = configuration.scale, geometry.width > 0 else { return }
        let newValue = scale.value(at: geometry.fraction(atX: x))
        if configuration.value.wrappedValue != newValue {
            configuration.value.wrappedValue = newValue
        }
    }
}

private struct SliderLayout: Layout {
    private static let defaultWidth: CGFloat = 100
    private static let minimumHeight: CGFloat = 20

    let trackHeight: CGFloat
    let fraction: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width: CGFloat =
            if let proposed = proposal.width, proposed.isFinite {
                max(0, proposed)
            } else {
                Self.defaultWidth
            }
        let knob = subviews[2]
        let knobHeight = knob.sizeThatFits(.unspecified).height
        return CGSize(width: width, height: max(trackHeight, knobHeight, Self.minimumHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let track = subviews[0]
        let fill = subviews[1]
        let knob = subviews[2]
        let knobSize = knob.sizeThatFits(.unspecified)
        let geometry = SliderGeometry(width: bounds.width, knobWidth: knobSize.width)
        let trackOrigin = CGPoint(x: bounds.minX, y: bounds.midY)

        track.place(
            at: trackOrigin,
            anchor: .leading,
            proposal: ProposedViewSize(width: bounds.width, height: trackHeight)
        )
        fill.place(
            at: trackOrigin,
            anchor: .leading,
            proposal: ProposedViewSize(width: geometry.fillWidth(at: fraction), height: trackHeight)
        )
        knob.place(
            at: CGPoint(x: bounds.minX + geometry.knobCenter(at: fraction), y: bounds.midY),
            anchor: .center,
            proposal: ProposedViewSize(knobSize)
        )
    }
}

private nonisolated struct TrackShape: Shape {
    let corners: SliderConfiguration.TrackCorners

    func path(in rect: CGRect) -> Path {
        let radius = min(corners.radius(forHeight: rect.height), rect.width / 2)
        return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
    }
}

// Preserves the track's left corner radius when the fill is narrower than twice that radius so it never protrudes
// outside the track's rounded ends.
private nonisolated struct TrackFillShape: Shape {
    let corners: SliderConfiguration.TrackCorners

    func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let radius = corners.radius(forHeight: rect.height)
        if rect.width >= radius * 2 {
            return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        }
        let fullCornerRect = CGRect(x: rect.minX, y: rect.minY, width: radius * 2, height: rect.height)
        return Path(roundedRect: fullCornerRect, cornerRadius: radius, style: .continuous)
            .intersection(Path(rect))
    }
}

// Shared by `SliderLayout` and drag hit-testing so the knob tracks the pointer without overhanging either end.
private nonisolated struct SliderGeometry {
    var width: CGFloat = 0
    var knobWidth: CGFloat = 0

    private var inset: CGFloat { min(knobWidth, width) / 2 }
    private var travel: CGFloat { width - inset * 2 }

    func knobCenter(at fraction: Double) -> CGFloat {
        inset + CGFloat(fraction) * travel
    }

    // Covers the full track at the bounds so a circular, symbol, or translucent knob doesn't expose the wrong style
    // at the ends.
    func fillWidth(at fraction: Double) -> CGFloat {
        if fraction <= 0 {
            0
        } else if fraction >= 1 {
            width
        } else {
            knobCenter(at: fraction)
        }
    }

    func fraction(atX x: CGFloat) -> Double {
        if travel > 0 {
            min(1, max(0, Double((x - inset) / travel)))
        } else {
            x >= width / 2 ? 1 : 0
        }
    }
}

private struct SliderScale {
    private let lowerBound: Double
    private let upperBound: Double
    private let step: Double?

    init?(bounds: ClosedRange<Double>, step: Double?) {
        let span = bounds.upperBound - bounds.lowerBound
        guard bounds.lowerBound.isFinite, bounds.upperBound.isFinite, span.isFinite, span > 0 else {
            return nil
        }
        lowerBound = bounds.lowerBound
        upperBound = bounds.upperBound
        self.step = step.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }

    private var span: Double { upperBound - lowerBound }

    func fraction(of value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(1, max(0, (value - lowerBound) / span))
    }

    func value(at fraction: Double) -> Double {
        let offset = fraction * span
        let stepped = step.map { (offset / $0).rounded() * $0 } ?? offset
        return min(upperBound, max(lowerBound, lowerBound + stepped))
    }
}
