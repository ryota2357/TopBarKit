import AppKit
import Foundation
import Observation

/// Monitors the system wall-clock time.
///
/// Store in `@State`. Instances with the same `granularity` share a single ticker that starts on first read and stops
/// when all instances are deallocated. ``now`` updates on each second or minute boundary, as well as on clock, time
/// zone, locale, and wake-from-sleep changes.
///
/// ```swift
/// struct ClockItem: BarContent {
///     @State private var clock = SystemClock()
///
///     var body: some BarContent {
///         Item(clock.now.formatted(.dateTime.hour().minute()))
///     }
/// }
/// ```
public final class SystemClock: Observable {
    /// How frequently ``SystemClock`` advances ``now``.
    public nonisolated enum Granularity: Hashable, Sendable {
        /// Updates at the start of every second.
        case second

        /// Updates at the start of every minute.
        case minute
    }

    private let granularity: Granularity
    // Lazy so discarded `@State` initial values don't start monitoring.
    private lazy var ticker = ClockTicker.shared(granularity: granularity)

    /// Creates a system clock that updates at the given granularity.
    public init(granularity: Granularity = .minute) {
        self.granularity = granularity
    }

    /// The current wall-clock date and time.
    public var now: Date { ticker.now }
}

@Observable
private final class ClockTicker {
    private static var cache = SharedInstances<SystemClock.Granularity, ClockTicker>()

    static func shared(granularity: SystemClock.Granularity) -> ClockTicker {
        cache.getOrCreate(for: granularity) { ClockTicker(granularity: granularity) }
    }

    private(set) var now = Date()
    @ObservationIgnored private let granularity: SystemClock.Granularity
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [(NotificationCenter, any NSObjectProtocol)] = []

    private init(granularity: SystemClock.Granularity) {
        self.granularity = granularity
        registerNotifications()
        scheduleTicks()
    }

    isolated deinit {
        tickTask?.cancel()
        for (center, token) in observers {
            center.removeObserver(token)
        }
    }

    private func registerNotifications() {
        let onSystemChange: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleSystemTimeChange()
            }
        }
        let defaultCenter = NotificationCenter.default
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let registrations: [(NotificationCenter, Notification.Name)] = [
            (defaultCenter, .NSSystemClockDidChange),
            (defaultCenter, .NSSystemTimeZoneDidChange),
            (defaultCenter, NSLocale.currentLocaleDidChangeNotification),
            (workspaceCenter, NSWorkspace.didWakeNotification),
        ]
        observers = registrations.map { center, name in
            let token = center.addObserver(forName: name, object: nil, queue: .main, using: onSystemChange)
            return (center, token)
        }
    }

    private func handleSystemTimeChange() {
        now = Date()
        scheduleTicks()
    }

    private func scheduleTicks() {
        tickTask?.cancel()
        let step = granularity.stepSeconds
        let tolerance = granularity.sleepTolerance
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                let seconds = Date().timeIntervalSince1970
                let nextBoundary = (floor(seconds / step) + 1) * step
                do {
                    try await Self.sleepUntilWallClock(nextBoundary, tolerance: tolerance)
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                self.now = Date()
            }
        }
    }

    // `Task.sleep` uses `ContinuousClock`, which can wake slightly before a wall-clock boundary under NTP slewing.
    // Re-sleep any remaining fraction so a tick is not published just before the boundary.
    private static func sleepUntilWallClock(_ targetTimestamp: TimeInterval, tolerance: Duration) async throws {
        for attempt in 0..<4 {
            let remaining = targetTimestamp - Date().timeIntervalSince1970
            guard remaining > 0.001 else { return }
            let sleepTolerance = attempt == 0 ? tolerance : .milliseconds(5)
            try await Task.sleep(for: .seconds(remaining), tolerance: sleepTolerance)
        }
    }
}

extension SystemClock.Granularity {
    fileprivate var stepSeconds: TimeInterval {
        switch self {
        case .second: 1
        case .minute: 60
        }
    }

    fileprivate var sleepTolerance: Duration {
        switch self {
        case .second: .milliseconds(20)
        case .minute: .milliseconds(50)
        }
    }
}
