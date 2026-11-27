// ForEach expands inline like a for loop and does not accept modifiers.

import TopBarKit

struct PaddingOnForEach: BarContent {
    var body: some BarContent {
        ForEach([1, 2], id: \.self) { Item("\($0)") }.padding(4)  // expected-error {{has no member 'padding'}}
    }
}
