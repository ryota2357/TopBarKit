import TopBarKit

@main
struct Minimal: TopBar {
    var body: some BarScene {
        Bar {
            Region(.left) { Item("Hello, TopBarKit!") }
            Region(.right) { Item(symbol: "swift") }
        }
        .padding(horizontal: 12)
        .background(.black)
        .foregroundStyle(.white)
    }
}
