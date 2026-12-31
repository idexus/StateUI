// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A host's realization, contract by contract: how it makes each element's view,
// which members the view takes, and which events it raises.
// Design: docs/design/core/contracts.md#realizations

/// Every registration a host made: how it makes and updates the view of each
/// element it realizes, and what it realizes, contract by contract.
@MainActor
@_spi(Host) public final class Registry<View: AnyObject> {
    /// One registered contract.
    private struct Entry {
        /// Makes the element's view, its reports handed to the functions given
        /// - nil where the registration made something that is no `View`.
        let make: @MainActor (
            @escaping @MainActor (EventKey, [MemberValue]) -> Void,
            @escaping @MainActor (PropertyKey, EventKey?, MemberValue) -> Void, HostPatch?
        ) -> View?

        /// Puts the changed properties it takes on the view, each read through
        /// the functions given, and answers them.
        let apply: @MainActor (
            View, Set<PropertyKey>, @escaping @MainActor (PropertyKey) -> MemberValue?, @escaping @MainActor (PropertyKey) -> Bool, @escaping @MainActor (PropertyKey) -> MemberValue?
        ) -> Set<PropertyKey>

        /// Every member registered.
        let members: Set<HostRealizedMember>

        /// The contracts the element wears, itself first.
        let worn: [ObjectIdentifier]

        /// The children the view draws itself, by their node type, in registration order.
        let children: [(type: NodeType, apply: @MainActor (View, [HostChild]) -> Void)]
    }

    /// The registrations, by node type.
    private var entries: [NodeType: Entry] = [:]

    /// The node types an entry draws as its children, with no view of their own.
    private var drawn: Set<NodeType> = []

    /// What these registrations realize, worked out once after a registration: a host says it at each start.
    private var realized: HostRealization?

    /// The application's events these registrations raise - an element's own
    /// are its registration's.
    private var applicationEvents: Set<HostRealizedMember> = []

    /// What the host's shared element machinery realizes on every element
    /// wearing the member's contract, rather than one registration.
    private var everyElement: [(owner: any Contract.Type, member: String)] = []

    /// An empty registry.
    public init() {}

    /// Registers the realization of one element contract: how its view is made and -
    /// in `members` - which of its members the view takes and raises. A second
    /// registration of a contract replaces the first.
    ///
    /// - Parameters:
    ///   - contract: the element's contract.
    ///   - create: makes the view, once per element, handed the reports its events
    ///     and the user's values leave through.
    ///   - members: registers the members the view realizes.
    public func add<Realized: ElementContract, Made: AnyObject>(
        _ contract: Realized.Type,
        create: @escaping @MainActor (ControlReports<Realized>) -> Made,
        members: @MainActor (Registration<Realized, Made>) -> Void = { _ in }
    ) {
        register(contract, members: members) { send, carry, patch in
            let made = create(ControlReports(sending: send, reporting: carry, made: patch))

            guard let view = made as? View else {
                complain("\(Realized.name)'s registration made a \(type(of: made)), which is no "
                    + "\(View.self): no view stands for it.")
                return nil
            }

            return view
        }
    }

    /// Registers the realization of one element contract whose view the host makes:
    /// the registration takes its members and records what it realizes, and the host
    /// goes on making the view itself.
    ///
    /// For an element whose making needs host machinery no contract describes - a
    /// scroll view reports the user's changes as one transaction and asks the host
    /// for display frames, and neither is an event of its contract. `makeView`
    /// answers nothing for such a type; the host's own code stands. Everything else is
    /// a registration like any other.
    ///
    ///     registry.add(TrafficLightContract.self, madeByHost: TrafficLightView.self) { light in
    ///         light.property(TrafficLightContract.signal) { view, signal in
    ///             view.signal = signal ?? .stop
    ///         }
    ///     }
    ///
    /// - Parameters:
    ///   - contract: the element's contract.
    ///   - view: the class the host makes for it, which every applier takes.
    ///   - members: registers the members this registration realizes.
    public func add<Realized: ElementContract, Made: AnyObject>(
        _ contract: Realized.Type,
        madeByHost view: Made.Type,
        members: @MainActor (Registration<Realized, Made>) -> Void
    ) {
        register(contract, members: members) { _, _, _ in nil }
    }

    /// Says that a registration was handed a view of another class than it takes: nothing reaches that view.
    private static func unmade(_ contract: any ElementContract.Type, _ taken: AnyObject.Type, _ view: View) {
        complain("\(contract.name)'s registration takes a \(taken), and the host made a \(type(of: view)): "
            + "nothing was applied.")
    }

    /// One contract's registration, entered under its node type: `members` says
    /// what it realizes, and `make` makes its view - answering nil, silently,
    /// where the host makes that view instead.
    private func register<Realized: ElementContract, Made: AnyObject>(
        _ contract: Realized.Type,
        members: @MainActor (Registration<Realized, Made>) -> Void,
        making make: @escaping @MainActor (
            @escaping @MainActor (EventKey, [MemberValue]) -> Void, @escaping @MainActor (PropertyKey, EventKey?, MemberValue) -> Void, HostPatch?
        ) -> View?
    ) {
        let registration = Registration<Realized, Made>()

        members(registration)

        let appliers = registration.appliers
        // In name order, once: what changed is asked of them, with no names compared at each element.
        let ordered = appliers.sorted { $0.key.name < $1.key.name }
        let wholes = registration.wholes
        let children = registration.childAppliers.map { child in
            let apply: @MainActor (View, [HostChild]) -> Void = { view, kept in
                guard let made = view as? Made else { return Self.unmade(Realized.self, Made.self, view) }

                child.apply(made, kept)
            }
            return (type: child.type, apply: apply)
        }

        entries[Realized.nodeType] = Entry(
            make: make,
            apply: { view, changed, read, carried, heading in
                guard let made = view as? Made else {
                    Self.unmade(Realized.self, Made.self, view)
                    return []
                }

                var applied: Set<PropertyKey> = []

                if changed.count == 1, let key = changed.first {
                    if let apply = appliers[key] {
                        apply(made, read(key))
                        applied.insert(key)
                    }
                } else {
                    for (key, apply) in ordered where changed.contains(key) {
                        apply(made, read(key))
                        applied.insert(key)
                    }
                }

                let values = ElementValues<Realized>(
                    changed: changed, reading: read, carriedIn: carried, heading: heading)

                for whole in wholes where !whole.keys.isDisjoint(with: changed) {
                    whole.apply(made, values)
                    applied.formUnion(whole.keys.intersection(changed))
                }

                return applied
            },
            members: registration.members,
            worn: Realized.worn.map { ObjectIdentifier($0) },
            children: children)
        drawn = Set(entries.values.flatMap { $0.children.map(\.type) })
        realized = nil
    }

    /// A property the host's shared element machinery realizes on every
    /// element wearing its contract - a view's opacity, its margins, its
    /// visibility - rather than one registration. A tier's alone: an element's own member is its registration's.
    ///
    /// - Parameter member: the property, written with its contract.
    public func everyElementRealizes<Owner: Tier, Value>(
        _ member: ElementProperty<Owner, Value>
    ) {
        everyElement.append((owner: Owner.self, member: member.name))
        realized = nil
    }

    /// An event the host's shared element machinery raises on every element
    /// wearing its contract - a tap, a focus change - rather than one
    /// registration.
    ///
    /// - Parameter event: the event, written with its contract.
    public func everyElementRaises<Owner: Tier, Payload>(_ event: ElementEvent<Owner, Payload>) {
        everyElement.append((owner: Owner.self, member: event.name))
        realized = nil
    }

    /// A program the host's shared element machinery runs on every element wearing its contract - what the hand
    /// moves on a view - rather than one registration.
    ///
    /// - Parameter program: the program, written with its contract.
    public func everyElementRuns<Owner: Tier, Definition>(_ program: ElementProgram<Owner, Definition>) {
        everyElement.append((owner: Owner.self, member: program.name))
        realized = nil
    }

    /// The names of the members the shared machinery realizes and raises, as they were registered.
    public var sharedNames: [String] {
        everyElement.map(\.member)
    }

    /// An event of the application's - one no element raises - the host
    /// raises through `HostBoundary.raise`: recorded on the
    /// application element, so the core knows the host reports it.
    ///
    ///     registry.declares(GalleryContract.batteryChanged)
    ///
    /// - Parameter event: the member, written with its contract.
    public func declares<Owner: ApplicationTier, Payload>(_ event: ElementEvent<Owner, Payload>) {
        applicationEvents.insert(
            HostRealizedMember(element: ApplicationContract.name, owner: Owner.name, member: event.name))
        realized = nil
    }

    /// A view for a node type, made by its registration, its reports handed to `send`
    /// and `carry` - nil where nothing registered the type.
    ///
    /// - Parameters:
    ///   - type: the node type.
    ///   - send: given each event the view raises, and what it carries.
    ///   - carry: given each value the user changed in the view: the property, the
    ///     event to raise for it, and the value.
    ///   - made: the patch the element is made from, which its reports hand on.
    /// - Returns: the view, or nil.
    public func makeView(
        for type: NodeType,
        sending send: @escaping @MainActor (EventKey, [MemberValue]) -> Void,
        reporting carry: @escaping @MainActor (PropertyKey, EventKey?, MemberValue) -> Void,
        made: HostPatch? = nil
    ) -> View? {
        entries[type].flatMap { $0.make(send, carry, made) }
    }

    /// Puts what changed - a patch's properties, or a display frame's moving
    /// ones - on the element's view, as its registration takes it: a property
    /// registered alone in name order, nil where it is no longer described,
    /// then each whole applier whose members changed. Every value is read
    /// through `read`, as the host presents it - a value in motion or carried
    /// by a state included, not only what the tree described. Answers which
    /// properties a registration took; the rest are the caller's.
    ///
    /// - Parameters:
    ///   - changed: the properties that changed.
    ///   - view: the element's view.
    ///   - type: the element's node type.
    ///   - read: the element's current value for a key, as the host presents
    ///     it.
    ///   - carried: whether a key's value is carried in - the host's to write.
    ///   - heading: where a key's value is headed - the destination of the
    ///     channel a state carries it on, nil where none does.
    /// - Returns: the properties a registration took.
    @discardableResult
    public func apply(
        _ changed: Set<PropertyKey>,
        to view: View,
        of type: NodeType,
        reading read: @escaping @MainActor (PropertyKey) -> MemberValue?,
        carriedIn carried: @escaping @MainActor (PropertyKey) -> Bool = { _ in false },
        heading: @escaping @MainActor (PropertyKey) -> MemberValue? = { _ in nil }
    ) -> Set<PropertyKey> {
        entries[type]?.apply(view, changed, read, carried, heading) ?? []
    }

    /// The node types of the children the view of a `type` draws itself, in registration order - a child of one
    /// has no view of its own.
    ///
    /// - Parameter type: the parent's node type.
    /// - Returns: the children's node types.
    public func childTypes(of type: NodeType) -> [NodeType] {
        // A closure, not a key path: one written in a generic type is made anew at every call.
        entries[type]?.children.map { $0.type } ?? []
    }

    /// Hands the view of an element of `type` every child of each contract its registration draws itself, as
    /// `children` answers them for that contract's node type, in the tree's order.
    ///
    /// - Parameters:
    ///   - view: the element's view.
    ///   - type: the element's node type.
    ///   - children: the element's children of a node type, each the one the host keeps for it.
    public func applyChildren(to view: View, of type: NodeType, children: (NodeType) -> [HostChild]) {
        for child in entries[type]?.children ?? [] {
            child.apply(view, children(child.type))
        }
    }

    /// What these registrations realize: every element they make a view for
    /// or draw as another's children, every member they take or raise, and what the shared machinery realizes
    /// on each element that wears the member's contract.
    public var realization: HostRealization {
        if let realized { return realized }
        var members = applicationEvents

        for (type, entry) in entries {
            members.formUnion(entry.members)

            for shared in everyElement where entry.worn.contains(ObjectIdentifier(shared.owner)) {
                members.insert(HostRealizedMember(element: type.name, owner: shared.owner.name, member: shared.member))
            }
        }

        let realization = HostRealization(elements: Set(entries.keys).union(drawn), members: members)
        realized = realization
        return realization
    }

    /// Whether these registrations realize `type`: make a view for it, or draw it as another's children.
    public func realizes(_ type: NodeType) -> Bool {
        entries[type] != nil || drawn.contains(type)
    }
}
