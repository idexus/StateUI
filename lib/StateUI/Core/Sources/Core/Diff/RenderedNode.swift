// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An `@Environment` slot as a view was placed with it: the slot, and the provider it resolved to at that place.
/// Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
typealias PlacedSlot = (slot: ObjectIdentifier, object: ObjectIdentifier?)

/// A composed view an element was built by, and what the clean walk builds it again from.
/// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
typealias BuiltView = (
    type: InternedName,
    walk: ViewWalk,
    boxes: [(path: PathNumber, box: StateBox)],
    inputs: [(path: PathNumber, input: Input)],
    slots: [PlacedSlot],
    branch: PathNumber?,
    placeholder: Node,
    reads: Set<ObjectIdentifier>,
    derived: [AnyObject])

/// One element as it stands on the host - a class, so unchanged parts of one tree are shared into the next.
@MainActor
final class RenderedNode {
    /// Who this element is. Fixed for as long as it stays in the tree.
    let id: ElementID

    /// The kind of control the host made; a change of it replaces the element.
    var type: NodeType

    /// The handle written on the element itself, the node its views' bodies made: what it wears beside the one its
    /// parent pinned on its placeholder and those on the views inside it (`handles`), unpinned as it leaves.
    var ownControl: ControlAddress?

    /// Every property the host has been told about, as it was told.
    var properties: [PropertyKey: MemberValue]

    /// Event token to the handler id the host quotes back, kept for as long as the element handles that event.
    var events: [EventKey: Int]

    /// The builder path the element was written at (`Node.key`).
    var key: PathNumber?

    /// The value the element was written as (`Node.identity`), a repeat's variant included.
    var requestedFrames = false
    var identity: AuthoredIdentity?

    var menuKey: MenuKeys.Key?

    /// The composed views this element was built by, outermost first: each one's type, its state boxes by path, what it
    /// was built with, and the branch its content root stood in.
    /// Design: docs/design/core/identity-and-diffing.md#state-survives-a-rebuild
    var views: [BuiltView]

    /// What stood in for this element's subtree, kept so the clean walk can build it again without the parent; nil for
    /// a leaf.
    /// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
    var placeholder: Node?

    /// The element its composed views' bodies made, its own reads still to run - where the clean walk starts when only
    /// the element read what moved; nil for an element that reads nothing itself.
    /// Design: docs/design/core/invalidation.md#an-element-reads-what-it-was-handed
    var expanded: Node?

    /// Whether its view was refused its place - an anchor of no view, asked again by every walk.
    /// Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
    var refused = false

    /// What the element itself read of a state it was handed - none of it a page value.
    var ownReads: Set<ObjectIdentifier> = []

    /// The composed view whose body wrote this element, for `debugInfo()` in a bare container's braces.
    var view: String?

    /// The states this element's builds read, fixed for its life: the renderer counts it as their reader from `init` to
    /// `deinit`.
    /// Design: docs/design/core/invalidation.md#live-readers
    let reads: Set<ObjectIdentifier>

    /// How many times this element has been described, for `debugInfo()`.
    var builds: Int

    /// What this element provided to its subtree, pushed again by the clean walk.
    var provided: [(key: ObjectIdentifier, object: AnyObject)]

    /// What this element says of its enablement, holding for its subtree, put on the walk's again by the clean walk.
    var enablement: Enablement?

    /// What the elements holding it said of their enablement, by key, where its composed view was built - which a carry
    /// compares.
    var branch: [BranchKey] = []

    /// The nearest provided object per type when the composed view here was built, which a carry compares.
    var seen: [ObjectIdentifier: ObjectIdentifier]

    /// The `.onChanged` values of its last build, in written order; the closures belong to their render.
    var watched: [Any]

    /// The values behind the numbers it raised at its last build, with each number, by the member it stands in.
    var raised: [PropertyKey: (value: Any, number: Int)] = [:]

    var localDrop: LocalDropOwner?

    /// What `.onDestroying` runs as it leaves: its last build's closures.
    var destroying: [EventHandler] = []

    /// What it hears of the application's events, as its last build wrote it (HostEventRelay.swift).
    var hostEvents: [HostEventDeclaration] = []

    /// The runs of what its walks found to run, kept while it is the same element.
    var runs = ElementRuns()
    var splitSizes: SplitSizeRecord?
    var identityKeys: [AuthoredIdentity]?
    var scopedEntries: [AuthoredIdentity: ScopedIdentities.Entry]?

    /// The numbers its engines are registered under, in written order; the closures live on the board.
    var engines: [Int] = []

    /// What the view a page shows says of its page, for the page to take on every description of it: on its content
    /// path, what it forwards - its content's with its own over them (`Differ.forwardedPageValues`).
    var pageValues: PageValues?

    /// What it says of its page itself, apart from what its content says: kept so a walk returning from its content
    /// works out what it forwards again.
    var ownPageValues: PageValues?

    /// What stands it where a page stands, nil for none: the clean walk enters it from no parent.
    var pagePlacer: NodeType?

    /// Whether it stands where a page's view stands, and whether its first child is the content it wraps there too:
    /// the clean walk enters it from no parent.
    var atPageRoot = false
    var wrapsPageContent = false

    /// The properties driven to a state, as the host was told them.
    var driven: [PropertyKey: HostStateAttachment] = [:]

    /// The states whose channel it follows with no property - its engines' and its readings' - as the host was told
    /// them, in the states' order.
    /// Design: docs/design/core/channels.md#a-channels-life
    var consumed: [HostStateAttachment] = []

    /// The layout program the host was told it runs, by its slot and revision; nil for none.
    var layout: (slot: UInt64, revision: UInt64)?

    /// What the host was told the hand moves on it; nil for nothing.
    var interaction: HostInteraction?

    /// What answers its press, one object while it stands: each description hands it its own effect.
    var pressEffect: HostPressEffect?

    /// The conversions whose derived states it wears, held: the graph keeps each up to date while it stands.
    /// Design: docs/design/core/channels.md#the-graph-of-destinations
    var conversions: [Conversion] = []

    /// The derived states its builds made or found - its conversions' - which it holds while it stands.
    /// Design: docs/design/core/channels.md#conversions
    let derived: [AnyObject]

    /// The elements under it, in the order the host has them.
    var children: [RenderedNode]

    /// How its children were last told to animate; nil until said.
    var law: MotionLaw?

    /// And which parts of a child's place animated.
    var lanes: MotionLanes = .all

    /// What the user is doing to it that its control states follow, and the state it is in; nil for an element that
    /// declares none.
    var activity: ControlActivity?
    var controlState: InternedName?

    /// The control whose content this slot holds: on the walk's stack again as its views are walked clean.
    /// Design: docs/design/views/controls.md#a-part-in-its-controls-state
    var contentOwner: ControlOwner?

    /// The driven properties the states it is in set, which the host shows as set while they hold.
    var covered: [PropertyKey] = []

    /// Its readings of what it shows, held while it stands.
    var shown: [ShownReading] = []
    private(set) var hasShownReadings = false

    /// The states read at and below it, and whether something there is entered by every walk: what a walk asks
    /// before it enters the element.
    /// Design: docs/design/core/identity-and-diffing.md#a-subtree-nobody-reads
    private(set) var readBelow = SubtreeReads.states([])
    private(set) var visitedAlways = false

    /// Whether an identity scope holds it as an entry, claimed again as each walk reaches it.
    private(set) var isScopeEntry = false

    /// One element as the host has it. Made by the differ.
    init(
        id: ElementID,
        type: NodeType,
        properties: [PropertyKey: MemberValue],
        events: [EventKey: Int],
        law: MotionLaw? = nil,
        lanes: MotionLanes = .all,
        key: PathNumber? = nil,
        views: [BuiltView] = [],
        placeholder: Node? = nil,
        view: String? = nil,
        reads: Set<ObjectIdentifier> = [],
        builds: Int = 1,
        provided: [(key: ObjectIdentifier, object: AnyObject)] = [],
        seen: [ObjectIdentifier: ObjectIdentifier] = [:],
        watched: [Any] = [],
        engines: [Int] = [],
        driven: [PropertyKey: HostStateAttachment] = [:],
        derived: [AnyObject] = [],
        children: [RenderedNode]
    ) {
        self.law = law
        self.lanes = lanes
        self.views = views
        self.placeholder = placeholder
        self.view = view
        self.reads = reads
        self.builds = builds
        self.provided = provided
        self.seen = seen
        self.watched = watched
        self.engines = engines
        self.driven = driven
        self.derived = derived
        self.id = id
        self.type = type
        self.properties = properties
        self.events = events
        self.key = key
        self.children = children

        // A reader of what it read for as long as it lives; an element that read
        // nothing asks nothing.
        if !reads.isEmpty {
            Renderer.shared.reading(reads)
        }

        // And one of the living, for the tally's `alive`.
        Renderer.shared.nodeBorn()
    }

    /// Whether one of its views holds an `@Environment` slot, placed again by every walk.
    var holdsSlots: Bool { views.contains { !$0.slots.isEmpty } }

    /// Says again what a walk asks of it, from what it is and what its children say: as it is made, and after a
    /// walk entered a child of it.
    func summarize() {
        hasShownReadings = !shown.isEmpty || children.contains(where: \.hasShownReadings)
        readBelow = SubtreeReads(own: reads, children: children)
        visitedAlways = refused || scopedEntries != nil || isScopeEntry || holdsSlots
            || children.contains { $0.visitedAlways }
    }

    /// An identity scope holds it as an entry from now on.
    func standAsScopeEntry() {
        isScopeEntry = true
        visitedAlways = true
    }

    /// Whether a walk for `changed` finds nothing to do at or below it.
    func rests(for changed: Set<ObjectIdentifier>) -> Bool {
        !visitedAlways && readBelow.isDisjoint(with: changed)
    }

    isolated deinit {
        if !reads.isEmpty {
            Renderer.shared.unreading(reads)
        }

        Renderer.shared.nodeGone()
    }
}
