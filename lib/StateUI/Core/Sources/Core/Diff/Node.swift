// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The tree an author writes: a `Node` is one element as written this render and
// is thrown away after it. Its key and handler ids belong to the element it
// describes (ElementID.swift).
// Design: docs/design/core/identity-and-diffing.md#keys

/// A value in StateUI's tree and at the host boundary. `.themed` stays in the
/// renderer until it picks the half in force.
public enum MemberValue: Equatable, Sendable {
    /// Text someone wrote - a text's words, a placeholder, a url, an SVG path. A
    /// closed vocabulary is `.enumeration`, a name is `.name`, and a value with
    /// parts is `.values`.
    case string(String)

    /// One member of a closed vocabulary, as its number (the vocabularies under Types) - a bit
    /// set such as `FontAttributes` too.
    case enumeration(Int32)

    /// A value that is not there, said out loud: for a position in an act's
    /// arguments or in a list, where absence cannot be left out.
    case nothing

    /// A name from an open vocabulary - a style key, a control state, a font family,
    /// a radio group. It crosses as its spelling.
    case name(String)

    /// A number. Everything numeric crosses as a Double.
    case number(Double)

    /// True or false.
    case bool(Bool)

    /// A fixed-length list of numbers - a structured value such as `Insets`, as
    /// start, top, end, bottom.
    case numbers([Double])

    /// A list of strings. What a Picker is given to choose from.
    case strings([String])

    /// Bytes as they stand - a file's contents read or written.
    case bytes([UInt8])

    /// A color: four sRGB channels from 0 to 255, alpha included (Color.swift).
    case color(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8)

    /// A list of values of any kind, for a value whose parts differ in shape - a
    /// brush (Brush.swift).
    case values([MemberValue])

    /// A value with a half for each theme, resolved by the differ as the element is
    /// built. Never handed to a host.
    /// Design: docs/design/core/identity-and-diffing.md#themes
    indirect case themed(light: MemberValue, dark: MemberValue)

    /// A color of the system's - by its number, `Color.SystemColor`: 0, the
    /// accent in force - let through to `alpha`, resolved by the differ as the
    /// element is built. Never handed to a host.
    /// Design: docs/design/types/color-and-theme.md#the-accent-in-force
    case systemColor(Int32, alpha: UInt8)

    /// Whether this value has components a host may animate; a host snaps any pair
    /// it cannot interpolate.
    var moves: Bool {
        switch self {
        case .number, .color, .numbers, .values: true
        default: false
        }
    }

    /// Which kind of value this is where the value itself says: a color.
    var kind: MotionValues {
        switch self {
        case .color, .values: .color
        default: []
        }
    }

    /// Whether this value has a half for each theme, or a color of the system's, anywhere in it.
    var isThemed: Bool {
        switch self {
        case .themed, .systemColor: true
        case .values(let values): values.contains { $0.isThemed }
        default: false
        }
    }

    /// This value with the half in force picked - a read of the theme.
    @MainActor
    func resolvingTheme() -> MemberValue {
        switch self {
        case .themed(let light, let dark):
            (StandardEnvironment.application.info.theme == .dark ? dark : light).resolvingTheme()
        case .systemColor(let number, let alpha):
            Color.SystemColor(rawValue: number).map { system in
                StandardEnvironment.application.info.color(of: system).opacity(Double(alpha) / 255).memberValue
                    .resolvingTheme()
            } ?? .nothing
        case .values(let values):
            .values(values.map { $0.resolvingTheme() })
        default:
            self
        }
    }

    /// The text, when this value is text - nil for any other kind: a look at
    /// a value as it is carried, which the few places that read a property
    /// back off a node use. An event's handler takes its value typed -
    /// `TextField("").onTextChanged { text in }` hears a `String`.
    public var string: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    /// The number, when this value is one - nil for any other kind, so text is
    /// never read as a quantity.
    public var number: Double? {
        if case .number(let value) = self { return value }
        return nil
    }

    /// The member's number, when this value is one of a closed vocabulary -
    /// nil for any other kind, including a plain number, so nothing reads a
    /// font size as an alignment.
    public var enumeration: Int32? {
        if case .enumeration(let value) = self { return value }
        return nil
    }

    /// The name, when this value is one - nil for any other kind, text included.
    public var name: String? {
        if case .name(let value) = self { return value }
        return nil
    }

    /// The whole number nearest the number, when this value is a finite number - what
    /// an index or a position payload is read with, as a carried lane is: 2.6 answers 3;
    /// text, infinity or a number past `Int` answers nil.
    public var int: Int? {
        guard case .number(let value) = self else { return nil }
        return Int(nearest: value)
    }

    /// True or false, when this value is one - nil for any other kind.
    public var bool: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    /// The list of numbers, when this value is one - a frame report's eight
    /// coordinates, a selection's positions, a point's pair.
    public var numbers: [Double]? {
        if case .numbers(let value) = self { return value }
        return nil
    }

    /// The list of strings, when this value is one - what a Picker is given to
    /// choose from.
    public var strings: [String]? {
        if case .strings(let value) = self { return value }
        return nil
    }

    /// The bytes, when this value is a run of them - a file's contents.
    public var bytes: [UInt8]? {
        if case .bytes(let value) = self { return value }
        return nil
    }

    /// The four channels, when this value is a color - nil for any other
    /// kind, so nothing mistakes a number for one.
    public var color: (red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8)? {
        if case .color(let red, let green, let blue, let alpha) = self {
            return (red: red, green: green, blue: blue, alpha: alpha)
        }
        return nil
    }

    /// The values, when this value is a list of them - see `.values`.
    public var values: [MemberValue]? {
        if case .values(let value) = self { return value }
        return nil
    }
}

extension [MemberValue] {
    /// The value at `index`, or nil when the list is shorter - how a value of an
    /// application's own reads the parts it crossed as:
    ///
    ///     init?(memberValue: MemberValue) {
    ///         guard let parts = memberValue.values,
    ///               let latitude = parts.value(0)?.number,
    ///               let longitude = parts.value(1)?.number else { return nil }
    ///
    ///         self.init(latitude: latitude, longitude: longitude)
    ///     }
    public func value(_ index: Int = 0) -> MemberValue? {
        indices.contains(index) ? self[index] : nil
    }
}

/// What a handler that awaits runs - through a gate, or once by `.onCreated`
/// and `.onDestroying`:
///
///     Button("Save", policy: .ignoreWhileRunning) { try await model.save() }
///
/// It runs on `@MainActor`, up to its first `await` inside its event; what it
/// throws is reported to the host.
public typealias EventHandler = @MainActor () async throws -> Void

/// What an event that carries values runs - one parameter for each, in the order
/// the event declares them. An event with nothing to say takes an `EventHandler`.
///
///     TextField("").onTextChanged(policy: .cancelPrevious) { text in try await model.search(text) }
///     let heard = HostEvents.on(NotesContract.batteryChanged, policy: .cancelPrevious) { level, _ in try await log(level) }
public typealias ValueEventHandler<each Value> = @MainActor (repeat each Value) async throws -> Void

/// One element of the UI tree: its type, properties, children and handlers.
///
/// Every element ends up as one, made from its contract - which is how an
/// application describes a control it registered with a host:
///
///     struct Beacon: ElementView {
///         var node = Node(contract: BeaconContract.self)
///
///         func title(_ value: String) -> Self {
///             setValue(BeaconContract.title, value)
///         }
///     }
///
/// A type no host resolves draws the unknown-control marker rather than hiding
/// the rest of the interface.
@MainActor
public struct Node {
    /// The element's StateUI type token, such as `.text`,
    /// `.stack`, or an application's own registered type.
    public internal(set) var type: NodeType

    /// The contract the node was made through, which says what members it takes; nil for one made by type.
    var contract: (any ElementContract.Type)?

    /// The authored identity described for diagnostics, or nil where none was given. The renderer compares the
    /// original value and assigns its host key separately; this description is not a host lookup key.
    public internal(set) var id: String? {
        get { identity.map(Self.described) }
        set { identity = newValue.map { AuthoredIdentity(AnyHashable($0)) } }
    }

    /// The value the element is written as, compared as that value: what matches it with the element it continues.
    /// Design: docs/design/core/identity-and-diffing.md#keys
    var frameRequest: HostFrameRequest?
    var identity: AuthoredIdentity?
    var identityKeys: [AuthoredIdentity]?
    var parksScopedViews = false

    /// Whether its first child is the content it wraps, standing where the wrapper stands - a page's view included.
    /// Design: docs/design/views/pages.md#what-a-view-says-of-its-page
    var wrapsPageContent = false

    /// Writes `value` as who this element is; on an anchor, as who the view it holds is.
    mutating func identify(_ value: some Hashable) {
        let identity = AuthoredIdentity(AnyHashable(value))
        if type == .anchor, !children.isEmpty { identifyHeld(identity) } else { self.identity = identity }
    }

    /// An authored identity described for diagnostics; never used to allocate or match a host key.
    /// Design: docs/design/core/identity-and-diffing.md#keys
    static func described(_ identity: AuthoredIdentity) -> String {
        if let text = identity.value.base as? String { return text }
        Renderer.shared.texts += 1
        return String(describing: identity.value.base)
    }

    /// The handle pinned on this view with `.control(_:)`: where the differ pins the element. It takes no part in
    /// matching and never crosses.
    var control: ControlAddress?

    /// The identities a list wrote for one of its items, in the order they show - what a handle pinned on the list
    /// finds an item by; nil on every other element. It never crosses.
    var itemIdentities: ((Any) -> [String])?

    /// The readings of what the view shows asked for with `.samples(key…)`, in the order written: the host is told
    /// which properties are read, never the readings themselves (ShownReading.swift).
    var shownReadings: [ShownReadingDeclaration] = []

    /// The objects `.environment()` wrote here, in writing order, provided to this
    /// element and its subtree by type. Never crosses.
    var environments: [(key: ObjectIdentifier, object: AnyObject)] = []

    /// Where this node was written among its siblings - the builder path: which
    /// statement, which branch. Never crosses; the differ matches children by it.
    /// Design: docs/design/core/identity-and-diffing.md#keys
    var key: PathNumber?

    /// Whether it is what a view declares on its owner - an arrangement's inset, a word on scroll edges - whose path
    /// is numbered among its kind on the owner it lands on.
    var isDeclaration = false

    /// The branch a composed view's content root was written in - an `if/else`
    /// there - which the placeholder's key covers; part of what the element is.
    /// Design: docs/design/core/identity-and-diffing.md#another-kind-of-view
    var branch: PathNumber?

    /// The element's properties, by token.
    var properties: [PropertyKey: MemberValue]

    /// Nested nodes: those it was made with and the slot children modifiers append;
    /// a container's own content waits in its producer until the differ describes it.
    public var children: [Node]

    /// The container's content, run when the differ describes this element; nil once
    /// run.
    /// Design: docs/design/core/identity-and-diffing.md#containers-run-their-own-content
    var producer: (() -> [Node])?

    /// What a split view hands the differ beside its children; nil for every other element.
    var split: SplitDescription?

    /// What the element reads of a state it was handed, run as the differ describes it.
    /// Design: docs/design/core/invalidation.md#an-element-reads-what-it-was-handed
    var describedReads: [DescribedRead] = []

    /// Reads a state as the differ describes this element, never while the body writing it builds: the element is the
    /// state's reader, and a write describes the element alone again. `source` is the one object `read` reads,
    /// where it reads nothing else; `property` the member an author's modifier sets by it, which takes the member
    /// from every earlier road (`givesUp`) - nil for the library's own reading.
    mutating func readsWhenDescribed(
        of source: AnyObject? = nil, writing property: PropertyKey?, reportedBy event: EventKey? = nil,
        _ read: @escaping @MainActor (inout Node) -> Void
    ) {
        if let property { takesOver(property) }
        describedReads.append(DescribedRead(source: source, property: property, event: event, run: read))
    }

    /// Gives up every road an earlier modifier set `property` by - a value, a state's attachment, a state read as
    /// the element is described - for a value a later modifier states: the later wins, whichever road either took.
    /// Design: docs/design/views/bindings.md#a-later-modifier-wins
    mutating func givesUp(_ property: PropertyKey) {
        properties[property] = nil
        takesOver(property)
    }

    /// Gives up the states an earlier modifier carried, read or wrote `property` by, for a state a later one does; a
    /// value stated earlier stays beneath it, shown where the state has none.
    /// Design: docs/design/views/bindings.md#a-later-modifier-wins
    mutating func takesOver(_ property: PropertyKey) {
        driven[property] = nil
        describedReads.removeAll { $0.property == property }
        for (event, handlers) in events where handlers.contains(where: { $0.binding == property }) {
            let staying = handlers.filter { $0.binding != property }
            events[event] = staying.isEmpty ? nil : staying
        }
    }

    /// Takes the values and channels `later` sets over its own, `taken` of them, as a later modifier's are taken: a
    /// value gives up every road its member had (`givesUp`), a channel the channels (`takesOver`).
    /// Design: docs/design/views/bindings.md#a-later-modifier-wins
    mutating func takeLater(_ later: Node, where taken: (PropertyKey) -> Bool = { _ in true }) {
        for (property, value) in later.properties where taken(property) {
            givesUp(property)
            properties[property] = value
        }
        for (property, channel) in later.driven where taken(property) {
            takesOver(property)
            driven[property] = channel
        }
    }

    /// The members this node sets by any road.
    var setMembers: Set<PropertyKey> {
        Set(properties.keys).union(driven.keys).union(describedReads.compactMap(\.property))
    }

    /// Runs what the element reads when described, here and now - for a reading of the tree outside the differ.
    mutating func readAsDescribed() {
        let reads = describedReads
        describedReads = []
        for read in reads { read.run(&self) }
    }

    /// Runs the producer, if pending, filing its nodes ahead of the slots. Idempotent.
    mutating func materialize() {
        guard let make = producer else { return }

        producer = nil
        children = make() + children
    }

    /// The control states it declares, its style's merged in by the differ; and what
    /// `.onControlStateChanged` runs (DeclaredState.swift).
    var controlStates: [DeclaredState] = []
    var controlStateListeners: [ControlStateListener] = []

    /// Where a bar's element stands, whose styles dress it; nil off a bar (BarStyles.swift).
    var barStanding: BarStanding?

    /// The control states the element follows: those it declares, and those its listeners name.
    /// Design: docs/design/views/styles.md#arranging-states
    var declaredStates: Set<InternedName> {
        Set(controlStates.filter { $0.owner == nil }.map(\.key)).union(controlStateListeners.flatMap { $0.states ?? [] })
    }

    /// Each event's handlers in written order, each with the gate it passes through; the ids belong to the element,
    /// assigned by the differ.
    var events: [EventKey: [GatedHandler]]

    /// The properties driven by a state and how each crosses - what `.opacity($fade)`
    /// records instead of a value (StateAttachment.swift).
    var driven: [PropertyKey: StateAttachment] = [:]

    /// How this element's values animate - what `.motionLaw(_:)` wrote - or nil for the
    /// application's. Per node, never inherited (MotionPlan.swift).
    var motion: MotionPlan?

    /// What it declares for how states travel - laws and animators (MotionDeclarations.swift).
    var motionDeclarations: [MotionDeclarations.Declaration] = []

    /// The values `.onChanged` watches, in written order (ChangeWatch.swift).
    var watches: [ChangeWatch] = []

    /// The values it offers, handed the hosts as a number each (ValueNumbers.swift).
    var valueNumbers: ValueNumbers?

    /// What `.onCreated` runs, in written order (ModifiableElement+Lifetime.swift).
    var created: [EventHandler] = []

    var localDrop: LocalDropOwner?

    /// What `.onDestroying` runs, in written order.
    var destroying: [EventHandler] = []

    /// The events of the application's `.onHostEvent` hears while the element stands, in written order
    /// (HostEventRelay.swift).
    var hostEvents: [HostEventDeclaration] = []

    /// The engines this element runs, in written order; the differ registers them
    /// under numbers the element keeps (EngineDeclaration.swift).
    var engines: [EngineDeclaration] = []

    /// The programs the element runs, by their members' keys (`setProgram`).
    var programs: [InternedName: Any] = [:]

    /// Set on a placeholder for a composed view whose body is not built yet
    /// (Node+Composed.swift).
    var composed: Composed?

    /// What the view says of the page it stands on, apart from its own values (PageValues.swift).
    var pageValues: PageValues?

    /// Adds a handler beside any the event already has, never instead of it; it starts runs as an owner of its own.
    /// Design: docs/design/core/identity-and-diffing.md#handlers-and-their-ids
    mutating func addHandler(_ event: EventKey, policy: GatePolicy, _ handler: @escaping EventHandler) {
        events[event, default: []].append(GatedHandler(run: handler, policy: policy))
    }

    /// Says, beside the event's handlers, whether an event carrying a payload runs them: none runs for one `admits`
    /// refuses, and no gate is taken. `binding` is the member whose binding it writes, where it writes one.
    /// Design: docs/design/core/runs.md#an-event-that-changes-nothing
    mutating func addAdmission(
        _ event: EventKey, binding: PropertyKey? = nil, _ admits: @escaping @MainActor ([MemberValue]?) -> Bool
    ) {
        var handler = GatedHandler(admitting: admits)
        handler.binding = binding
        events[event, default: []].append(handler)
    }

    /// Admits the choices `event` reports while `state` lends the fields this description shows: the user chose from what
    /// stood there, and a model replaced since is not theirs to edit yet. Called as the element is described.
    /// Design: docs/design/core/runs.md#an-event-that-changes-nothing
    @MainActor
    mutating func admitsChoices(_ event: EventKey, of state: DrivingState) {
        let shown = state.choiceFields
        events[event, default: []].insert(GatedHandler(admitting: { _ in state.choiceFields == shown }), at: 0)
    }

    /// The same, for a step - a handler that does not await, which passes no gate; `binding` is the member whose binding
    /// it writes, where it writes one.
    mutating func addHandler(
        _ event: EventKey, binding: PropertyKey? = nil, _ step: @escaping @MainActor () throws -> Void
    ) {
        var handler = GatedHandler(step: step)
        handler.binding = binding
        events[event, default: []].append(handler)
    }

    /// Takes `handlers` for `event` after any it already has - what is written on a composed view, moved onto
    /// its body.
    mutating func addHandlers(_ event: EventKey, _ handlers: [GatedHandler]) {
        events[event, default: []] += handlers
    }

    /// A node of a type with its parts already made - what `Node(contract:)` and the
    /// library's structure are written over.
    init(
        type: NodeType,
        id: String? = nil,
        properties: [PropertyKey: MemberValue] = [:],
        children: [Node] = [],
        events: [EventKey: @MainActor () throws -> Void] = [:]
    ) {
        self.type = type
        self.identity = id.map { AuthoredIdentity(AnyHashable($0)) }
        self.properties = properties
        self.children = children
        self.events = events.mapValues { [GatedHandler(step: $0)] }
    }

    /// A node of an element's own type: how every element's view begins.
    ///
    ///     struct TrafficLight: ElementView {
    ///         var node = Node(contract: TrafficLightContract.self)
    ///     }
    ///
    /// - Parameters:
    ///   - contract: the element's contract, which names its node type.
    ///   - id: who this element is, when the author says so. Nil leaves it to
    ///     be identified by where it was written.
    ///   - children: the nodes under it, in order. Empty for a leaf control.
    public init<Declaration: ElementContract>(
        contract: Declaration.Type,
        id: String? = nil,
        children: [Node] = []
    ) {
        self.init(declaration: Declaration.self, id: id, children: children)
    }

    /// A node of `declaration`'s type: one body for every element's contract.
    /// Design: docs/design/platforms/web/runtime.md#the-modules-size
    private init(declaration: any ElementContract.Type, id: String?, children: [Node]) {
        self.init(type: declaration.nodeType, id: id, children: children)
        self.contract = declaration
        WornMembers.declare(declaration)
    }
}

/// Anything that describes itself as a UI tree. A view is a value; StateUI reads
/// `node` whenever it needs the element's description.
@MainActor
public protocol Element {
    /// This element as a node, read afresh on every render.
    var node: Node { get }
}

/// A `Node` is an `Element`: a node already is what an element describes.
extension Node: Element {
    /// Itself - a node already is what an element describes.
    public var node: Node { self }
}

/// What an element reads as it is described, and the one object it reads where it reads that alone: a writing kept
/// with the same object reads the same, so a view carried with it reads what it read.
/// Design: docs/design/core/identity-and-diffing.md#what-the-parent-wrote
struct DescribedRead {
    let source: AnyObject?
    /// The member an author's modifier sets by the read; nil for the library's own.
    let property: PropertyKey?
    let event: EventKey?
    let run: @MainActor (inout Node) -> Void
}
