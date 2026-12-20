import Foundation
import IOKit.ps
import Observation

/// Monitors the Mac's power source, Low Power Mode, and internal battery.
///
/// Store in `@State`. Updates arrive automatically without polling; instances share a single monitor that starts on
/// first read and stops when all instances are deallocated.
///
/// On Macs without an internal battery, ``status`` is `nil`, while ``powerSource`` and ``isLowPowerMode`` remain
/// available.
///
/// ```swift
/// struct BatteryItem: BarContent {
///     @State private var battery = Battery()
///
///     var body: some BarContent {
///         if let status = battery.status {
///             Item(status.level.formatted(.percent.precision(.fractionLength(0))))
///         }
///     }
/// }
/// ```
public final class Battery: Observable {
    /// The power source currently supplying the system.
    public nonisolated enum PowerSource: Equatable, Sendable {
        case battery
        case ac
        case unknown
    }

    /// The charging state of an internal battery.
    public nonisolated enum ChargingState: Equatable, Sendable {
        /// Running on battery power.
        case discharging

        /// Actively charging from external power.
        case charging

        /// Fully charged on external power.
        case charged

        /// Connected to external power, but not charging (for example, Optimized Battery Charging holding at 80%).
        case notCharging
    }

    /// Current charge and charging status of the internal battery.
    public nonisolated struct Status: Equatable, Sendable {
        /// Charge level from `0.0` (empty) to `1.0` (full).
        public let level: Double

        /// Current charging state.
        public let chargingState: ChargingState

        /// Estimated time remaining until empty (when discharging) or until full (when charging), or `nil` when
        /// unavailable or still calculating.
        public let timeRemaining: Duration?

        /// Creates a battery status value.
        public init(level: Double, chargingState: ChargingState, timeRemaining: Duration?) {
            self.level = level
            self.chargingState = chargingState
            self.timeRemaining = timeRemaining
        }
    }

    // Lazy so discarded `@State` initial values don't start monitoring.
    private lazy var monitor = BatteryMonitor.shared()

    /// Creates a battery and power monitor.
    public init() {}

    /// The current status of the internal battery, or `nil` on Macs without an internal battery.
    public var status: Status? { monitor.status }

    /// Whether the system is running on battery or AC power.
    public var powerSource: PowerSource { monitor.powerSource }

    /// Whether macOS Low Power Mode is currently enabled.
    public var isLowPowerMode: Bool { monitor.isLowPowerMode }
}

@Observable
private final class BatteryMonitor {
    private static var cache = SharedInstance<BatteryMonitor>()

    static func shared() -> BatteryMonitor {
        cache.getOrCreate { BatteryMonitor() }
    }

    private(set) var status: Battery.Status?
    private(set) var powerSource = Battery.PowerSource.unknown
    private(set) var isLowPowerMode = false
    @ObservationIgnored private var callbackBox: CallbackBox?
    @ObservationIgnored private var runLoopSource: CFRunLoopSource?
    @ObservationIgnored private var lowPowerObserver: (any NSObjectProtocol)?

    private init() {
        refresh()
        registerNotifications()
    }

    isolated deinit {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            CFRunLoopSourceInvalidate(runLoopSource)
        }
        if let lowPowerObserver {
            NotificationCenter.default.removeObserver(lowPowerObserver)
        }
    }

    fileprivate func refresh() {
        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        (status, powerSource) = Self.readPowerSources()
    }

    private static func readPowerSources() -> (status: Battery.Status?, powerSource: Battery.PowerSource) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
            return (nil, .unknown)
        }

        let systemPowerSource =
            parsePowerSource(
                IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
            ) ?? .unknown

        guard let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, systemPowerSource)
        }

        for source in sources {
            guard
                let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                description[kIOPSIsPresentKey] as? Bool ?? true
            else {
                continue
            }

            let current = description[kIOPSCurrentCapacityKey] as? Int ?? 0
            let maxCapacity = description[kIOPSMaxCapacityKey] as? Int ?? 100
            let level = maxCapacity > 0 ? min(1, max(0, Double(current) / Double(maxCapacity))) : 0

            let powerSource =
                parsePowerSource(description[kIOPSPowerSourceStateKey] as? String) ?? systemPowerSource
            let state = chargingState(
                powerSource: powerSource,
                isCharging: description[kIOPSIsChargingKey] as? Bool ?? false,
                isCharged: description[kIOPSIsChargedKey] as? Bool ?? false
            )
            let timeRemaining = remainingDuration(from: description, state: state)

            return (
                Battery.Status(level: level, chargingState: state, timeRemaining: timeRemaining),
                powerSource
            )
        }

        return (nil, systemPowerSource)
    }

    private static func parsePowerSource(_ rawValue: String?) -> Battery.PowerSource? {
        switch rawValue {
        case kIOPSBatteryPowerValue: .battery
        case kIOPSACPowerValue: .ac
        default: nil
        }
    }

    // Check `.battery` before `isCharged`: macOS can briefly report `kIOPSIsChargedKey == true` on a 100% battery
    // right after unplugging.
    private static func chargingState(
        powerSource: Battery.PowerSource,
        isCharging: Bool,
        isCharged: Bool
    ) -> Battery.ChargingState {
        switch powerSource {
        case .battery:
            .discharging
        case .ac:
            if isCharged {
                .charged
            } else if isCharging {
                .charging
            } else {
                .notCharging
            }
        case .unknown:
            if isCharged {
                .charged
            } else if isCharging {
                .charging
            } else {
                .discharging
            }
        }
    }

    private static func remainingDuration(from description: [String: Any], state: Battery.ChargingState) -> Duration? {
        let key: String
        switch state {
        case .discharging:
            key = kIOPSTimeToEmptyKey
        case .charging:
            key = kIOPSTimeToFullChargeKey
        case .charged, .notCharging:
            return nil
        }
        guard let minutes = description[key] as? Int, minutes > 0 else {
            return nil
        }
        return .seconds(minutes * 60)
    }

    private func registerNotifications() {
        let box = CallbackBox(monitor: self)
        callbackBox = box
        let context = Unmanaged.passUnretained(box).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource(powerSourceCallback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = source
        }
        lowPowerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh()
            }
        }
    }

    // Passed unretained to the IOKit run loop source. If the monitor is released off the main actor, `weak monitor`
    // zeroes immediately while `CallbackBox` stays alive until `isolated deinit` invalidates the run loop source.
    final class CallbackBox {
        weak var monitor: BatteryMonitor?

        init(monitor: BatteryMonitor) {
            self.monitor = monitor
        }
    }
}

private nonisolated func powerSourceCallback(_ context: UnsafeMutableRawPointer?) {
    guard let context else { return }
    let box = Unmanaged<BatteryMonitor.CallbackBox>.fromOpaque(context).takeUnretainedValue()
    // Registered on the main run loop in `BatteryMonitor.registerNotifications`.
    MainActor.assumeIsolated {
        box.monitor?.refresh()
    }
}
