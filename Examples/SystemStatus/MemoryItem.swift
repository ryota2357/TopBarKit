import TopBarKit
import TopBarKitBuiltins

struct MemoryItem: BarContent {
    @State private var memory = Memory(interval: .seconds(5))

    var body: some BarContent {
        HBox {
            Item(symbol: "memorychip")
            Gap(4)
            Item(percent(memory.usage))
        }
        .popup {
            VBox {
                Item("Memory").font(.headline)
                Gap(6)
                MetricRow(label: "Used", value: "\(bytes(memory.used)) / \(bytes(memory.total))")
                MetricRow(label: "App", value: bytes(memory.app))
                MetricRow(label: "Wired", value: bytes(memory.wired))
                MetricRow(label: "Compressed", value: bytes(memory.compressed))
                MetricRow(label: "Cached", value: bytes(memory.cached))
                if memory.swapUsed > 0 {
                    Gap(4)
                    Divider()
                    Gap(4)
                    MetricRow(label: "Swap", value: bytes(memory.swapUsed))
                }
            }
            .padding(10)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
        }
    }
}
