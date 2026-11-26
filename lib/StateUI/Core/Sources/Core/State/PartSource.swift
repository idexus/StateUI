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

    /// Takes what `owner` now holds of the part, its record written.
    func follow(_ owner: any AnyStateStorage, landing: Bool, in parts: Parts)

    /// Takes what the part's model holds now, the model having said the part changes, and hears it again.
    func heard(_ owner: any AnyStateStorage, in parts: Parts)

    /// Puts what travels of the part where it is bound, standing still - its laws came to disagree.
    func landWhereBound()
}

/// One part's source: the storage its users hold, and the road its value comes by.
@MainActor
final class PartSource<Value>: FollowingPart {
    func landWhereBound() {
        storage?.hostLand?(nil)
    }

    /// The source's storage, held by the elements that use it - or here, where it was made outside every build.
    private(set) weak var storage: State<Value>.Storage?
    private var held: State<Value>.Storage?

    private let road: PartRoad<Value>

    /// Whether two values of the part are one, where the part can be compared.
    private let same: ((Value, Value) -> Bool)?

    /// Up while the owner lays its value on the source: that value is the owner's already.
    private let laying = Laying()

    /// The object the part was last read from, where its road passes one: another is another model.
    /// Design: docs/design/core/state.md#an-observable-model
    private weak var model: AnyObject?

    /// Whether the owner had nothing where the road leads as it was last asked: a position its collection lost.
    private var lost = false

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
        model = road.model(in: owner)
        if !DerivationScope.hold(made) { held = made }

        guard road.hearing != .nothing else { return }

        // Every other road a value comes in by ends at the owner: its word on the whole record, and one write.
        made.refuses = { [weak owner] value in owner.flatMap { road.refusal(of: value, in: $0) } }
        made.keep = { [weak owner, laying, weak self] value in
            guard !laying.now, let owner else { return }

            _ = road.put(value, into: owner, as: .taken)
            // An object's setter may take another value than it was handed: the source is sent to what it took.
            if road.hearing == .object { self?.catchUp(owner, landing: false) }
        }
        made.partOf = PartTie(owner: owner, road: road)
    }

    /// The storage, handed to the element being built to hold.
    func handed() -> State<Value>.Storage? {
        guard let storage else { return nil }

        DerivationScope.hold(storage)
        return storage
    }

    func follow(_ owner: any AnyStateStorage, landing: Bool, in parts: Parts) {
        switch road.hearing {
        case .owner:
            show(owner, landing: landing)
        case .object:
            // The record may hold another object now: its part is heard from here on.
            if catchUp(owner, landing: landing) { parts.hear(road, in: owner) }
        case .nothing:
            break
        }
    }

    func heard(_ owner: any AnyStateStorage, in parts: Parts) {
        guard isLive else { return }

        catchUp(owner, landing: false)
        parts.hear(road, in: owner)
    }

    /// Takes what the part's model holds now, where it differs - and, where the model is another object than the
    /// one read last, at once and still whatever it holds: a new model begins where it stands. Answers whether
    /// the model is another.
    /// Design: docs/design/core/state.md#an-observable-model
    @discardableResult
    func catchUp(_ owner: any AnyStateStorage, landing: Bool) -> Bool {
        let standing = road.model(in: owner)
        let another = standing !== model

        model = standing
        // What was moving or held was the model before's: whoever waits on it hears `.detached`, and the host
        // lets go of it.
        if another { storage?.renewImages() }
        show(owner, landing: landing || another, always: another)
        return another
    }

    /// Lays what `owner` holds of the part on the source where it differs - or whatever it holds, where `always`
    /// says - all a part that follows nothing is ever shown by, as a build hands it on again.
    func show(_ owner: any AnyStateStorage, landing: Bool, always: Bool = false) {
        guard let storage else { return }
        guard let now = road.get(owner) else {
            // What moved there went with the position, and what comes to stand there is another's.
            if !lost { storage.image?.endGeneration() }
            lost = true
            return
        }
        let back = lost
        lost = false
        if !always, !back, let same, same(storage.value, now) { return }

        lay(now, on: storage, landing: landing || back)
    }

    /// The part was written by name: where the write changed nothing of it, the write is the part's all the
    /// same, and what follows it wakes.
    func written(since stamp: Int?, in owner: any AnyStateStorage) {
        // An object's record is no owner's to follow: the source takes what the setter left.
        if road.hearing == .object { catchUp(owner, landing: false) }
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
        guard let comparable = equatable(Value.self) else { return nil }

        func opened<Compared: Equatable>(_: Compared.Type) -> (Value, Value) -> Bool {
            { ($0 as? Compared) == ($1 as? Compared) }
        }
        return opened(comparable)
    }
}

/// `type` as one whose values compare, asked at run time: asked of a type the optimizer knows, the cast is
/// folded into the caller's specialization, which the Windows compiler does not survive.
/// Design: docs/design/core/state.md#a-parts-source
@inline(never)
private func equatable(_ type: Any.Type) -> (any Equatable.Type)? {
    type as? any Equatable.Type
}

extension State.Storage {
    /// Brings a part's source up with the model its road passes, where it passes one: a model exchanged since
    /// the source last asked is another's, and what stood for the one before stands for nothing.
    /// Design: docs/design/core/journeys.md#a-bindings-channel
    func catchUpWithItsModel() {
        guard let tie = partOf, tie.road.hearing == .object, let owner = tie.owner else { return }

        owner.madeParts?.known(Value.self, at: tie.road.identity)?.catchUp(owner, landing: false)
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
