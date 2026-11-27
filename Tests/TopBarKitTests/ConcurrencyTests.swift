import Testing
import TopBarKit

@Suite struct ConcurrencyTests {
    @Test nonisolated func `public value types are usable off the main actor`() {
        let trigger = Trigger(name: "ping", values: ["k": "v"])
        #expect(trigger == Trigger(name: "ping", values: ["k": "v"]))
        #expect(trigger["k"] == "v")

        #expect(SystemMenuBarBehavior.hide != .stay)
        #expect(SystemMenuBarBehavior.hide(fadeOut: .zero, fadeIn: .zero) != .stay)

        let regions: Set<BarRegion> = [.left, .right]
        #expect(regions.count == 2)

        #expect(ContentAlignment.left != .right)

        let _: [any Sendable] = [trigger, SystemMenuBarBehavior.hide, BarRegion.left, ContentAlignment.left]
    }
}
