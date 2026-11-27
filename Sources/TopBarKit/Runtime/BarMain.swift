import Foundation

private let topBarKitVersion = "0.0.1"
private let programName = ProcessInfo.processInfo.processName

func runMain<Root: TopBar>(_: Root.Type) {
    let port = BarPort.ofThisExecutable
    switch parseCommand() {
    case .run:
        do {
            try Root.run(listeningOn: port)
        } catch {
            fail(error.message)
        }
    case .trigger(let name, let values):
        switch send(.trigger(name: name, values: values), to: port) {
        case .done: break
        case .unreadableRequest: fail("the running bar could not read the trigger")
        }
    case .quit:
        switch send(.quit, to: port) {
        case .done: break
        case .unreadableRequest: fail("the running bar could not read the quit request")
        }
    case .version:
        if let version = Root.version {
            print("\(version) (TopBarKit \(topBarKitVersion))")
        } else {
            print("TopBarKit \(topBarKitVersion)")
        }
    case .help:
        print(BarCommand.usage(programName: programName))
    }
}

private func parseCommand() -> BarCommand {
    do {
        return try BarCommand(
            arguments: Array(CommandLine.arguments.dropFirst()),
            environment: ProcessInfo.processInfo.environment
        )
    } catch {
        fail("\(error.message)\n\n\(BarCommand.usage(programName: programName))", status: 2)
    }
}

private func send(_ request: BarPort.Request, to port: BarPort) -> BarPort.Response {
    do {
        return try port.send(request)
    } catch {
        switch error {
        case .notListening: fail("the bar is not running")
        case .failed(let status): fail("could not reach the bar (CFMessagePort status \(status))")
        case .unreadableResponse: fail("could not read the response of the running bar")
        }
    }
}

private func fail(_ message: String, status: Int32 = 1) -> Never {
    try? FileHandle.standardError.write(contentsOf: Data("\(programName): \(message)\n".utf8))
    exit(status)
}
