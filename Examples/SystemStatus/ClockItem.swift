import TopBarKit
import TopBarKitBuiltins

struct ClockItem: BarContent {
    @State private var clock = SystemClock(granularity: .second)

    var body: some BarContent {
        Item(clock.now.formatted(.dateTime.month().day().hour().minute().second()))
    }
}
