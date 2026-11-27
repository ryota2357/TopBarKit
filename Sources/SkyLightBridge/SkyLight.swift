import Darwin

// SkyLight functions are looked up at run time instead of linked. Linking a private framework needs unsafe linker
// flags, which SwiftPM restricts for packages used as dependencies, and runtime lookup lets a function missing on this
// OS be reported by name instead of failing the launch with a dyld error.
enum SkyLight {
    private static let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

    /// - Precondition: `type` must be the exact `@convention(c)` type of `name`; `dlsym` has no type information to
    ///   check it.
    static func unsafeFunction<Function>(_ name: String, as type: Function.Type) -> Function? {
        guard let handle, let address = dlsym(handle, name) else { return nil }
        return unsafeBitCast(address, to: type)
    }
}
