import Foundation

func spinMainRunLoop(for duration: TimeInterval = 0.05) {
    RunLoop.main.run(until: Date(timeIntervalSinceNow: duration))
}

// Spins the main run loop for AppKit/SwiftUI updates, then yields the main queue so pending
// `DispatchQueue.main.async` work can run while a `@MainActor` test is suspended.
func flushMainLoop() async {
    spinMainRunLoop()
    await withCheckedContinuation { continuation in
        DispatchQueue.main.async { continuation.resume() }
    }
    spinMainRunLoop()
}
