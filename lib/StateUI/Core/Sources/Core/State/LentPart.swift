// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// One part of a state as a binding lends it: whose it is, and the road to it. A read, a write and a post go through
// the owner; what a host carries, an engine follows or a build reads is the part's source.
// Design: docs/design/core/state.md#parts-of-a-state

/// The state a part belongs to, as the binding its road starts from lends it.
@MainActor
final class LentWhole {
    /// The owner's storage as its binding lends it now - after an adoption, the adopted one.
    let owner: () -> any AnyStateStorage

    /// The same as a conversion keeps it: none once the state is gone.
    let reach: () -> (any AnyStateStorage)?

    /// Reads the owner as an application does, which a part that follows nothing records in place of its own read.
    let record: () -> Void

    /// Whether the owner is a conversion's result, which no part of follows.
    let derived: Bool

    init(
        owner: @escaping () -> any AnyStateStorage,
        reach: @escaping () -> (any AnyStateStorage)?,
        record: @escaping () -> Void,
        derived: Bool
    ) {
        self.owner = owner
        self.reach = reach
        self.record = record
        self.derived = derived
    }
}

/// One part of a state as a binding lends it.
@MainActor
struct LentPart<Value> {
    let whole: LentWhole
    let road: PartRoad<Value>

    /// Which part it is; a road from a state always reaches one.
    nonisolated var path: PartPath? { road.path }

    /// The value as it stands, without recording a read: the part as the owner holds it, or as it stood last once
    /// its element is gone.
    var standing: Value {
        road.get(whole.owner()) ?? road.gone()
    }

    /// Whether the owner still has what this reaches.
    func reaches() -> Bool {
        road.get(whole.owner()) != nil
    }

    /// The value as an application reads it: while a build records, the reader is the part's own.
    /// Design: docs/design/core/invalidation.md#a-part-read
    func read() -> Value {
        let owner = whole.owner()

        if road.speaker == .nothing {
            whole.record()
        } else if ReadScope.isOpen {
            source(in: owner).noteRead()
        }
        #if DEBUG
        // A handler's write built on a value gone is told by what it read of the owner.
        if road.speaker == .owner { HandlerRun.noteRead(of: owner) }
        #endif
        return road.get(owner) ?? road.gone()
    }

    /// The program's write: through the owner, the part's own source hearing a write that names it even where the
    /// owner's record did not change.
    @discardableResult
    func write(_ value: Value, origin: WriteOrigin = .program) -> Bool {
        let owner = whole.owner()

        // A conversion's result is worked out of its sources as they stand, a read recorded nowhere: the part is laid
        // in that. Design: docs/design/core/state.md#reading-without-recording
        if whole.derived { _ = ReadScope.collect(whole.record) }
        guard road.get(owner) != nil else {
            complain("A write through a part of a state to an element its collection no longer has - "
                + "the list shrank under it - was dropped. Hand the element's identity rather than its index.",
                code: .elementGone)
            return false
        }

        // Past an object no state's own write stands guard: a superseded run's write is refused here, and one
        // from a conversion's arithmetic, which may be worked out again.
        if road.speaker != .owner {
            let name = "\(owner.authorName ?? "a state")\(road.identity)"

            guard !ConversionScope.running else {
                complain("`\(name)` was written inside a conversion's arithmetic, which reads its sources "
                    + "and writes nothing; the write is refused.")
                return false
            }
            if FrameArithmetic.running == .canvas {
                complain("A canvas drawing cannot write state. Change the state in an event handler.", code: .stateWriteRefused)
                return false
            }
            guard HandlerRun.admitsWrite(of: name) else { return false }
        }

        let named = owner.madeParts?.known(Value.self, at: road.identity)
        let stamp = named?.storage?.stamp

        guard road.put(value, into: owner, as: .written(origin)) else { return false }

        named?.written(since: stamp, in: owner, landing: origin == .user)
        return true
    }

    /// The part's source in the owner as it stands: the state a control, a conversion or an engine takes.
    var source: State<Value>.Storage {
        source(in: whole.owner())
    }

    /// The part's source where something made one already and it still stands; asking makes none.
    var standingSource: State<Value>.Storage? {
        whole.owner().madeParts?.known(Value.self, at: road.identity)?.storage
    }

    /// The source as a conversion keeps it: found again each time it is asked, in the owner as it stands then, and
    /// held between.
    /// It keeps the road and the owner's reach alone: nothing of the binding it was asked of, whose box an
    /// adoption hands another state.
    var sourceReach: () -> State<Value>.Storage? {
        let held = HeldSource<Value>()

        if road.speaker == .nothing { silent() }
        return { [reach = whole.reach, road] in
            held.source = reach().map { $0.parts.source(of: road, in: $0) }
            return held.source
        }
    }

    private func source(in owner: any AnyStateStorage) -> State<Value>.Storage {
        if road.speaker == .nothing { silent() }
        return owner.parts.source(of: road, in: owner)
    }

    /// Says, once, that a part past an object or of a converted state was handed to something that needs to hear
    /// it change.
    private func silent() {
        let part = "`$state\(road.identity)`"

        complain(whole.derived
            ? "\(part) is a part of a converted state and was handed to a control, a conversion or an engine: it "
                + "shows the value as built and nothing is written back. Convert the state to the part instead."
            : "\(part) reaches a property of an object and was handed to a control, a conversion or an engine. "
                + "Nothing says when the property changes: it shows the value as built and nothing is written "
                + "back. Hand the property's own state - `model.$name`, declared `@State` - or its value, or "
                + "make the class `@Observable`.")
    }
}

/// The source a conversion's reach found last.
@MainActor
private final class HeldSource<Value> {
    var source: State<Value>.Storage?
}

extension LentPart where Value == Double {
    /// The owner's number this part is, where the owner is a state of several numbers the host animates: its lane
    /// where it is one of the owner's axes, and no lane where the axes do not name it. Nil for a part of any other
    /// state, of a conversion's result, or reached past an element.
    /// Design: docs/design/core/state.md#a-field-that-is-an-axis
    var axis: StateAxis? {
        guard !whole.derived, let keyPath = road.identity.properties, let owner = whole.owner() as? any AxisOwner
        else { return nil }

        return StateAxis(
            state: ObjectIdentifier(owner), consumed: owner.axisConsumed, keyPath: keyPath,
            lane: owner.lane(of: keyPath), owner: owner)
    }
}

extension LentPart {
    /// One property of the part.
    func property<Subject>(_ keyPath: WritableKeyPath<Value, Subject> & Sendable) -> LentPart<Subject> {
        // A key path handed as a value's may be an object's all the same.
        if let object = keyPath as? ReferenceWritableKeyPath<Value, Subject> {
            return LentPart<Subject>(whole: whole, road: ObjectRoad(object, written: keyPath, of: road))
        }
        return LentPart<Subject>(whole: whole, road: PropertyRoad(keyPath, of: road))
    }

    /// One property of the object the part is.
    func property<Subject>(_ keyPath: ReferenceWritableKeyPath<Value, Subject> & Sendable) -> LentPart<Subject> {
        LentPart<Subject>(whole: whole, road: ObjectRoad(keyPath, written: keyPath, of: road))
    }
}

extension LentPart where Value: MutableCollection, Value.Index: Hashable & Sendable {
    /// One element of the part.
    func element(_ index: Value.Index) -> LentPart<Value.Element> {
        let all = road.get(whole.owner())
        let standing = all.flatMap { $0.indices.contains(index) ? $0[index] : nil }

        return LentPart<Value.Element>(whole: whole, road: ElementRoad(index, of: road, standing: standing))
    }
}
