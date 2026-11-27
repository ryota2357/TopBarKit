import SwiftUI
import Testing

@testable import TopBarKit

extension GUITests {
    @Suite struct ClickAreaTests {
        @Test func `click area matches the box where onClick is applied`() throws {
            var outerClicks = 0
            let outerBar = Bar {
                Region(.left) {
                    Item("A").background(.red).padding(vertical: 4).onClick { outerClicks += 1 }
                }
            }._makeBar()
            try withPanel(outerBar.content, size: CGSize(width: 200, height: outerBar.settings.height)) { panel in
                // Above the 24-point background pill, inside the padding enclosed by `onClick`.
                try click(panel, at: CGPoint(x: 2, y: 2))
                #expect(outerClicks == 1)

                // Outside the item's box.
                try click(panel, at: CGPoint(x: 190, y: 16))
                #expect(outerClicks == 1)
            }

            var innerClicks = 0
            let innerBar = Bar {
                Region(.left) {
                    Item("A").background(.red).onClick { innerClicks += 1 }.padding(vertical: 4)
                }
            }._makeBar()
            try withPanel(innerBar.content, size: CGSize(width: 200, height: innerBar.settings.height)) { panel in
                // Above the 24-point pill, in padding outside `onClick`.
                try click(panel, at: CGPoint(x: 2, y: 2))
                #expect(innerClicks == 0)

                // Inside the pill enclosed by `onClick`.
                try click(panel, at: CGPoint(x: 2, y: 16))
                #expect(innerClicks == 1)
            }
        }
    }
}
