import AudioToolbox
import CoreAudio
import Foundation
import Observation

/// Monitors and controls the default audio output device's volume and mute state.
///
/// Store in `@State`. Updates arrive automatically without polling and follow changes to the default output device.
/// Instances share a single monitor that starts on first access and stops when all instances are deallocated.
///
/// Check ``isVolumeSupported`` before displaying ``level`` or binding it to a `Slider`: outputs such as HDMI displays
/// do not support software volume control.
///
/// ```swift
/// struct VolumePopup: PopupContent {
///     @Bindable var volume: Volume
///
///     var body: some PopupContent {
///         if volume.isVolumeSupported {
///             Slider(value: $volume.level).width(160)
///         }
///     }
/// }
/// ```
public final class Volume: Observable {
    // Lazy so discarded `@State` initial values don't start monitoring.
    private lazy var monitor = VolumeMonitor.shared()

    /// Creates a volume monitor and controller for the default audio output device.
    public init() {}

    /// The output volume from `0.0` (silent) to `1.0` (maximum), or `0.0` when ``isVolumeSupported`` is `false`.
    ///
    /// Assigning a finite value clamps it to `0.0...1.0` and writes it to the current default output device when
    /// ``isVolumeSupported`` is `true`. Matching macOS Control Center, raising the volume above `0.0` while muted
    /// unmutes the device. Non-finite values are ignored.
    public var level: Double {
        get { monitor.level }
        set { monitor.setLevel(newValue) }
    }

    /// Whether the default output device is muted.
    ///
    /// Assigning a value updates the device when ``isMuteSupported`` is `true`.
    public var isMuted: Bool {
        get { monitor.isMuted }
        set { monitor.setMuted(newValue) }
    }

    /// The name of the current default output device, or `nil` if unavailable.
    public var deviceName: String? { monitor.deviceName }

    /// Whether the current default output device supports software volume control.
    public var isVolumeSupported: Bool { monitor.isVolumeSupported }

    /// Whether the current default output device supports muting.
    public var isMuteSupported: Bool { monitor.isMuteSupported }

    /// Toggles ``isMuted`` if the current device supports muting.
    public func toggleMute() {
        isMuted.toggle()
    }

    /// Adjusts ``level`` by `delta`, clamped to `0.0...1.0`. Non-finite deltas are ignored.
    public func adjust(by delta: Double) {
        guard delta.isFinite else { return }
        level += delta
    }
}

@Observable
private final class VolumeMonitor {
    private struct ListenerRegistration {
        let objectID: AudioObjectID
        let address: AudioObjectPropertyAddress
        let block: AudioObjectPropertyListenerBlock
    }

    private static var cache = SharedInstance<VolumeMonitor>()

    static func shared() -> VolumeMonitor {
        cache.getOrCreate { VolumeMonitor() }
    }

    private(set) var level = 0.0
    private(set) var isMuted = false
    private(set) var deviceName: String?
    private(set) var isVolumeSupported = false
    private(set) var isMuteSupported = false
    @ObservationIgnored private var deviceID = AudioObjectID(kAudioObjectUnknown)
    @ObservationIgnored private var systemListeners: [ListenerRegistration] = []
    @ObservationIgnored private var deviceListeners: [ListenerRegistration] = []

    private init() {
        deviceID = Self.readDefaultOutputDevice()
        refreshAll()
        registerSystemListeners()
        registerDeviceListeners(for: deviceID)
    }

    isolated deinit {
        removeListeners(&deviceListeners)
        removeListeners(&systemListeners)
    }

    func setLevel(_ newLevel: Double) {
        guard newLevel.isFinite, isVolumeSupported, deviceID != kAudioObjectUnknown else { return }
        let scalar = Float32(min(1, max(0, newLevel)))
        guard Self.setVirtualMainVolume(scalar, on: deviceID) else { return }
        level = Double(scalar)
        if scalar > 0, isMuted {
            setMuted(false)
        }
    }

    func setMuted(_ muted: Bool) {
        guard isMuteSupported, deviceID != kAudioObjectUnknown else { return }
        guard Self.setMute(muted, on: deviceID) else { return }
        isMuted = muted
    }

    private func refreshAll() {
        isVolumeSupported = Self.isPropertySettable(.virtualMainVolume, on: deviceID)
        isMuteSupported = Self.isPropertySettable(.mute, on: deviceID)
        refreshLevel()
        refreshMute()
        refreshDeviceName()
    }

    private func refreshLevel() {
        guard isVolumeSupported else {
            level = 0
            return
        }
        level = Self.readVirtualMainVolume(on: deviceID).map { min(1, max(0, Double($0))) } ?? 0
    }

    private func refreshMute() {
        isMuted = Self.readMute(on: deviceID) ?? false
    }

    private func refreshDeviceName() {
        deviceName = Self.readDeviceName(on: deviceID)
    }

    private func registerSystemListeners() {
        let systemObject = AudioObjectID(kAudioObjectSystemObject)
        addListener(on: systemObject, address: .defaultOutputDevice, into: &systemListeners) {
            $0.handleDefaultDeviceChange(forceReattach: false)
        }
        addListener(on: systemObject, address: .serviceRestarted, into: &systemListeners) {
            $0.handleDefaultDeviceChange(forceReattach: true)
        }
    }

    private func registerDeviceListeners(for targetDevice: AudioObjectID) {
        guard targetDevice != kAudioObjectUnknown else { return }
        // Refresh each property individually: dragging a slider fires the volume listener continuously.
        addListener(on: targetDevice, address: .virtualMainVolume, into: &deviceListeners) {
            $0.refreshLevel()
        }
        addListener(on: targetDevice, address: .mute, into: &deviceListeners) {
            $0.refreshMute()
        }
        addListener(on: targetDevice, address: .deviceName, into: &deviceListeners) {
            $0.refreshDeviceName()
        }
    }

    private func handleDefaultDeviceChange(forceReattach: Bool) {
        let nextDevice = Self.readDefaultOutputDevice()
        if forceReattach || nextDevice != deviceID {
            removeListeners(&deviceListeners)
            deviceID = nextDevice
            registerDeviceListeners(for: nextDevice)
        }
        refreshAll()
    }

    private func addListener(
        on objectID: AudioObjectID,
        address: AudioObjectPropertyAddress,
        into registrations: inout [ListenerRegistration],
        handler: @escaping @MainActor (VolumeMonitor) -> Void
    ) {
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated {
                if let self { handler(self) }
            }
        }
        var mutableAddress = address
        if AudioObjectAddPropertyListenerBlock(objectID, &mutableAddress, DispatchQueue.main, block) == noErr {
            registrations.append(ListenerRegistration(objectID: objectID, address: address, block: block))
        }
    }

    private func removeListeners(_ registrations: inout [ListenerRegistration]) {
        for registration in registrations {
            var address = registration.address
            AudioObjectRemovePropertyListenerBlock(
                registration.objectID,
                &address,
                DispatchQueue.main,
                registration.block
            )
        }
        registrations.removeAll()
    }

    private static func readDefaultOutputDevice() -> AudioObjectID {
        readProperty(
            .defaultOutputDevice,
            on: AudioObjectID(kAudioObjectSystemObject),
            initial: AudioObjectID(kAudioObjectUnknown)
        ) ?? AudioObjectID(kAudioObjectUnknown)
    }

    private static func isPropertySettable(_ address: AudioObjectPropertyAddress, on device: AudioObjectID) -> Bool {
        guard device != kAudioObjectUnknown else { return false }
        var mutableAddress = address
        guard AudioObjectHasProperty(device, &mutableAddress) else { return false }
        var settable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(device, &mutableAddress, &settable) == noErr else { return false }
        return settable.boolValue
    }

    private static func readVirtualMainVolume(on device: AudioObjectID) -> Float32? {
        readProperty(.virtualMainVolume, on: device, initial: Float32(0))
    }

    private static func setVirtualMainVolume(_ value: Float32, on device: AudioObjectID) -> Bool {
        setProperty(value, for: .virtualMainVolume, on: device)
    }

    private static func readMute(on device: AudioObjectID) -> Bool? {
        readProperty(.mute, on: device, initial: UInt32(0)).map { $0 != 0 }
    }

    private static func setMute(_ muted: Bool, on device: AudioObjectID) -> Bool {
        setProperty(UInt32(muted ? 1 : 0), for: .mute, on: device)
    }

    private static func readDeviceName(on device: AudioObjectID) -> String? {
        guard device != kAudioObjectUnknown else { return nil }
        var address = AudioObjectPropertyAddress.deviceName
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &name) == noErr else { return nil }
        return name?.takeRetainedValue() as String?
    }

    private static func readProperty<T: BitwiseCopyable>(
        _ address: AudioObjectPropertyAddress,
        on objectID: AudioObjectID,
        initial: T
    ) -> T? {
        guard objectID != kAudioObjectUnknown else { return nil }
        var mutableAddress = address
        guard AudioObjectHasProperty(objectID, &mutableAddress) else { return nil }
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutableBytes(of: &value) { buffer in
            AudioObjectGetPropertyData(objectID, &mutableAddress, 0, nil, &size, buffer.baseAddress!)
        }
        return status == noErr ? value : nil
    }

    private static func setProperty<T: BitwiseCopyable>(
        _ value: T,
        for address: AudioObjectPropertyAddress,
        on objectID: AudioObjectID
    ) -> Bool {
        var mutableAddress = address
        var mutableValue = value
        let size = UInt32(MemoryLayout<T>.size)
        return withUnsafeBytes(of: &mutableValue) { buffer in
            AudioObjectSetPropertyData(objectID, &mutableAddress, 0, nil, size, buffer.baseAddress!) == noErr
        }
    }
}

extension AudioObjectPropertyAddress {
    fileprivate init(
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    fileprivate static let defaultOutputDevice = Self(selector: kAudioHardwarePropertyDefaultOutputDevice)
    fileprivate static let serviceRestarted = Self(selector: kAudioHardwarePropertyServiceRestarted)
    fileprivate static let virtualMainVolume = Self(
        selector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        scope: kAudioDevicePropertyScopeOutput
    )
    fileprivate static let mute = Self(selector: kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeOutput)
    fileprivate static let deviceName = Self(selector: kAudioObjectPropertyName)
}
