// Popup-only content such as VBox cannot be placed in a Region, even inside an HBox.

import TopBarKit

struct VBoxInsideHBox: TopBar {
    var body: some BarScene {
        Bar {
            Region(.left) {
                HBox {
                    Item("a")
                    // expected-error@+1 2 {{requires that 'VBox<Item>' conform to 'BarContent'}}
                    VBox { Item("b") }
                }
            }
        }
    }
}
