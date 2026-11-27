import AppKit

/// A Space of this process's own, shown above the user's Spaces, that stays in place when the user switches between
/// them.
///
/// Windows moved into it don't slide with a Space switch and are also shown on full-screen Spaces. Keep this instance
/// alive while any window moved into it is shown; deallocating it destroys the Space. One is enough for all windows of
/// a process.
package final class StickySpace {
    package nonisolated enum CreationError: Error, Equatable, Sendable {
        case missingFunction(name: String)
        case refused
    }

    // Resolves the SkyLight symbols without touching WindowServer state.
    struct Functions {
        // The functions are undocumented, and only the connection ID is declared as a 32-bit `int` everywhere. Space
        // IDs are `int` in SketchyBar but `uint64_t` in yabai, and the other integers are declared only by SketchyBar.
        // So results are read as 32 bits and arguments are passed as 64 bits, which gives the same value whichever
        // width a function actually has, as long as the value fits in 32 bits. Unused results are declared `Void`,
        // because SketchyBar declares `SLSShowSpaces` as returning a `CGError` and yabai as returning nothing.
        fileprivate typealias MainConnectionID = @convention(c) () -> Int32
        fileprivate typealias SpaceCreate = @convention(c) (Int32, Int64, Int64) -> Int32
        fileprivate typealias SpaceSetAbsoluteLevel = @convention(c) (Int32, UInt64, Int64) -> Void
        fileprivate typealias ShowSpaces = @convention(c) (Int32, CFArray) -> Void
        fileprivate typealias HideSpaces = @convention(c) (Int32, CFArray) -> Void
        fileprivate typealias SpaceDestroy = @convention(c) (Int32, UInt64) -> Void
        fileprivate typealias SpaceAddWindowsAndRemoveFromSpaces =
            @convention(c) (Int32, UInt64, CFArray, Int64) -> Void

        fileprivate let mainConnectionID: MainConnectionID
        fileprivate let spaceCreate: SpaceCreate
        fileprivate let setAbsoluteLevel: SpaceSetAbsoluteLevel
        fileprivate let showSpaces: ShowSpaces
        fileprivate let addWindowsAndRemoveFromSpaces: SpaceAddWindowsAndRemoveFromSpaces
        // Teardown functions are optional so their absence doesn't prevent launch; WindowServer reclaims Spaces on
        // exit.
        fileprivate let hideSpaces: HideSpaces?
        fileprivate let spaceDestroy: SpaceDestroy?

        init() throws(CreationError) {
            func resolve<Function>(_ name: String, as type: Function.Type) throws(CreationError) -> Function {
                guard let function = SkyLight.unsafeFunction(name, as: type) else {
                    throw .missingFunction(name: name)
                }
                return function
            }
            mainConnectionID = try resolve("SLSMainConnectionID", as: MainConnectionID.self)
            spaceCreate = try resolve("SLSSpaceCreate", as: SpaceCreate.self)
            setAbsoluteLevel = try resolve("SLSSpaceSetAbsoluteLevel", as: SpaceSetAbsoluteLevel.self)
            showSpaces = try resolve("SLSShowSpaces", as: ShowSpaces.self)
            addWindowsAndRemoveFromSpaces = try resolve(
                "SLSSpaceAddWindowsAndRemoveFromSpaces",
                as: SpaceAddWindowsAndRemoveFromSpaces.self
            )
            hideSpaces = SkyLight.unsafeFunction("SLSHideSpaces", as: HideSpaces.self)
            spaceDestroy = SkyLight.unsafeFunction("SLSSpaceDestroy", as: SpaceDestroy.self)
        }
    }

    private let functions: Functions
    private let connection: Int32
    private let space: UInt64

    package init() throws(CreationError) {
        functions = try Functions()
        connection = functions.mainConnectionID()
        // The arguments of `SLSSpaceCreate` and the level are the ones SketchyBar passes; their meaning is unknown.
        let created = functions.spaceCreate(connection, 1, 0)
        guard created != 0 else { throw .refused }
        space = UInt64(UInt32(bitPattern: created))
        functions.setAbsoluteLevel(connection, space, 0)
        functions.showSpaces(connection, [NSNumber(value: space)] as CFArray)
    }

    isolated deinit {
        guard let spaceDestroy = functions.spaceDestroy else { return }
        functions.hideSpaces?(connection, [NSNumber(value: space)] as CFArray)
        spaceDestroy(connection, space)
    }

    /// Moves `window` into this Space, out of the Spaces it was in.
    ///
    /// - Precondition: `window` must be visible on screen.
    package func add(_ window: NSWindow) {
        precondition(
            window.isVisible && window.windowNumber > 0,
            "only a window on screen can be moved into a sticky space"
        )
        let windows = [NSNumber(value: UInt32(window.windowNumber))] as CFArray
        // The mask SketchyBar passes; its bits are unknown.
        functions.addWindowsAndRemoveFromSpaces(connection, space, windows, 0x7)
    }
}
