import TopBarKit
import TopBarKitBuiltins

struct CPUItem: BarContent {
    @State private var cpu = CPU(interval: .seconds(3))

    var body: some BarContent {
        HBox {
            Item(symbol: "cpu")
            Gap(4)
            Item(percent(cpu.usage))
        }
        .popup {
            VBox {
                Item("CPU").font(.headline)
                Gap(6)
                MetricRow(label: "Total", value: percent(cpu.usage))
                MetricRow(label: "User", value: percent(cpu.user))
                MetricRow(label: "System", value: percent(cpu.system))
                MetricRow(label: "Idle", value: percent(cpu.idle))
            }
            .padding(10)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
        }
    }
}
