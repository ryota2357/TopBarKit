import SwiftUI

struct TriggerBinding {
    let name: String
    let action: @MainActor (Trigger) -> Void
}

final class TriggerCenter {
    fileprivate final class Entry {
        let name: String
        var action: @MainActor (Trigger) -> Void
        var isActive = true

        init(name: String, action: @escaping @MainActor (Trigger) -> Void) {
            self.name = name
            self.action = action
        }
    }

    private var entries: [Entry] = []

    func subscribe(
        to name: String,
        action: @escaping @MainActor (Trigger) -> Void
    ) -> TriggerSubscription {
        let entry = Entry(name: name, action: action)
        entries.append(entry)
        return TriggerSubscription(center: self, entry: entry)
    }

    fileprivate func remove(_ entry: Entry) {
        entry.isActive = false
        entries.removeAll { $0 === entry }
    }

    func dispatch(_ trigger: Trigger) {
        // Iterates over a copy of `entries`, so an entry that a handler cancels is skipped through `isActive`.
        for entry in entries where entry.name == trigger.name && entry.isActive {
            entry.action(trigger)
        }
    }
}

final class TriggerSubscription {
    private weak var center: TriggerCenter?
    private var entry: TriggerCenter.Entry?

    var name: String? { entry?.name }

    fileprivate init(center: TriggerCenter, entry: TriggerCenter.Entry) {
        self.center = center
        self.entry = entry
    }

    func updateAction(_ action: @escaping @MainActor (Trigger) -> Void) {
        entry?.action = action
    }

    func cancel() {
        guard let entry else { return }
        self.entry = nil
        center?.remove(entry)
    }

    isolated deinit {
        cancel()
    }
}

extension EnvironmentValues {
    // OpenAppleMacros, which the Nix build uses, requires a default value even for optionals.
    @Entry var triggerCenter: TriggerCenter? = nil
}

struct TriggerModifier: ViewModifier {
    let name: String
    let action: @MainActor (Trigger) -> Void

    func body(content: Content) -> some View {
        content.modifier(TriggerListModifier(triggers: [TriggerBinding(name: name, action: action)]))
    }
}

// Uses `.background` so subscriptions stay mounted as long as the box exists, even when it contains no items (such as
// an `HBox` around an empty `ForEach`).
struct TriggerListModifier: ViewModifier {
    let triggers: [TriggerBinding]

    func body(content: Content) -> some View {
        content.background {
            TriggerAnchorView(triggers: triggers)
        }
    }
}

private struct TriggerAnchorView: View {
    let triggers: [TriggerBinding]

    @Environment(\.triggerCenter) private var triggerCenter
    @State private var subscriptions: [TriggerSubscription] = []

    var body: some View {
        let names = triggers.map(\.name)
        // Closures aren't `Equatable`, so refresh each active subscription's action in place during `body` evaluation
        // while `onAppear` / `onChange(of: names)` manage the subscriptions themselves.
        if subscriptions.count == triggers.count {
            for (subscription, binding) in zip(subscriptions, triggers) where subscription.name == binding.name {
                subscription.updateAction(binding.action)
            }
        }
        return Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                resubscribe()
            }
            .onChange(of: names) { _, _ in
                resubscribe()
            }
            .onDisappear {
                cancelAll()
            }
    }

    private func resubscribe() {
        cancelAll()
        guard let triggerCenter else { return }
        subscriptions = triggers.map { binding in
            triggerCenter.subscribe(to: binding.name, action: binding.action)
        }
    }

    private func cancelAll() {
        for subscription in subscriptions {
            subscription.cancel()
        }
        subscriptions = []
    }
}
