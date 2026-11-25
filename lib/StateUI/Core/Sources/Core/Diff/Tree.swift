// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a host holds (`RenderedNode`) and what it is told next (`HostPatch`).
// Design: docs/design/core/identity-and-diffing.md#keys

/// An element's key, stable for as long as the element lives.
///
/// `.manual` keeps a literal string name, including structural names StateUI
/// assigns; `.auto` numbers every other element. Both survive while the element
/// matches by its authored value, builder path or position. The representation
/// does not decide how an element matches, and the two namespaces never collide.
@_spi(Host) public enum ElementID: Hashable, Sendable {
    /// Assigned by the differ, from a counter, never reused. Written as a
    /// number.
    case auto(Int)

    /// A literal name, written as text in its own namespace.
    case manual(String)

    /// Whether this key carries a literal name rather than a number.
    @_spi(Host) public var isManual: Bool {
        if case .manual = self { return true }

        return false
    }
}

/// An `@Environment` slot as a view was placed with it: the slot, and the provider it resolved to at that place.
/// Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
typealias PlacedSlot = (slot: ObjectIdentifier, object: ObjectIdentifier?)

/// A composed view an element was built by: its type, its walk, its state boxes by path, what it was built with,
/// its slots as placed, the branch its content root stood in - and what the clean walk builds it again from: the
/// node that held it, what its body read and the derived states it made.
/// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
typealias BuiltView = (
    type: KeyName,
    walk: ViewWalk,
    boxes: [(path: PathNumber, box: StateBox)],
    inputs: [(path: PathNumber, input: Input)],
    slots: [PlacedSlot],
    branch: PathNumber?,
    placeholder: Node,
    reads: Set<ObjectIdentifier>,
    derived: [AnyObject])

/// One element as it stands on the host - a class, so unchanged parts of one
/// tree are shared into the next.
@MainActor
final class RenderedNode {
    /// Who this element is. Fixed for as long as it stays in the tree.
    let id: ElementID

    /// The kind of control the host made; a change of it replaces the element.
    var type: NodeType

    /// The aim on the root of this element's content - its own, for a leaf - which a walk that leaves the element
    /// standing attaches again, as the walk that built it did (Aim.swift).
    var contentAim: AimBox?

    /// Every property the host has been told about, as it was told.
    var props: [Prop: PropValue]

    /// Event token to the handler id the host quotes back, kept for as long as the
    /// element handles that event.
    var events: [Event: Int]

    /// The builder path the element was written at (`Node.key`).
    var key: PathNumber?

    /// The value the element was written as (`Node.identity`), a repeat's variant included.
    var identity: ElementIdentity?

    var menuKey: MenuKeys.Key?

    /// The composed views this element was built by, outermost first: each one's
    /// type, its state boxes by path, what it was built with, and the branch its
    /// content root stood in.
    /// Design: docs/design/core/identity-and-diffing.md#state-survives-a-rebuild
    var views: [BuiltView]

    /// What stood in for this element's subtree, kept so the clean walk can build it
    /// again without the parent; nil for a leaf.
    /// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
    var placeholder: Node?

    /// The element its composed views' bodies made, its own reads still to run - where the clean walk starts when
    /// only the element read what moved; nil for an element that reads nothing itself.
    /// Design: docs/design/core/invalidation.md#an-element-reads-what-it-was-handed
    var expanded: Node?

    /// Whether its view was refused its place - an anchor of no view, asked again by every walk.
    /// Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
    var refused = false

    /// What the element itself read of a state it was handed - none of it a page value.
    var ownReads: Set<ObjectIdentifier> = []

    /// The composed view whose body wrote this element, for `debugInfo()` in a bare
    /// container's braces.
    var view: String?

    /// The states this element's builds read, fixed for its life: the renderer counts
    /// it as their reader from `init` to `deinit`.
    /// Design: docs/design/core/invalidation.md#live-readers
    let reads: Set<ObjectIdentifier>

    /// How many times this element has been described, for `debugInfo()`.
    var builds: Int

    /// What this element provided to its subtree, pushed again by the clean walk.
    var provided: [(key: ObjectIdentifier, object: AnyObject)]

    /// What this element says of its enablement, holding for its subtree - put on the walk's again by the clean
    /// walk, as what it provided is.
    var enablement: Enablement?

    /// What the elements holding it said of their enablement, by key, where its composed view was built - which a
    /// carry compares.
    var branch: [Enablement.Key] = []

    /// The nearest provided object per type when the composed view here was built,
    /// which a carry compares.
    var seen: [ObjectIdentifier: ObjectIdentifier]

    /// The `.onChanged` values of its last build, in written order - the values only; the closures belong to their
    /// render.
    var watched: [Any]

    /// What `.onDestroying` runs as it leaves: its last build's closures.
    var destroying: [EventHandler] = []

    /// What it hears of the application's events, as its last build wrote it (HostEventRelay.swift).
    var hostEvents: [HostEventListen] = []

    /// The runs of what its walks found to run, kept while it is the same element.
    var runs = RunSlots()

    /// The numbers its engines are registered under, in written order; the closures
    /// live on the board.
    var engines: [Int] = []

    /// What the view a page shows says of its page, for the page to take on every description of it.
    var pageValues: PageValues?

    /// What stands it where a page stands, nil where no page stands - kept for the clean walk, which enters it from no
    /// parent.
    var pagePlacer: NodeType?

    /// The properties driven to a state, as the host was told them.
    var driven: [Prop: StateEntry] = [:]

    /// The states whose journey it follows with no property - its engines' and its readings' - as the host was
    /// told them, in the states' order.
    /// Design: docs/design/core/journeys.md#a-channels-life
    var followed: [StateEntry] = []

    /// The layout program the host was told it runs, by its slot and revision; nil for none.
    var layout: (slot: UInt64, revision: UInt64)?

    /// What the host was told the hand moves on it; nil for nothing.
    var interaction: HostInteractionProgram?

    /// What answers its press, one object while it stands: each description hands it its own effect.
    var pressEffect: HostPressEffect?

    /// The conversions whose derived states it wears, held: the graph keeps each up to date while it stands.
    /// Design: docs/design/core/journeys.md#the-graph-of-destinations
    var conversions: [Conversion] = []

    /// The readings `.samples` asked for here, held - which is how long one lives.
    /// Design: docs/design/core/journeys.md#readings
    let readings: [Sampling]

    /// The derived states its builds made or found - its conversions' - which it holds while it stands.
    /// Design: docs/design/core/journeys.md#conversions
    let derived: [AnyObject]

    /// The elements under it, in the order the host has them.
    var children: [RenderedNode]

    /// How its children were last told to animate; nil until said.
    var motion: Motion?

    /// And which parts of a child's place animated.
    var lanes: MotionLanes = .all

    /// What the user is doing to it that its visual states follow, and the state it is in; nil for an element that
    /// declares none.
    var visualInput: VisualInput?
    var visualState: KeyName?

    /// How its own values animate, as its last description said: what a movement sent with no motion moves under.
    var plan: MotionPlan?

    /// The targets the movements sent to it hold, one object while it stands; nil until one is sent.
    var targets: LocalTargets?

    /// What moves the state behind each property a state drives.
    var movers: [Prop: StateMover] = [:]

    /// Its readings of what it shows, held while it stands.
    var shown: [ShownReading] = []

    /// One element as the host has it. Made by the differ.
    init(
        id: ElementID,
        type: NodeType,
        props: [Prop: PropValue],
        events: [Event: Int],
        motion: Motion? = nil,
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
        driven: [Prop: StateEntry] = [:],
        readings: [Sampling] = [],
        derived: [AnyObject] = [],
        children: [RenderedNode]
    ) {
        self.motion = motion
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
        self.readings = readings
        self.derived = derived
        self.id = id
        self.type = type
        self.props = props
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

    isolated deinit {
        if !reads.isEmpty {
            Renderer.shared.unreading(reads)
        }

        Renderer.shared.nodeGone()
    }
}

extension HostPatch {
    /// Whether this patch says nothing beyond naming the element, so its parent
    /// leaves it out. A changed driven set counts, an emptied one included.
    /// Design: docs/design/core/identity-and-diffing.md#merging-patches
    var isEmpty: Bool {
        !replace
            && menuKey == nil
            && motion == nil
            && properties.isEmpty
            && clearedProperties.isEmpty
            && layout == nil
            && events == nil
            && driven == nil
            && !children.hasChange
    }

    /// This patch followed by a later one about the same element, as one message.
    /// Design: docs/design/core/identity-and-diffing.md#merging-patches
    func merging(_ later: HostPatch) -> HostPatch {
        // Built again, and complete when it says so.
        if later.replace {
            return later
        }

        var merged = self

        // An element this message brings arrives at its values: no transition, nothing
        // cleared.
        for (prop, value) in later.properties {
            merged.properties[prop] = value
            merged.transitions[prop] = fresh && later.transitions[prop]?.completion == nil ? nil : later.transitions[prop]
            merged.clearedProperties.removeAll { $0 == prop }
        }

        for prop in later.clearedProperties {
            merged.properties[prop] = nil
            merged.transitions[prop] = nil

            if !fresh, !merged.clearedProperties.contains(prop) {
                merged.clearedProperties.append(prop)
            }
        }

        merged.clearedProperties.sort()

        merged.motion = later.motion ?? motion
        merged.menuKey = later.menuKey ?? menuKey
        merged.driven = later.driven ?? driven
        merged.followed = later.followed ?? followed
        merged.layout = later.layout ?? layout
        merged.interaction = later.interaction ?? interaction
        merged.events = later.events ?? events
        merged.children = HostChildrenUpdate.merging(children, with: later.children)

        return merged
    }
}

extension HostChildrenUpdate {
    /// Whether this carries any child update; an empty arrangement removes every child.
    var hasChange: Bool {
        switch self {
        case .unchanged:
            false
        case .changed(let patches):
            !patches.isEmpty
        case .arranged:
            true
        }
    }

    /// The child patches, sparse or arranged.
    var patches: [HostPatch] {
        switch self {
        case .unchanged:
            []
        case .changed(let patches), .arranged(let patches):
            patches
        }
    }

    /// The children of two patches about one element: the later list where it is
    /// arranged, each child merged; otherwise the earlier list, the later merged in.
    fileprivate static func merging(
        _ earlier: HostChildrenUpdate,
        with later: HostChildrenUpdate
    ) -> HostChildrenUpdate {
        switch later {
        case .unchanged:
            return earlier

        case .arranged(let laterPatches):
            let earlierPatches = earlier.patches
            return .arranged(laterPatches.map { child in
                earlierPatches.first { $0.id == child.id }
                    .map { $0.merging(child) } ?? child
            })

        case .changed(let laterPatches):
            var merged = earlier.patches

            for child in laterPatches {
                if let at = merged.firstIndex(where: { $0.id == child.id }) {
                    merged[at] = merged[at].merging(child)
                } else {
                    // A sparse list names only children that stand.
                    if case .arranged = earlier {
                        assertionFailure(
                            "a later patch names a child the earlier arrangement has not got")
                    }
                    merged.append(child)
                }
            }

            if case .arranged = earlier {
                return .arranged(merged)
            }

            return .changed(merged)
        }
    }
}
