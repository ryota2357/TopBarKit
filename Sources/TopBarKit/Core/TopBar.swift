import SwiftUI

/// The entry point of a program that shows a ``Bar``.
///
/// Mark the conforming type with `@main` to make it the program's entry point:
///
/// ```swift
/// @main
/// struct MyBar: TopBar {
///     var body: some BarScene {
///         Bar {
///             Region(.left) { Item("Hello") }
///             Region(.right) { Item(symbol: "clock") }
///         }
///         .height(40)
///     }
/// }
/// ```
public protocol TopBar: DynamicProperty {
    associatedtype Body: BarScene

    /// The version of this bar, printed by `--version` alongside the TopBarKit version (default `nil`).
    static var version: String? { get }

    /// Creates an instance of the bar.
    init()

    /// The bar to show.
    ///
    /// `@State` and observable values read here redraw the whole bar when they change. Keep frequently changing state
    /// inside a smaller ``BarContent`` instead.
    var body: Body { get }
}

extension TopBar {
    public static var version: String? { nil }

    /// Runs the command given by the command-line arguments.
    ///
    /// Without arguments, shows the bar and runs until the process is terminated. If the bar is already running, the
    /// running one quits first, so running a rebuilt executable reloads it. With a subcommand such as `trigger` or
    /// `quit`, sends a message to the running bar; run with `--help` for details.
    public static func main() {
        runMain(Self.self)
    }
}
