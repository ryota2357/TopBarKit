import Darwin
import Foundation
import Observation

/// Monitors physical memory and swap usage.
///
/// Values follow Activity Monitor conventions: ``used`` is the sum of ``app``, ``wired``, and ``compressed``,
/// excluding file caches (``cached``). Byte counts use `Int64` for direct use with
/// `.formatted(.byteCount(style: .memory))`.
///
/// Store in `@State`. Instances with the same `interval` share a single monitor that starts on first read and stops
/// when all instances are deallocated.
///
/// ```swift
/// struct MemoryItem: BarContent {
///     @State private var memory = Memory(interval: .seconds(5))
///
///     var body: some BarContent {
///         Item(memory.used.formatted(.byteCount(style: .memory)))
///     }
/// }
/// ```
public final class Memory: Observable {
    private let interval: Duration
    // Lazy so discarded `@State` initial values don't start monitoring.
    private lazy var monitor = MemoryMonitor.shared(interval: interval)

    /// Creates a memory monitor that polls at `interval` (clamped to at least 100 milliseconds).
    public init(interval: Duration = .seconds(5)) {
        self.interval = max(interval, .milliseconds(100))
    }

    /// Total physical RAM in bytes.
    public var total: Int64 { monitor.total }

    /// Used memory in bytes (``app`` + ``wired`` + ``compressed``).
    public var used: Int64 { monitor.used }

    /// Application (anonymous, non-purgeable) memory in bytes.
    public var app: Int64 { monitor.app }

    /// Wired kernel memory in bytes.
    public var wired: Int64 { monitor.wired }

    /// Memory occupied by the compressor in bytes.
    public var compressed: Int64 { monitor.compressed }

    /// File-backed and purgeable cached memory in bytes.
    public var cached: Int64 { monitor.cached }

    /// Swap space currently in use, in bytes.
    public var swapUsed: Int64 { monitor.swapUsed }

    /// Total allocated swap space in bytes.
    public var swapTotal: Int64 { monitor.swapTotal }

    /// Ratio of ``used`` memory to ``total`` physical RAM, from `0.0` to `1.0`.
    public var usage: Double { monitor.usage }
}

@Observable
private final class MemoryMonitor {
    private static var cache = SharedInstances<Duration, MemoryMonitor>()

    static func shared(interval: Duration) -> MemoryMonitor {
        cache.getOrCreate(for: interval) { MemoryMonitor(interval: interval) }
    }

    let total = Int64(clamping: ProcessInfo.processInfo.physicalMemory)
    private(set) var used: Int64 = 0
    private(set) var app: Int64 = 0
    private(set) var wired: Int64 = 0
    private(set) var compressed: Int64 = 0
    private(set) var cached: Int64 = 0
    private(set) var swapUsed: Int64 = 0
    private(set) var swapTotal: Int64 = 0
    private(set) var usage = 0.0
    @ObservationIgnored private let pageSize = MemoryMonitor.readPageSize() ?? UInt64(max(0, getpagesize()))
    @ObservationIgnored private var pollingTask: Task<Void, Never>?

    private init(interval: Duration) {
        refresh()
        startPolling(interval: interval)
    }

    isolated deinit {
        pollingTask?.cancel()
    }

    private func refresh() {
        let hostPort = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, hostPort) }

        var vmStat = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let vmStatus = withUnsafeMutablePointer(to: &vmStat) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(hostPort, HOST_VM_INFO64, rebound, &count)
            }
        }
        guard vmStatus == KERN_SUCCESS else {
            return
        }

        let internalPages = UInt64(vmStat.internal_page_count)
        let purgeablePages = UInt64(vmStat.purgeable_count)
        let appPages = internalPages > purgeablePages ? internalPages - purgeablePages : 0

        app = Int64(clamping: appPages * pageSize)
        wired = Int64(clamping: UInt64(vmStat.wire_count) * pageSize)
        compressed = Int64(clamping: UInt64(vmStat.compressor_page_count) * pageSize)
        used = app + wired + compressed
        cached = Int64(clamping: (UInt64(vmStat.external_page_count) + purgeablePages) * pageSize)
        usage = total > 0 ? min(1, Double(used) / Double(total)) : 0

        if let swap = Self.readSwapUsage() {
            swapUsed = swap.used
            swapTotal = swap.total
        }
    }

    private func startPolling(interval: Duration) {
        let tolerance = min(interval * 0.1, .milliseconds(500))
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: interval, tolerance: tolerance)
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                self.refresh()
            }
        }
    }

    private static func readPageSize() -> UInt64? {
        let hostPort = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, hostPort) }
        var pageSize: vm_size_t = 0
        guard host_page_size(hostPort, &pageSize) == KERN_SUCCESS else {
            return nil
        }
        return UInt64(pageSize)
    }

    private static func readSwapUsage() -> (used: Int64, total: Int64)? {
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 else {
            return nil
        }
        return (used: Int64(clamping: swap.xsu_used), total: Int64(clamping: swap.xsu_total))
    }
}
