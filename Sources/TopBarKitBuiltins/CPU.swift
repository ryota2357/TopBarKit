import Darwin
import Observation

/// Monitors overall CPU usage across all cores.
///
/// Store in `@State`. Instances with the same `interval` share a single monitor that starts on first read and stops
/// when all instances are deallocated. Because CPU usage is measured across two samples, properties report 0%
/// (100% idle) briefly before the first reading arrives, then update every `interval`.
///
/// ```swift
/// struct CPUItem: BarContent {
///     @State private var cpu = CPU(interval: .seconds(2))
///
///     var body: some BarContent {
///         Item(cpu.usage.formatted(.percent.precision(.fractionLength(0))))
///     }
/// }
/// ```
public final class CPU: Observable {
    private let interval: Duration
    // Lazy so discarded `@State` initial values don't start monitoring.
    private lazy var monitor = CPUMonitor.shared(interval: interval)

    /// Creates a CPU monitor that samples at `interval` (clamped to at least 100 milliseconds).
    public init(interval: Duration = .seconds(2)) {
        self.interval = max(interval, .milliseconds(100))
    }

    /// Combined ``user`` and ``system`` CPU usage from `0.0` to `1.0`.
    public var usage: Double { monitor.usage }

    /// User-space CPU usage (including nice) from `0.0` to `1.0`.
    public var user: Double { monitor.user }

    /// Kernel/system CPU usage from `0.0` to `1.0`.
    public var system: Double { monitor.system }

    /// Idle CPU fraction from `0.0` to `1.0`.
    public var idle: Double { monitor.idle }
}

@Observable
private final class CPUMonitor {
    private struct Ticks {
        let user: UInt32
        let system: UInt32
        let idle: UInt32
        let nice: UInt32
    }

    private static var cache = SharedInstances<Duration, CPUMonitor>()

    static func shared(interval: Duration) -> CPUMonitor {
        cache.getOrCreate(for: interval) { CPUMonitor(interval: interval) }
    }

    private(set) var usage = 0.0
    private(set) var user = 0.0
    private(set) var system = 0.0
    private(set) var idle = 1.0
    @ObservationIgnored private var previousTicks: Ticks?
    @ObservationIgnored private var pollingTask: Task<Void, Never>?

    private init(interval: Duration) {
        previousTicks = Self.readTicks()
        startPolling(interval: interval)
    }

    isolated deinit {
        pollingTask?.cancel()
    }

    private func startPolling(interval: Duration) {
        // Take the first delta soon so longer intervals don't stay at 0% for a full period.
        let initialDelay = min(interval, .milliseconds(500))
        let steadyTolerance = min(interval * 0.1, .milliseconds(500))
        let initialTolerance = min(steadyTolerance, .milliseconds(50))
        pollingTask = Task { [weak self] in
            var hasInitialSample = false
            while !Task.isCancelled {
                let delay = hasInitialSample ? interval : initialDelay
                let tolerance = hasInitialSample ? steadyTolerance : initialTolerance
                do {
                    try await Task.sleep(for: delay, tolerance: tolerance)
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                if self.sample() {
                    hasInitialSample = true
                }
            }
        }
    }

    private func sample() -> Bool {
        guard let current = Self.readTicks() else { return false }
        defer { previousTicks = current }
        guard let previous = previousTicks else { return false }

        let userTicks = UInt64(current.user &- previous.user) + UInt64(current.nice &- previous.nice)
        let systemTicks = UInt64(current.system &- previous.system)
        let idleTicks = UInt64(current.idle &- previous.idle)
        let totalTicks = userTicks + systemTicks + idleTicks
        guard totalTicks > 0 else { return false }

        let total = Double(totalTicks)
        user = Double(userTicks) / total
        system = Double(systemTicks) / total
        idle = Double(idleTicks) / total
        usage = Double(userTicks + systemTicks) / total
        return true
    }

    private static func readTicks() -> Ticks? {
        let hostPort = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, hostPort) }

        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics(hostPort, HOST_CPU_LOAD_INFO, rebound, &count)
            }
        }
        guard status == KERN_SUCCESS else {
            return nil
        }

        // Tuple order matches `CPU_STATE_{USER,SYSTEM,IDLE,NICE}`.
        return Ticks(
            user: info.cpu_ticks.0,
            system: info.cpu_ticks.1,
            idle: info.cpu_ticks.2,
            nice: info.cpu_ticks.3
        )
    }
}
