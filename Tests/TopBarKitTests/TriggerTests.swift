import SwiftUI
import Testing

@testable import TopBarKit

@Suite struct TriggerCenterTests {
    @Test func `handler canceled by an earlier handler is skipped in the same dispatch`() {
        let center = TriggerCenter()
        var calls: [String] = []
        var second: TriggerSubscription?
        let first = center.subscribe(to: "foo") { _ in
            calls.append("first")
            second?.cancel()
        }
        second = center.subscribe(to: "foo") { _ in calls.append("second") }

        withExtendedLifetime((first, second)) {
            center.dispatch(Trigger(name: "foo"))
        }

        #expect(calls == ["first"])
    }
}

@Suite struct BarLayoutTriggerTests {
    @Test func `layout trigger is collected once and skipped in inactive branches`() {
        let includeInactive = false
        let bar = Bar {
            Region(.left) {}
                .onTrigger("active") { _ in }
            if includeInactive {
                Region(.right) {}
                    .onTrigger("inactive") { _ in }
            }
            Region(.right) {}
        }

        #expect(bar._makeBar().layoutTriggers.map(\.name) == ["active"])
    }
}

extension GUITests {
    @Suite struct TriggerLifecycleTests {
        @Test func `trigger on empty container sees latest state while mounted and stops after unmount`() {
            let triggerCenter = TriggerCenter()
            var received: [String] = []
            let bar = Bar {
                Region(.left) {
                    EmptyContainerTriggerHost { received.append($0) }
                }
            }._makeBar()
            withPanel(
                bar.content.environment(\.triggerCenter, triggerCenter),
                size: CGSize(width: 200, height: bar.settings.height)
            ) { _ in
                triggerCenter.dispatch(Trigger(name: "ping"))
                #expect(received == ["a"])

                triggerCenter.dispatch(Trigger(name: "set-prefix", values: ["value": "b"]))
                spinMainRunLoop()
                triggerCenter.dispatch(Trigger(name: "ping"))
                #expect(received == ["a", "b"])

                triggerCenter.dispatch(Trigger(name: "unmount"))
                spinMainRunLoop()
                triggerCenter.dispatch(Trigger(name: "ping"))
                #expect(received == ["a", "b"])
            }
        }
    }
}

private struct EmptyContainerTriggerHost: BarContent {
    let onPing: (String) -> Void
    @State private var isMounted = true
    @State private var prefix = "a"

    var body: some BarContent {
        // Capture by value so this test fails if the trigger subscription keeps a stale closure.
        let currentPrefix = prefix
        HBox {
            Item("host")
            if isMounted {
                HBox {
                    ForEach([] as [Int], id: \.self) { Item("\($0)") }
                }
                .onTrigger("ping") { _ in onPing(currentPrefix) }
            }
        }
        .onTrigger("set-prefix") { trigger in
            prefix = trigger["value"] ?? prefix
        }
        .onTrigger("unmount") { _ in
            isMounted = false
        }
    }
}
