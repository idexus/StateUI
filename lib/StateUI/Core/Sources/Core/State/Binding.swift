// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// `Binding`: a state borrowed from whoever owns it - whole, or one part of it. A
// write through it reaches the owner and asks the readers for a render.
// Design: docs/design/core/state.md#bindings

/// A state a view borrows from whoever owns it.
///
///     struct ResetRow: View {
///         @Binding var counter: Int
///
///         var body: some View {
///             Button("Reset") { counter = 0 }
///         }
///     }
///
///     ResetRow(counter: $counter)
///
/// A write through it reaches the owner. It is the state itself: the host
/// carries it, so a control shows it with no view rebuilt, and it has a
/// channel while something consumes it. A model lent this way may be
/// edited or replaced; to hand over less, hand over the value or the object
/// instead. One property or element
/// of it - `$profile.name`, `$hops[2]` - is a binding too, to that part
/// alone: `TextField($profile.name)` edits the name and leaves the rest of
/// the record as it stands. A class of `@State` properties is lent the same
/// way: `@Binding var basket: Basket`, with `basket.$note` the note's own
/// state.
@propertyWrapper
@dynamicMemberLookup
@MainActor
public struct Binding<Value> {
    // Two closures: reading and writing is all a binding asks of what it borrows.
    private let read: () -> Value
    private let write: (Value) -> Void

    /// What the binding lends: a box's state as the box holds it now - so a binding made before the box adopted
    /// the state it had lends that one - a storage no box holds, or one part of another state.
    private enum Lending {
        case box(State<Value>)
        case storage(State<Value>.Storage)
        case part(LentPart<Value>)
    }

    private let lending: Lending

    /// The borrowed state's storage - how two spellings of one state recognize
    /// each other, and what the host's image, the channel and an engine hang off.
    /// A part's is its source, found by the owner and the road each time.
    /// Design: docs/design/core/state.md#bindings
    var storage: State<Value>.Storage {
        switch lending {
        case .box(let box): box.storage
        case .storage(let storage): storage
        case .part(let part): part.source
        }
    }

    /// The storage this lends as it stands when asked - what a conversion keeps of its source: the storage the
    /// binding was made from, held, which answers the one it was given up for at an adoption while that stands,
    /// whether or not the box the binding was made from still does.
    /// Design: docs/design/core/state.md#storage-and-box
    var reach: () -> State<Value>.Storage? {
        if case .part(let part) = lending { return part.sourceReach }

        return { [storage] in storage.standsFor }
    }

    /// The same, of no type.
    var anyReach: () -> (any AnyStateStorage)? {
        let reach = reach
        return { reach() }
    }

    /// Where a post to this waits for its job - the borrowed state's, shared by every
    /// binding to it and to its parts.
    /// Design: docs/design/core/state.md#posting
    nonisolated let mailroom: Mailroom

    /// Which part of the state it lends, which a post through it waits under; nil for the whole.
    nonisolated let lent: PartPath?

    /// A binding to state somebody else owns. `$counter` is the ordinary way to
    /// get one.
    public init(_ state: State<Value>) {
        read = { state.wrappedValue }
        write = { state.wrappedValue = $0 }
        lending = .box(state)
        mailroom = state.storage.mailroom
        lent = nil
    }

    /// A binding over a storage no box holds - a conversion's derived side: a read
    /// works the value out from its sources, a write lands as a control's report.
    init(over storage: State<Value>.Storage) {
        // Held here: the storage knows its conversion weakly.
        let conversion = storage.conversion

        read = {
            // A chain is read from its first sources, each conversion worked out over the one before it.
            for link in conversion?.chain ?? [] {
                for source in link.sources where Renderer.shared.stateRead(source) {
                    source.readAtBuild = true
                }

                link.refresh(asking: false)
            }

            if Renderer.shared.stateRead(storage) { storage.readAtBuild = true }

            return storage.value
        }
        write = {
            guard storage.admitsWrite($0), storage.writtenBack($0, by: conversion) else { return }

            storage.askForRender()
        }
        lending = .storage(storage)
        mailroom = storage.mailroom
        lent = nil
    }

    /// A binding to one part of a state, whose posts wait with the state's.
    private init(_ part: LentPart<Value>, mailroom: Mailroom) {
        read = { part.read() }
        write = { part.write($0) }
        lending = .part(part)
        self.mailroom = mailroom
        lent = part.path
    }

    /// The value this borrows. Writing goes straight to the owner, and asks
    /// the owner's readers for a render as any other write does.
    public var wrappedValue: Value {
        get { read() }

        // Nonmutating: what changes is what the owner holds.
        nonmutating set { write(newValue) }
    }

    /// So a borrowed value can be lent on again, unchanged.
    public var projectedValue: Binding<Value> { self }

    /// A binding handed on as it is - which is what lets a closure handed one
    /// name its parameter `$level`, and read the value as `level`.
    ///
    /// - Parameter projectedValue: the binding.
    public init(projectedValue: Binding<Value>) {
        self = projectedValue
    }

    /// The owner's lane this binding is, where it is a field that is one of its owner's axes.
    func ownedAxis() -> StateAxis? where Value == Double {
        if case .part(let part) = lending { return part.axis }

        return nil
    }

    /// The storage behind what this lends as it stands, where there is one: the state's own, or a part's source
    /// something made already. Asking makes none and hears nothing.
    var standingSource: State<Value>.Storage? {
        switch lending {
        case .box(let box): box.storage
        case .storage(let storage): storage
        case .part(let part): part.standingSource
        }
    }

    /// This binding as what its parts are reached from: the part it is, or the whole state.
    private var whole: LentPart<Value> {
        if case .part(let part) = lending { return part }

        let derived = storage.conversion != nil
        // Asked through the binding as it stands, so a part made before adoption reaches the adopted whole.
        return LentPart(
            whole: LentWhole(owner: { [self] in storage }, reach: anyReach, record: { [read] in _ = read() },
                             derived: derived),
            road: WholeRoad(speaker: derived ? .nothing : .owner))
    }

    /// One property of the state - `$profile.name` - as a binding of its own.
    ///
    ///     TextField($profile.name)
    ///     $profile.name.wrappedValue = "Ada"
    ///
    /// A write reads the record as it stands, writes the property and puts
    /// the record back, once; the owner's other properties stand. A build
    /// that reads it is rebuilt when this property changes and not when
    /// another does. A model takes the subscript below.
    ///
    /// A binding's own members come first: a property named `post`,
    /// `convert`, `motionChannel` or `wrappedValue` is reached by its key
    /// path, `$feed[dynamicMember: \.post]`.
    public subscript<Subject>(
        dynamicMember keyPath: WritableKeyPath<Value, Subject> & Sendable
    ) -> Binding<Subject> {
        Binding<Subject>(whole.property(keyPath), mailroom: mailroom)
    }

    /// One property of a model, through the model - `$basket.note`.
    ///
    /// The write goes straight to the object, and nothing is put back. An
    /// `@Observable` object says when the property changes, and a control
    /// handed this shows it; a plain object says nothing, so the control shows
    /// the value as built - the property's own state, `basket.$note`, is one
    /// the host carries.
    public subscript<Subject>(
        dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject> & Sendable
    ) -> Binding<Subject> {
        Binding<Subject>(whole.property(keyPath), mailroom: mailroom)
    }
}

extension Binding where Value: MutableCollection, Value.Index: Hashable & Sendable {
    /// One element of the state - `$hops[2]` - as a binding of its own, to
    /// that position.
    ///
    ///     Toggle($done[2])
    ///     $hops[2].wrappedValue = 0.5
    ///
    /// The collection is read, the element written, and the collection put
    /// back. Once the collection no longer has the position, a write is
    /// dropped and a read answers the element as it stood last.
    ///
    /// - Parameter index: which element, in the collection's own index space.
    public subscript(index: Value.Index) -> Binding<Value.Element> {
        Binding<Value.Element>(whole.element(index), mailroom: mailroom)
    }
}

extension Binding {
    /// The value as it stands, without recording a read - what the machinery of a
    /// write reads.
    /// Design: docs/design/core/state.md#reading-without-recording
    var standing: Value {
        if case .part(let part) = lending { return part.standing }

        return storage.value
    }

    /// The storage an engine follows - the borrowed state's own.
    var followed: any EngineWatch { storage }

    /// Whether what it lends still stands - false for an element a list no longer has.
    func reaches() -> Bool {
        if case .part(let part) = lending { return part.reaches() }

        return true
    }

    /// Publishes an edit at the owner of the record, following the original road for a borrowed part.
    func put(_ newValue: Value, origin: WriteOrigin) -> Bool {
        if case .part(let part) = lending { return part.write(newValue, origin: origin) }
        return storage.take(newValue, as: .written(origin))
    }

    /// Takes the value the user chose among those a control offers, and answers whether it landed. It is a destination, as the
    /// application's write is - what the state drives travels there - where a value a hand moves stands at once; a value
    /// worked out from others goes back to them as the user's.
    /// Design: docs/design/views/bindings.md#a-value-chosen
    func choose(_ value: Value) -> Bool {
        let worked = if case .part(let part) = lending { part.whole.derived } else { storage.conversion != nil }
        return put(value, origin: worked ? .user : .program)
    }
}

extension Binding where Value: CarriedValue {
    /// The image the host carries the borrowed state on as it stands, made the first
    /// time anything asks and kept for good - what a discrete driven modifier and a
    /// feed take from `$state`; a modifier the host animates takes the channel's
    /// image (`channelImage()`), which this one stands beside.
    var image: CarriedImage? { storage.carry() }
}

extension Binding where Value: CarriedValue {
    /// The number the host quotes the borrowed state by, or nothing.
    var number: Int32? { image.map { Renderer.shared.number(for: $0) } }
}

// MARK: - A write that lands

extension Binding {
    /// Writes a report - a value the platform measured or the user moved - so it
    /// lands where it is: value, destination and a still speed together. Admitted
    /// and kept as any write is.
    /// Design: docs/design/core/state.md#a-write-that-lands
    func land(_ value: Value) {
        guard storage.admits(value), storage.writtenBack(value, by: storage.conversion) else { return }

        storage.snap(value)
        storage.askForRender()
    }
}

extension Binding: PostTarget {}

extension Binding {
    /// Which field this binding lends, whoever lends it: asked as it stands now, so a state that came to hold
    /// another model answers that model's.
    var field: FieldIdentity {
        if case .part(let part) = lending { return part.road.field(in: part.whole.owner()) }

        return FieldIdentity(holder: ObjectIdentifier(storage), way: [])
    }

    /// The law `motion` for what this binding lends, as a view declares it: keyed by the owner and the part,
    /// so declaring it makes no source and opens no channel.
    func law(_ law: MotionLaw) -> MotionDeclarations.Declaration {
        let (lender, lent) = lends
        return MotionDeclarations.Declaration(
            key: MotionDeclarations.Key(state: ObjectIdentifier(lender), part: lent?.base as? PartIdentity),
            mover: .law(law), owner: lender as? any AnyStateStorage)
    }
}

extension Binding: BorrowedState {
    var lends: (lender: AnyObject, lent: AnyHashable?) {
        if case .part(let part) = lending { return (part.whole.owner(), AnyHashable(part.road.identity)) }

        return (storage, nil)
    }
}
