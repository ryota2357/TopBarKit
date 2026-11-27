// SwiftUI views placed in a ContentBuilder produce a custom diagnostic listing valid TopBarKit content types.

import TopBarKit

struct TextInBarContent: BarContent {
    var body: some BarContent {
        // expected-error@+1 {{only BarContent or PopupContent, such as Item, HBox, or ForEach, can be placed here}}
        Text("x")
    }
}
