import Foundation

struct BarPort {
    nonisolated enum Request: Codable, Equatable {
        case trigger(name: String, values: [String: String])
        case quit
    }

    nonisolated enum Response: Codable, Equatable {
        case done
        case unreadableRequest
    }

    enum SendError: Error {
        case notListening
        case failed(status: Int32)
        case unreadableResponse
    }

    enum ListenError: Error, Equatable {
        case alreadyListening
        case runLoopSourceUnavailable
    }

    private static let sendTimeout: CFTimeInterval = 1
    private static let responseTimeout: CFTimeInterval = 1

    private let name: CFString

    static var ofThisExecutable: BarPort {
        BarPort(name: "TopBarKit.\(ProcessInfo.processInfo.processName)")
    }

    init(name: String) {
        self.name = name as CFString
    }

    var isListening: Bool {
        CFMessagePortCreateRemote(nil, name) != nil
    }

    func send(_ request: Request) throws(SendError) -> Response {
        guard let remote = CFMessagePortCreateRemote(nil, name) else {
            throw .notListening
        }
        let data: Data
        do {
            data = try PropertyListEncoder().encode(request)
        } catch {
            preconditionFailure("encoding a BarPort.Request can't fail: \(error)")
        }
        var reply: Unmanaged<CFData>?
        let status = CFMessagePortSendRequest(
            remote,
            0,
            data as CFData,
            Self.sendTimeout,
            Self.responseTimeout,
            CFRunLoopMode.defaultMode.rawValue,
            &reply
        )
        guard status == kCFMessagePortSuccess else {
            throw .failed(status: status)
        }
        guard let replyData = reply?.takeRetainedValue() as Data?,
            let response = try? PropertyListDecoder().decode(Response.self, from: replyData)
        else { throw .unreadableResponse }
        return response
    }

    func listenOnMainRunLoop(handler: @escaping (Request) -> Response) throws(ListenError) -> Listener {
        try Listener(name: name, handler: RequestHandler(handle: handler))
    }

    final class Listener {
        private let port: CFMessagePort
        // Kept alive here because the port's context refers to it without retaining it.
        private let handler: RequestHandler

        fileprivate init(name: CFString, handler: RequestHandler) throws(ListenError) {
            var context = CFMessagePortContext(
                version: 0,
                info: Unmanaged.passUnretained(handler).toOpaque(),
                retain: nil,
                release: nil,
                copyDescription: nil
            )
            var shouldFreeInfo: DarwinBoolean = false
            // `shouldFreeInfo` is true when a local port with the same name already exists in this process, in which
            // case CoreFoundation ignores `context` and returns the existing port instead of creating a new one.
            guard let port = CFMessagePortCreateLocal(nil, name, receive, &context, &shouldFreeInfo),
                !shouldFreeInfo.boolValue
            else {
                throw .alreadyListening
            }
            guard let source = CFMessagePortCreateRunLoopSource(nil, port, 0) else {
                CFMessagePortInvalidate(port)
                throw .runLoopSourceUnavailable
            }
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            self.port = port
            self.handler = handler
        }

        // Invalidating the port also removes its run loop source, and running on MainActor ensures no `receive`
        // callback can still read `handler` before it is released.
        isolated deinit {
            CFMessagePortInvalidate(port)
        }
    }
}

private final class RequestHandler {
    let handle: (BarPort.Request) -> BarPort.Response

    init(handle: @escaping (BarPort.Request) -> BarPort.Response) {
        self.handle = handle
    }
}

private nonisolated func receive(
    _ port: CFMessagePort?,
    _ id: Int32,
    _ data: CFData?,
    _ info: UnsafeMutableRawPointer?
) -> Unmanaged<CFData>? {
    guard let info else { return nil }
    let handler = Unmanaged<RequestHandler>.fromOpaque(info).takeUnretainedValue()
    let request = (data as Data?).flatMap { try? PropertyListDecoder().decode(BarPort.Request.self, from: $0) }
    let response = MainActor.assumeIsolated {
        request.map(handler.handle) ?? .unreadableRequest
    }
    guard let reply = try? PropertyListEncoder().encode(response) else { return nil }
    return Unmanaged.passRetained(reply as CFData)
}
