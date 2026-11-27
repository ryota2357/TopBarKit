import Foundation
import Testing

@testable import TopBarKit

@Suite struct BarPortTests {
    private let port = BarPort(name: "TopBarKit.test.\(UUID().uuidString)")

    @Test func `delivers a trigger request to a listening port`() throws {
        var received: [BarPort.Request] = []
        let listener = try port.listenOnMainRunLoop { request in
            received.append(request)
            return .done
        }

        let response = try withExtendedLifetime(listener) {
            try port.send(.trigger(name: "foo", values: ["k": "v"]))
        }

        #expect(response == .done)
        #expect(received == [.trigger(name: "foo", values: ["k": "v"])])
    }

    @Test func `rejects a second listener for the same name until the first is released`() throws {
        do {
            let first = try port.listenOnMainRunLoop { _ in .done }
            withExtendedLifetime(first) {
                _ = #expect(throws: BarPort.ListenError.alreadyListening) {
                    try port.listenOnMainRunLoop { _ in .done }
                }
            }
        }

        #expect(!port.isListening)
        #expect(throws: Never.self) {
            _ = try port.listenOnMainRunLoop { _ in .done }
        }
    }
}
