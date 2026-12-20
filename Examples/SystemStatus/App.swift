import TopBarKit

@main
struct SystemStatus: TopBar {
    var body: some BarScene {
        Bar {
            Region(.left) {
                Item(symbol: "apple.logo")
                Gap(10)
                CPUItem()
                Gap(10)
                MemoryItem()
            }
            Region(.right) {
                VolumeItem()
                BatteryItem()
                Gap(10)
                ClockItem()
            }
        }
        .height(40)
        .padding(horizontal: 16)
        .font(.system(size: 14, weight: .medium).monospacedDigit())
        .foregroundStyle(.white)
        .background(.black.opacity(0.85))
    }
}
