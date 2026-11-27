import Foundation
import SwiftUI

/// A message sent to the running bar from the command line.
///
/// Send one with the `trigger` subcommand of the bar's executable. Each `key=value` argument, and each environment
/// variable named with `--env`, becomes a value:
///
/// ```sh
/// mybar trigger workspace-change AEROSPACE_FOCUSED_WORKSPACE=3
/// # The same, taking the value from the environment variable of that name:
/// mybar trigger workspace-change --env AEROSPACE_FOCUSED_WORKSPACE
/// ```
///
/// Environment variables that are not set are left out. A trigger that no mounted content handles is ignored, and the
/// command still succeeds, as with an event nobody subscribes to.
public nonisolated struct Trigger: Equatable, Sendable {
    /// The name passed to the `trigger` subcommand.
    public let name: String

    /// The key-value pairs passed with the trigger.
    public let values: [String: String]

    /// Creates a trigger with the given name and optional key-value pairs.
    public init(name: String, values: [String: String] = [:]) {
        self.name = name
        self.values = values
    }

    /// Returns the value associated with `key`, or `nil` if it wasn't provided.
    public subscript(key: String) -> String? {
        values[key]
    }
}

extension BarContent {
    /// Performs `action` when this content is clicked.
    ///
    /// The entire box—including transparent areas such as padding and ``Gap``—responds to clicks.
    public func onClick(perform action: @escaping @MainActor () -> Void) -> some BarContent {
        ModifiedBarContent(base: self, modifier: ClickModifier(action: action))
    }

    /// Performs `action` when the running bar receives a ``Trigger`` named `name` while this content is mounted.
    ///
    /// The handler stays registered even when this content renders no items (such as an ``HBox`` around an empty
    /// ``ForEach``). If multiple handlers are registered for the same name, all of them are called.
    public func onTrigger(_ name: String, perform action: @escaping @MainActor (Trigger) -> Void) -> some BarContent {
        ModifiedBarContent(base: self, modifier: TriggerModifier(name: name, action: action))
    }
}

extension PopupContent {
    /// Performs `action` when this content is clicked.
    ///
    /// The entire box—including transparent areas such as padding and ``Gap``—responds to clicks.
    public func onClick(perform action: @escaping @MainActor () -> Void) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: ClickModifier(action: action))
    }

    /// Performs `action` when the running bar receives a ``Trigger`` named `name` while this content is mounted.
    ///
    /// The handler stays registered even when this content renders no items (such as a ``VBox`` around an empty
    /// ``ForEach``). If multiple handlers are registered for the same name, all of them are called.
    public func onTrigger(_ name: String, perform action: @escaping @MainActor (Trigger) -> Void) -> some PopupContent {
        ModifiedPopupContent(base: self, modifier: TriggerModifier(name: name, action: action))
    }
}

extension BarLayout {
    /// Performs `action` when the running bar receives a ``Trigger`` named `name` while this layout is present.
    ///
    /// If multiple handlers are registered for the same name, all of them are called.
    public func onTrigger(_ name: String, perform action: @escaping @MainActor (Trigger) -> Void) -> some BarLayout {
        TriggerBarLayout(base: self, name: name, action: action)
    }
}

extension BarScene {
    /// Performs `action` when the running bar receives a ``Trigger`` named `name`.
    ///
    /// If multiple handlers are registered for the same name, all of them are called.
    ///
    /// ```swift
    /// Bar { ... }
    ///     .onTrigger("workspace-change") { trigger in
    ///         workspace.focused = trigger["AEROSPACE_FOCUSED_WORKSPACE"]
    ///     }
    /// ```
    public func onTrigger(_ name: String, perform action: @escaping @MainActor (Trigger) -> Void) -> some BarScene {
        ModifiedBarScene(base: self, modifier: TriggerModifier(name: name, action: action))
    }
}
