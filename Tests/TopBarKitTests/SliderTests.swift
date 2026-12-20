import Testing

@testable import TopBarKit

@Suite struct SliderTests {
    @Test func `fill covers the track up to the value`() throws {
        let image = try renderPopup(
            Slider(value: .constant(0.25))
                .trackStyle(Marker.blue.color)
                .fillStyle(Marker.red.color)
                .trackCornerRadius(0)
                .knobHidden()
                .width(100)
        )
        #expect(image.columns(of: .red) == 0...24)
        #expect(image.columns(of: .blue) == 25...99)
    }

    @Test(arguments: [(-5.0, nil as ClosedRange<Int>?, 0...99 as ClosedRange<Int>?), (15.0, 0...99, nil)])
    func `value outside the bounds is drawn clamped`(
        value: Double,
        fillColumns: ClosedRange<Int>?,
        trackColumns: ClosedRange<Int>?
    ) throws {
        let image = try renderPopup(
            Slider(value: .constant(value), in: 0...10)
                .trackStyle(Marker.blue.color)
                .fillStyle(Marker.red.color)
                .trackCornerRadius(0)
                .knobHidden()
                .width(100)
        )
        #expect(image.columns(of: .red) == fillColumns)
        #expect(image.columns(of: .blue) == trackColumns)
    }

    @Test(arguments: [5.0...5.0, 0.0...Double.infinity])
    func `empty or non-finite bounds show no fill`(bounds: ClosedRange<Double>) throws {
        let image = try renderPopup(
            Slider(value: .constant(5), in: bounds)
                .trackStyle(Marker.blue.color)
                .fillStyle(Marker.red.color)
                .trackCornerRadius(0)
                .knobHidden()
                .width(100)
        )
        #expect(image.columns(of: .red) == nil)
        #expect(image.columns(of: .blue) == 0...99)
    }

    @Test func `narrow fill stays within the rounded left end of the track`() throws {
        let image = try renderPopup(
            Slider(value: .constant(0.02))
                .trackStyle(Marker.blue.color)
                .fillStyle(Marker.red.color)
                .trackHeight(10)
                .knobHidden()
                .width(100)
        )
        let fillRows = try #require(image.rows(of: .red))
        let trackRows = try #require(image.rows(of: .blue))
        #expect(fillRows.lowerBound > trackRows.lowerBound)
        #expect(fillRows.upperBound < trackRows.upperBound)
    }

    @Test(arguments: [(0.0, 0...9), (0.5, 45...54), (1.0, 90...99)])
    func `knob stays within the slider while centered at the value`(value: Double, columns: ClosedRange<Int>) throws {
        let image = try renderPopup(
            Slider(value: .constant(value))
                .trackStyle(Marker.blue.color)
                .fillStyle(Marker.blue.color)
                .knob(diameter: 10)
                .knobStyle(Marker.red.color)
                .width(100)
        )
        #expect(image.columns(of: .red) == columns)
    }

    @Test(arguments: [(0.0, nil as ClosedRange<Int>?, 0...99 as ClosedRange<Int>?), (1.0, 0...99, nil)])
    func `fill spans the full track at the bounds even with a knob`(
        value: Double,
        fillColumns: ClosedRange<Int>?,
        trackColumns: ClosedRange<Int>?
    ) throws {
        let image = try renderPopup(
            Slider(value: .constant(value))
                .trackStyle(Marker.blue.color)
                .fillStyle(Marker.red.color)
                .trackCornerRadius(0)
                .knob(diameter: 10)
                .knobStyle(.clear)
                .width(100)
        )
        #expect(image.columns(of: .red) == fillColumns)
        #expect(image.columns(of: .blue) == trackColumns)
    }

    @Test func `track is centered vertically in the bar`() throws {
        let image = try render(
            Bar {
                Region(.left) {
                    Slider(value: .constant(0.5))
                        .trackStyle(Marker.blue.color)
                        .fillStyle(Marker.blue.color)
                        .trackHeight(6)
                        .knobHidden()
                }
            }
        )
        #expect(image.rows(of: .blue) == 13...18)
    }

    @Test func `symbol knob is centered vertically without filling the bar height`() throws {
        let image = try render(
            Bar {
                Region(.left) {
                    Slider(value: .constant(0.5))
                        .trackStyle(.clear)
                        .fillStyle(.clear)
                        .knob(symbol: "square.fill")
                        .knobStyle(Marker.red.color)
                }
            }
        )
        let rows = try #require(image.rows(of: .red))
        #expect(rows != 0...31)
        #expect(abs(rows.lowerBound + rows.upperBound - 31) <= 1)
    }
}
