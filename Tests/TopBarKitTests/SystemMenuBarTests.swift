import Testing

@testable import TopBarKit

@Suite struct SystemMenuBarBehaviorTests {
    @Test func `staying region keeps the bar background`() {
        let bar = Bar {
            Region(.left) {}.whileSystemMenuBarShown(.stay)
        }
        #expect(bar._makeBar().hasStayingRegion)
    }

    @Test func `staying region in an inactive branch is ignored`() {
        let includeRegion = false
        let bar = Bar {
            if includeRegion {
                Region(.left) {}.whileSystemMenuBarShown(.stay)
            }
            Region(.right) {}
        }
        #expect(!bar._makeBar().hasStayingRegion)
    }

    @Test func `innermost behavior overrides an outer stay`() {
        let bar = Bar {
            Region(.left) {}
                .whileSystemMenuBarShown(.hide)
                .whileSystemMenuBarShown(.stay)
        }
        #expect(!bar._makeBar().hasStayingRegion)
    }
}
