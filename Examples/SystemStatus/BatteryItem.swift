import TopBarKit
import TopBarKitBuiltins

struct BatteryItem: BarContent {
    @State private var battery = Battery()

    var body: some BarContent {
        if let status = battery.status {
            Gap(10)
            HBox {
                Item(symbol: symbolName(for: status))
                Gap(4)
                Item(percent(status.level))
            }
            .popup {
                VBox {
                    Item("Battery").font(.headline)
                    Gap(6)
                    MetricRow(label: "Charge", value: percent(status.level))
                    MetricRow(label: "State", value: stateDescription(for: status.chargingState))
                    if let remaining = status.timeRemaining {
                        MetricRow(label: "Remaining", value: remaining.formatted(.units(allowed: [.hours, .minutes])))
                    }
                    if battery.isLowPowerMode {
                        MetricRow(label: "Low Power", value: "On")
                    }
                }
                .padding(10)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
            }
        }
    }

    private func symbolName(for status: Battery.Status) -> String {
        switch status.chargingState {
        case .charging: "battery.100percent.bolt"
        case .charged, .notCharging: "powerplug.fill"
        case .discharging:
            switch status.level {
            case 0.88...: "battery.100percent"
            case 0.63...: "battery.75percent"
            case 0.38...: "battery.50percent"
            case 0.13...: "battery.25percent"
            default: "battery.0percent"
            }
        }
    }

    private func stateDescription(for state: Battery.ChargingState) -> String {
        switch state {
        case .charging: "Charging"
        case .charged: "Charged"
        case .notCharging: "On AC (Not Charging)"
        case .discharging: "On Battery"
        }
    }
}
