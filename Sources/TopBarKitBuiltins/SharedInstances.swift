// Weakly holds a single live instance so callers share it until the last caller releases it.
struct SharedInstance<Instance: AnyObject> {
    private weak var current: Instance?

    mutating func getOrCreate(_ create: () -> Instance) -> Instance {
        if let current {
            return current
        }
        let instance = create()
        current = instance
        return instance
    }
}

// Weakly caches one live instance per key, pruning released entries on miss.
struct SharedInstances<Key: Hashable, Instance: AnyObject> {
    private struct WeakReference {
        weak var instance: Instance?
    }

    private var references: [Key: WeakReference] = [:]

    mutating func getOrCreate(for key: Key, _ create: () -> Instance) -> Instance {
        if let existing = references[key]?.instance {
            return existing
        }
        references = references.filter { $0.value.instance != nil }
        let instance = create()
        references[key] = WeakReference(instance: instance)
        return instance
    }
}
