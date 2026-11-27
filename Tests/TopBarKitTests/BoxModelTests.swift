import Testing

@testable import TopBarKit

@Suite struct BoxModelTests {
    @Test func `item fills the bar height`() throws {
        let image = try render(
            Bar {
                Region(.left) {
                    Item("A").padding(horizontal: 8).background(Marker.red.color)
                }
            }
        )
        #expect(image.rows(of: .red) == 0...31)
    }

    @Test func `vertical padding after background insets the background`() throws {
        let image = try render(
            Bar {
                Region(.left) {
                    Item("A").background(Marker.red.color).padding(vertical: 4)
                }
            }
        )
        #expect(image.rows(of: .red) == 4...27)
    }

    @Test func `generic component lays out horizontally when conforming to BarContent and vertically otherwise`()
        throws
    {
        let horizontal = try render(
            Bar {
                Region(.left) {
                    Pair(
                        first: Item("A").background(Marker.red.color),
                        second: Item("B").background(Marker.blue.color)
                    )
                }
            }
        )
        let horizontalRedCols = try #require(horizontal.columns(of: .red))
        let horizontalBlueCols = try #require(horizontal.columns(of: .blue))
        #expect(horizontalRedCols.upperBound < horizontalBlueCols.lowerBound)
        #expect(horizontal.rows(of: .red) == horizontal.rows(of: .blue))

        let vertical = try renderPopup(
            Pair(
                first: VBox { Item("A").background(Marker.red.color) },
                second: VBox { Item("B").background(Marker.blue.color) }
            )
        )
        let verticalRedRows = try #require(vertical.rows(of: .red))
        let verticalBlueRows = try #require(vertical.rows(of: .blue))
        #expect(verticalRedRows.upperBound < verticalBlueRows.lowerBound)
        #expect(vertical.columns(of: .red)?.lowerBound == vertical.columns(of: .blue)?.lowerBound)
    }
}

private struct Pair<Content: PopupContent>: PopupContent {
    let first: Content
    let second: Content

    var body: _PairNode<Content, Content> {
        first
        second
    }
}

extension Pair: BarContent where Content: BarContent {}
