import CoreGraphics
import Testing

@testable import TopBarKit

@Suite struct BarFrameTests {
    @Test func `positions bar at the top edge inside its margins`() {
        let settings = Bar {}.height(30).margin(left: 10, right: 20, top: 4)._makeBar().settings
        let frame = BarWindow.barFrame(on: CGRect(x: 100, y: 50, width: 1000, height: 800), for: settings)
        #expect(frame == CGRect(x: 110, y: 816, width: 970, height: 30))
    }

    @Test func `clamps width to zero when margins exceed screen width`() {
        let settings = Bar {}.margin(horizontal: 600)._makeBar().settings
        let frame = BarWindow.barFrame(on: CGRect(x: 0, y: 0, width: 1000, height: 800), for: settings)
        #expect(frame.width == 0)
    }
}

@Suite struct BarSettingsTests {
    @Test func `innermost margin wins for each edge`() {
        let settings = Bar {}.margin(left: 10).margin(horizontal: 20, top: 4)._makeBar().settings
        #expect(settings.margin == BarMargins(left: 10, right: 20, top: 4))
    }
}
