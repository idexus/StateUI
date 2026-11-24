// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A part's source: the state a control, a conversion, an engine or a reading build takes for one part of another
// state. The owner's record is the one truth; the source is its picture of the part, kept by whoever uses it.
// Design: docs/design/core/state.md#a-parts-source

/// A part's source as its owner knows it, whatever the part's type.
@MainActor
protocol FollowingPart: AnyObject {
    /// Whether the source still stands.
    var isLive: Bool { get }

    /// Takes what `owner` now holds of the part.
    func follow(_ owner: any AnyStateStorage, landing: Bool)
}

/// One part's source: the storage its users hold, and the road its value comes by.
@MainActor
final class PartSource<Value>: FollowingPart {
    /// The source's storage, held by the elements that use it - or here, where it was made outside every build.
    private(set) weak var storage: State<Value>.Storage?
    private var held: State<Value>.Storage?

    private let road: PartRoad<Value>

    /// Whether two values of the part are one, where the part can be compared.
    private let same: ((Value, Value) -> Bool)?

    /// Up while the owner lays its value on the source: that value is the owner's already.
    private let laying = Laying()

    var isLive: Bool { storage != nil }

    init(of road: PartRoad<Value>, in owner: any AnyStateStorage) {
        self.road = road
        same = Self.comparison()

        let made = State<Value>(making: { road.get(owner) ?? road.gone() }).storage
        let name = owner.origin ?? "a state"

        // Worked out at once, so nothing it keeps holds its owner.
        _ = made.value
        made.origin = "\(name)\(road.identity)"
        storage = made
        if !DerivationScope.hold(made) { held = made }

        guard road.follows else { return }

        // Every other road a value comes in by ends at the owner: its word on the whole record, and one write.
        made.refuses = { [weak owner] value in owner.flatMap { road.refusal(of: value, in: $0) } }
        made.keep = { [weak owner, laying] value in
            guard !laying.now, let owner else { return }

            _ = road.put(value, into: owner, as: .taken)
        }
        made.partOf = PartTie(owner: owner, road: road)
    }

    /// The storage, handed to the element being built to hold.
    func handed() -> State<Value>.Storage? {
        guard let storage else { return nil }

        DerivationScope.hold(storage)
        return storage
    }

    func follow(_ owner: any AnyStateStorage, landing: Bool) {
        guard road.follows else { return }

        show(owner, landing: landing)
    }

    /// Lays what `owner` holds of the part on the source where it differs - all a part that follows nothing is
    /// ever shown by, as a build hands it on again.
    func show(_ owner: any AnyStateStorage, landing: Bool) {
        guard let storage, let now = road.get(owner) else { return }
        if let same, same(storage.value, now) { return }

        lay(now, on: storage, landing: landing)
    }

    /// The part was written by name: where the owner's record did not change the write is the part's all the
    /// same, and what follows it wakes.
    func written(since stamp: Int?) {
        guard let storage, storage.stamp == stamp else { return }

        lay(storage.value, on: storage, landing: false)
    }

    private func lay(_ value: Value, on storage: State<Value>.Storage, landing: Bool) {
        laying.now = true
        defer { laying.now = false }

        if landing { storage.snap(value) } else { storage.write(value) }
        storage.askForRender()
    }

    /// How two values of the part compare, or nil where its type does not say.
    private static func comparison() -> ((Value, Value) -> Bool)? {
        guard let comparable = Value.self as? any Equatable.Type else { return nil }

        func opened<Compared: Equatable>(_: Compared.Type) -> (Value, Value) -> Bool {
            { ($0 as? Compared) == ($1 as? Compared) }
        }
        return opened(comparable)
    }
}

/// Whether an owner is laying its value on a part's source now.
@MainActor
private final class Laying {
    var now = false
}

/// What makes a storage one part of another state: the owner, known weakly, and the road into it.
@MainActor
struct PartTie<Value> {
    private(set) weak var owner: (any AnyStateStorage)?
    let road: PartRoad<Value>

    init(owner: any AnyStateStorage, road: PartRoad<Value>) {
        self.owner = owner
        self.road = road
    }
}
