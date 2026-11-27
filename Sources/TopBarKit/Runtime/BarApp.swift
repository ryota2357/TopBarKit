import AppKit
import SkyLightBridge

enum BarLaunchError: Error {
    case anotherInstanceRunning
    case ipcUnavailable
    case missingSkyLightFunction(name: String)
    case stickySpaceRefused
    case statusItemUnavailable
    case noScreen

    var message: String {
        switch self {
        case .anotherInstanceRunning:
            "another instance is running and did not quit"
        case .ipcUnavailable:
            "could not create the run loop source for incoming commands"
        case .missingSkyLightFunction(let name):
            "this version of macOS lacks \(name), which keeps the bar in place across Spaces"
        case .stickySpaceRefused:
            "the window server refused to create the Space that keeps the bar in place"
        case .statusItemUnavailable:
            "could not add the status item that tells when the system menu bar is shown"
        case .noScreen:
            "no screen to show the bar on"
        }
    }
}

extension TopBar {
    static func run(listeningOn port: BarPort) throws(BarLaunchError) {
        quitRunningInstance(listeningOn: port)

        let triggerCenter = TriggerCenter()
        let listener = try listen(on: port, triggerCenter: triggerCenter)

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let stickySpace = try makeStickySpace()
        guard let menuBarSensor = SystemMenuBarSensor() else {
            throw .statusItemUnavailable
        }
        let window = try BarWindow(
            showing: Self(),
            in: stickySpace,
            menuBarSensor: menuBarSensor,
            triggerCenter: triggerCenter
        )
        withExtendedLifetime((window, menuBarSensor, listener)) {
            app.run()
        }
    }
}

private func respond(to request: BarPort.Request, triggerCenter: TriggerCenter) -> BarPort.Response {
    switch request {
    case .trigger(let name, let values):
        triggerCenter.dispatch(Trigger(name: name, values: values))
        return .done
    case .quit:
        terminateAfterResponding()
        return .done
    }
}

private func quitRunningInstance(listeningOn port: BarPort) {
    do {
        _ = try port.send(.quit)
    } catch .notListening {
        return
    } catch {}
    let deadline = ContinuousClock.now + .seconds(3)
    while port.isListening, ContinuousClock.now < deadline {
        Thread.sleep(forTimeInterval: 0.02)
    }
}

private func listen(on port: BarPort, triggerCenter: TriggerCenter) throws(BarLaunchError) -> BarPort.Listener {
    do {
        return try port.listenOnMainRunLoop { respond(to: $0, triggerCenter: triggerCenter) }
    } catch {
        switch error {
        case .alreadyListening: throw .anotherInstanceRunning
        case .runLoopSourceUnavailable: throw .ipcUnavailable
        }
    }
}

private func makeStickySpace() throws(BarLaunchError) -> StickySpace {
    do {
        return try StickySpace()
    } catch {
        switch error {
        case .missingFunction(let name): throw .missingSkyLightFunction(name: name)
        case .refused: throw .stickySpaceRefused
        }
    }
}

private func terminateAfterResponding() {
    DispatchQueue.main.async { NSApplication.shared.terminate(nil) }
}
