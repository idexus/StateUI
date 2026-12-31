// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What presenting an element on a frame asks of the elements around it.
@_spi(Host) public struct FrameImpact: Equatable, Sendable {
    /// The element arranges its children again: a value moved that is more than its own run of places, which its
    /// presentation puts.
    /// Design: docs/design/host/tree.md#a-frame-arranges-what-moved
    public var arrangesChildren: Bool

    /// The element's place in its parent changed, so the parent arranges again.
    public var arrangesParent: Bool

    /// The window's chrome shows what moved: a window's frame, a bar's colors, a page's words on its bar
    /// (`WindowChrome.follows`).
    public var windowChrome: Bool

    /// An impact of the parts named.
    public init(arrangesChildren: Bool = false, arrangesParent: Bool = false, windowChrome: Bool = false) {
        self.arrangesChildren = arrangesChildren
        self.arrangesParent = arrangesParent
        self.windowChrome = windowChrome
    }

    /// No impact at all.
    public static let none = FrameImpact()

    /// What either impact asks.
    public func union(_ other: FrameImpact) -> FrameImpact {
        FrameImpact(
            arrangesChildren: arrangesChildren || other.arrangesChildren,
            arrangesParent: arrangesParent || other.arrangesParent,
            windowChrome: windowChrome || other.windowChrome)
    }
}

/// The toolkit's half of a mounted element: its native view and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@_spi(Host) @MainActor public protocol NativeElement: AnyObject {
    /// The native scroller receiving measured safe-area insets, where the element has one.
    var insetScroller: (any InsetScroller)? { get }

    /// Whether the element shows a view of its own; one without is drawn by its parent's.
    var presentsView: Bool { get }

    /// The view its layout places: the element itself where it is one, else its view; nil for none.
    var placedView: (any PlacedView)? { get }

    /// The value `property` stands at natively before a change animates it; nil where the tree's stands.
    func standingValue(_ property: PropertyKey) -> MemberValue?

    /// Whether the toolkit animates `property` on this element.
    func animates(_ property: PropertyKey) -> Bool

    /// The patch is in: presents the `changed` properties and arranges; `wasDescribed` is false the first time.
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool)

    /// Presents one frame's `changed` properties; what that asks of the elements around it is the host layer's.
    func presentFrame(_ changed: Set<PropertyKey>)

    /// Prepares the native subtree for a move between parents. The returned action runs after the move,
    /// with whether the destination remains available for keyboard focus.
    func prepareToMove() -> (@MainActor (Bool) -> Void)?

    /// Places the element's children again.
    func arrangeChildren()

    /// The element's layout lays its children out again in the pass under way, or else the next - its items and
    /// what it measured as they stand, its own frame too: where they stand turned around it, as an inset chain's
    /// places do. Told while a layout above it places its children, before it places this one.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func layOutAgain()

    /// Shows how each edge of this scroller's room stands now - its look, its grounds covered or bare and its one
    /// line - on each side something stands over; a side left out stands bare.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showScrollEdges(_ edges: [RoomSide: ScrollEdge])

    /// Shows how the bars over this room show their edges now, by side; a side left out stands bare.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showBarEdges(_ edges: [RoomSide: BarEdge])

    /// Shows `ground` under this inset layer, over the content passing under it; nil for none, the layer standing as
    /// its author wrote it.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showGround(_ ground: InsetGround?)

    /// Draws the element's children again in the order its layout draws them, at once - a child a shared entry
    /// carries in front of the others, with nothing placed again.
    /// Design: docs/design/host/layout.md#drawing-order
    func orderChildren()

    /// The element's size may change outside a patch - a child faded out and its layout closes over it: this
    /// layout and every one around it forget what they measured and lay out again.
    func invalidateMeasurements()

    /// The element's own size in the room offered - a width, a height, either or neither - its margin left out and
    /// its stated sizes and bounds applied, and how far below its top its first line of words rests: what a layout's
    /// program asks of a child. An element with no view of its own answers nought.
    /// Design: docs/design/host/layout.md#a-layout-program
    func measured(width: Double?, height: Double?) -> HostChildSize

    /// Where the element's layout has its children travel to their places; nil for one laying out none, or by its toolkit.
    /// Design: docs/design/host/motion.md#layout-motion
    var travelingPlaces: TravelingPlaces? { get }

    /// The direction the element lays out in, `MountedElement.layoutDirection`, was given or turned: the toolkit's
    /// view takes it.
    func directionChanged()

    /// The element stops being the application's: everything it attached outside the tree lets go of it - its
    /// observers, recognizers, focus and what it tells - while its view stands as it was drawn.
    /// Design: docs/design/host/tree.md#leaving
    func deactivate()

    /// Nothing of the element is drawn any more: a host whose view could not go as the element was deactivated -
    /// it `staysDrawn` - lets it go now. Told once, to such an element alone.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    func releasePresentation()

    /// Where the view stands now, as a frame report says it - its place in what holds it, its corner in its window
    /// and from the window's content; nil in no window, or before a layout placed it.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    func frameNumbers() -> [Double]?

    /// Where the toolkit draws the view's top left corner in its window, every transform in it; nil in no window, or where the
    /// toolkit's own conversion leaves the drawing out (`MountedElement.drawnFrame`).
    /// Design: docs/design/host/runtime.md#a-corner-in-the-window
    var cornerAsDrawn: Point? { get }

    /// What reads where the element stands changed outside a patch - a reading of its frame by key began or
    /// ended: its host follows where its view stands, or lets go, as it does once a patch is in.
    /// Design: docs/design/host/runtime.md#a-frame-read-by-key
    func viewFrameReadersChanged()

    /// Whether the element's view keeps a child that left - drawn where it stood, out of its layout - until that
    /// child's presentation is released.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    var keepsExits: Bool { get }

    /// How a page popped from the stack this view draws leaves - what its exit does, and on what law - where the
    /// view draws its own pages; nil where a toolkit's own stack moves them, or nothing does.
    /// Design: docs/design/host/tree.md#a-page-popped
    var poppedPageExit: (effect: HostTransitionEffect, law: MotionLaw)? { get }

    /// Whether this window draws its own sheets and moves one out as it closes: the tree keeps the sheet - the
    /// application's no more - until the window says it went.
    /// Design: docs/design/host/tree.md#a-sheet-closing
    var keepsClosingSheets: Bool { get }

    /// The tab the user selected on a tabbed view, which the tree may not say yet; nil where none.
    var selectedTabIndex: Int? { get }

    /// Whether a sidebar view shows its sidebar on screen; nil where the tree's word stands.
    var showsSidebar: Bool? { get }

    /// Whether this arrangement, in a sheet, shows `page`'s items on a bar at its top.
    /// Design: docs/design/host/pages.md#sheets
    func showsInASheetTheTopItems(of page: MountedElement) -> Bool
}

@_spi(Host) extension NativeElement {
    /// The element itself, where it is the view its layout places.
    public var placedView: (any PlacedView)? { self as? any PlacedView }

    /// No focus needs restoring on an element without a native responder.
    public func prepareToMove() -> (@MainActor (Bool) -> Void)? { nil }

    /// An element other than a scroller keeps no content clear.
    public var insetScroller: (any InsetScroller)? { nil }

    /// No tab selected apart from the tree.
    public var selectedTabIndex: Int? { nil }

    /// The sidebar as the tree says.
    public var showsSidebar: Bool? { nil }

    /// Each column shows its own page's, under a bar of its own.
    public func showsInASheetTheTopItems(of page: MountedElement) -> Bool { true }

    /// A view laying out no children sends none anywhere.
    public var travelingPlaces: TravelingPlaces? { nil }

    /// A view that lays nothing out by direction takes none.
    public func directionChanged() {}

    /// A view that shows no edge of its own has nothing to show.
    public func showScrollEdges(_ edges: [RoomSide: ScrollEdge]) {}

    /// A view that is no inset's layer draws no ground.
    public func showGround(_ ground: InsetGround?) {}

    /// Nothing of most views': a page's or a popover's.
    public func showBarEdges(_ edges: [RoomSide: BarEdge]) {}

    /// A view keeps no child that left: what it drops is gone at once.
    public var keepsExits: Bool { false }

    /// A stack whose pages its toolkit moves, or none.
    public var poppedPageExit: (effect: HostTransitionEffect, law: MotionLaw)? { nil }

    /// A window whose toolkit closes its sheets itself, or none.
    public var keepsClosingSheets: Bool { false }

    /// A view its holder's arrangement takes out has nothing more to let go.
    public func releasePresentation() {}

    /// A native half with no view on a page stands nowhere.
    public func frameNumbers() -> [Double]? { nil }

    /// The toolkit says no corner as it draws it.
    public var cornerAsDrawn: Point? { nil }

    /// And follows no frame.
    public func viewFrameReadersChanged() {}
}

/// The runtime's mounted tree: its root, its elements' numbers, and the animations its patches start.
/// Design: docs/design/host/tree.md#the-mounted-tree
@_spi(Host) @MainActor public final class MountedTree {
    /// The private drag under way in this tree, until its source, surface or native session ends.
    var localDrag: LocalDropSession?

    /// The scrollers keeping a chain's part: each lets it go once no chain reaches it (`letGoOfUnreachedChainParts`).
    var chainScrollers: [MountedElement] = []

    /// The mounted root; nil before the first message.
    public private(set) var root: MountedElement?

    /// Where a page's or a window's phase goes: the runtime's handlers, each rendered in its turn.
    var tellPhase: (Int32) -> Void = { _ in }

    /// Where what an element tells as a message changes it goes: the runtime's handlers, held while it applies.
    var raise: (_ handler: Int32, _ payload: [MemberValue]) -> Void = { _, _ in }

    /// Who hears that the element of a mount left: the runtime's frame readers, which follow it no more, and a split's
    /// sidebar slide, which stops where it stands.
    var left: (UInt64) -> Void = { _ in }

    /// What an element whose interaction program changed tells, with the program it had.
    var interactionChanged: (MountedElement, HostInteraction?) -> Void = { _, _ in }

    /// The runtime's line to the core.
    public let core: CoreLink

    /// The intake whose messages the tree applies; it hears of a drift.
    public let intake: PatchIntake

    /// The channels of the bound states the elements wear.
    public let stateChannels: StateChannels

    /// The animations the patches describe.
    public let describedMotions: DescribedMotions

    /// The properties the application reads as views show them.
    /// Design: docs/design/host/runtime.md#what-a-view-shows-read
    let shownReads = ShownReads()

    /// The animations of the layouts' places.
    public let travelingLayouts: TravelingLayouts

    /// The views kept as they leave, and the budget of them.
    public let exits = RetainedExits()

    /// The elements that came back where one of their authored identity left, each with the id that one is known
    /// by: the render's table, set before its patch is applied and read as an element is made.
    /// Design: docs/design/host/tree.md#the-same-view-coming-back
    public var returnsAs: [ElementID: ElementID] = [:]

    /// The presentation changes the renders carry, and what each waits for.
    public let changes: PresentationChanges

    /// The views a patch dropped and made under one key of a shared transition.
    public let shared = SharedPresentations()

    /// Called when a property animation starts, so the frame clock is held while it runs.
    public var onAnimation: () -> Void = {}

    /// Called when the space a room stands its content in turned, which a frame read from the safe area counts from.
    var spaceTurned: () -> Void = {}

    /// What the runtime writes out for its log: the running tally and the inspected passes.
    public private(set) var diagnostics: Diagnostics

    private let now: () -> Double
    private let reducesMotion: () -> Bool
    let makeNative: (MountedElement) -> any NativeElement
    private var nextMount: UInt64 = 0

    var scopedElements: [ElementID: Weak<MountedElement>] = [:]
    var movingScopedElements: [ElementID: MountedElement] = [:]

    /// Every element mounted, by its mount, and the elements presenting each state a frame carries, by its number:
    /// what a frame presents, with no walk of the tree.
    /// Design: docs/design/host/runtime.md#one-frame
    var frameCollectors: Set<UInt64> = []

    /// Delivers one coherent set per active owner, only when requested.
    public func reportFrameSets() {
        for mount in frameCollectors.sorted() {
            byMount[mount]?.object?.collectFrames()
        }
    }

    private var byMount: [UInt64: Weak<MountedElement>] = [:]

    /// The element of `mount`, while the tree holds it.
    func element(mount: UInt64) -> MountedElement? { byMount[mount]?.object }
    private var presenters: [Int32: Set<UInt64>] = [:]
    var dirtyCanvases: Set<UInt64> = []

    func drawCanvases(at time: Double) {
        guard !dirtyCanvases.isEmpty else { return }
        let mounts = dirtyCanvases.sorted()
        dirtyCanvases.removeAll(keepingCapacity: true)
        ProgramWrite.perform {
            for mount in mounts { byMount[mount]?.object?.drawCanvas(at: time) }
        }
    }

    /// The elements running a layout program, by the program's slot: what a cycle's worked-out slots name.
    /// Design: docs/design/host/layout.md#a-layout-program
    private var layouts: [UInt64: UInt64] = [:]

    /// The element running the layout program `slot` names, by its mount, where the program put its children
    /// somewhere new since the element last presented them; nil where none runs it or nothing moved.
    public func mount(ofLayout slot: UInt64) -> UInt64? {
        guard let mount = layouts[slot], let element = byMount[mount]?.object else { return nil }
        // A layout worked out again may say another size of its own, which its toolkit measures again.
        element.measuredAgainWhereItsSizeMoved()
        let moved = element.takeProgramPlaces(at: now(), reducesMotion: reducesMotion())
        if element.programBodiesMove { movingLayouts.insert(mount) } else { movingLayouts.remove(mount) }
        return moved ? mount : nil
    }

    /// `element`, laid out by its toolkit, takes its program's places now, in that layout pass - the children on
    /// their way from them stepped in the display's frames.
    /// Design: docs/design/host/layout.md#placed-in-the-pass
    func takePlaces(of element: MountedElement) {
        _ = element.takeProgramPlaces(at: now(), reducesMotion: reducesMotion())
        if element.programBodiesMove { movingLayouts.insert(element.mount) }
    }

    /// The layouts whose parameters one of `states` moved this frame, asked where they stand now: those whose
    /// children stand somewhere new, by mount, in order.
    /// Design: docs/design/host/layout.md#asked-in-the-hosts-frame
    public func layouts(movedBy states: Set<Int32>) -> [UInt64] {
        guard !states.isEmpty else { return [] }

        var moved: [UInt64] = []
        for mount in layouts.values.sorted() {
            guard let element = byMount[mount]?.object, element.layoutProgram?.place != nil,
                  let state = element.driven[.parameters]?.state, states.contains(state)
            else { continue }

            if element.takeProgramPlaces(at: now(), reducesMotion: reducesMotion()) { moved.append(mount) }
            if element.programBodiesMove { movingLayouts.insert(mount) } else { movingLayouts.remove(mount) }
        }
        return moved
    }

    /// The layouts that came to rest since they were last asked - no hand on their parameters, the parameters
    /// where they are going, every child at its place: what hears each, and where its parameters stand.
    /// Design: docs/design/host/layout.md#at-rest
    public func takeRestedLayouts() -> [(handler: Int32, parameters: [Double])] {
        var rested: [(handler: Int32, parameters: [Double])] = []
        for mount in layouts.values.sorted() {
            guard let element = byMount[mount]?.object else { continue }
            if let samples = element.cameToRest(), let handler = element.handler(.settled) { rested.append((handler, samples)) }
        }
        return rested
    }

    /// The elements whose children are on their way to the places a layout program gave them, by mount.
    private var movingLayouts: Set<UInt64> = []

    /// Whether a layout program's child is still on its way to its place: the display's frames go on for it.
    public var layoutBodiesMove: Bool { !movingLayouts.isEmpty }

    /// Steps every such child to the tree's time, and answers the elements whose children stand somewhere new, by
    /// mount, in order.
    /// Design: docs/design/host/layout.md#bodies
    public func stepLayoutBodies() -> [UInt64] {
        var moved: [UInt64] = []
        for mount in movingLayouts.sorted() {
            guard let element = byMount[mount]?.object else {
                movingLayouts.remove(mount)
                continue
            }
            if element.stepProgramPlaces(to: now()) { moved.append(mount) }
            if !element.programBodiesMove { movingLayouts.remove(mount) }
        }
        return moved
    }

    /// The elements the hand moved by themselves since the last frame, where no layout program places them, by
    /// mount.
    private var movedLocally: Set<UInt64> = []

    /// What the hand does to `element`'s own presentation changed: the layout program placing it steps its
    /// places at the next frame, and an element no program places is drawn again by its own transform.
    /// Design: docs/design/host/interaction.md#a-views-own-press-and-drag
    func movedLocally(_ element: MountedElement) {
        if let layout = element.programPlacing?.layout {
            layout.childrenMovedLocally = true
            movingLayouts.insert(layout.mount)
        } else {
            movedLocally.insert(element.mount)
        }
    }

    /// The elements the hand moved by themselves since this was last asked, by mount, in order.
    public func takeLocalMoves() -> [UInt64] {
        defer { movedLocally = [] }
        return movedLocally.sorted()
    }

    /// `element` runs the layout program `slot` names.
    func layoutStands(_ slot: UInt64, on element: MountedElement) { layouts[slot] = element.mount }

    /// No element runs the layout program `slot` names any more.
    func layoutLeft(_ slot: UInt64) {
        if let mount = layouts[slot] { movingLayouts.remove(mount) }
        layouts[slot] = nil
    }

    /// How many elements frames have visited, an element a visit: what says a frame costs what it touches, however
    /// large the tree.
    var frameVisits = 0

    /// Whether the patches applied since the last take changed what the windows' chrome is made of.
    /// Design: docs/design/host/pages.md#a-render-that-touches-the-chrome
    var chromeTouched = false

    /// Whether what the renders and the frames since the last take changed can move the size of a sheet's page.
    var sheetMeasured = false

    /// Whether a view declares a sheet.
    var holdsSheets: Bool { !sheets.isEmpty }

    /// The toolbars standing in content whose bar the patches applied since the last take changed, as touched.
    /// Design: docs/design/host/pages.md#a-toolbar-standing-in-content
    private var touchedToolbars: [MountedElement] = []

    /// The popovers their hosts could not show for want of their window, by mount.
    private var waitingPopovers: [UInt64: Weak<MountedElement>] = [:]

    /// The sheets the views declare, by mount: a window's presentation looks among them.
    private var sheets: [UInt64: Weak<MountedElement>] = [:]

    /// How many entries the tree's own indexes hold.
    var entries: Int {
        byMount.count + presenters.values.reduce(0) { $0 + $1.count } + layouts.count + movingLayouts.count
            + movedLocally.count + waitingPopovers.count + sheets.count
    }
    private var patchTime: Double?
    private(set) var languageDirection: LayoutDirection?
    private var dividerName: String?
    private var patchReducesMotion: Bool?

    /// Whether the message being applied is complete: an element it keeps holds only what it names.
    /// Design: docs/design/host/patches.md#a-complete-message
    private(set) var appliesCompleteMessage = false

    /// Whether the message being applied makes again what the tree showed - a complete one over a root, or
    /// another root in its place. Design: docs/design/host/motion.md#a-view-that-enters
    private(set) var remakes = false

    /// What the message being applied costs, while an inspector records or the tally is written; nil otherwise.
    var tally: ApplyTally?

    /// A tree whose elements' native halves `makeNative` makes, on `now`'s time.
    public init(
        core: CoreLink,
        intake: PatchIntake,
        stateChannels: StateChannels,
        describedMotions: DescribedMotions,
        travelingLayouts: TravelingLayouts,
        now: @escaping () -> Double,
        reducesMotion: @escaping () -> Bool,
        diagnostics: Diagnostics = .environment,
        makeNative: @escaping (MountedElement) -> any NativeElement
    ) {
        self.core = core
        self.intake = intake
        self.stateChannels = stateChannels
        self.describedMotions = describedMotions
        self.travelingLayouts = travelingLayouts
        self.now = now
        self.reducesMotion = reducesMotion
        self.makeNative = makeNative
        self.diagnostics = diagnostics
        changes = PresentationChanges(core: core)
        describedMotions.born = { [weak self] key in
            guard let self, let element = byMount[key.mount]?.object ?? shared.entry(run: key.mount)?.coming?.element
            else { return }
            changes.born(.described(key), on: element, inLayoutPass: patchTime == nil)
        }
        describedMotions.ended = { [weak self] key, end in self?.changes.ended(.described(key), as: end) }
        travelingLayouts.placing = { [weak self] mount in
            guard let self, let element = byMount[mount]?.object else { return }
            changes.placing(element)
        }
        travelingLayouts.born = { [weak self] mount in
            guard let self, let element = byMount[mount]?.object else { return }
            changes.born(.placed(mount), on: element, inLayoutPass: patchTime == nil)
        }
        travelingLayouts.ended = { [weak self] mount, end in self?.changes.ended(.placed(mount), as: end) }
        stateChannels.watching = { [weak self] state, run, lanes, crossing, news in
            self?.changes.heard(news, of: run, lanes: lanes, of: state, by: crossing)
        }
        changes.shown = { [weak self] state, root in self?.shownLanes(of: state, under: root) ?? [] }
        changes.standing = { [weak self] state in self?.stateChannels.standing(state) }
        changes.layouts = { [weak self] state, lanes, root in self?.layouts(runBy: state, lanes: lanes, under: root) ?? [] }
        shared.refused = { [weak self] element in self?.changes.refused(element) }
        // The first take starts the recording, so the log holds every pass from here on.
        if diagnostics.inspects { _ = core.takeInspectionLog() }
    }

    /// Applies a message's root `patch`, at one time for the whole message. A `complete` message makes a new root
    /// where it names another, and every element it keeps holds only what it names. While an inspector records, it is
    /// told what the apply cost; the diagnostic text hears of it too.
    /// Design: docs/design/host/patches.md#what-a-message-costs
    public func apply(_ patch: HostPatch, complete: Bool) {
        let previousPatchTime = patchTime
        let previousPatchReducesMotion = patchReducesMotion
        let previousTally = tally
        let previousComplete = appliesCompleteMessage
        let previousRemakes = remakes
        appliesCompleteMessage = complete
        remakes = root != nil && (complete || patch.replace)
        if remakes { exits.endAll(.detached) }
        if patchTime == nil {
            patchTime = now()
            shared.patchBegins()
        }
        if patchReducesMotion == nil { patchReducesMotion = reducesMotion() }
        let inspecting = core.inspecting
        tally = inspecting || diagnostics.tallies ? ApplyTally() : nil
        defer {
            if previousPatchTime == nil { shared.patchApplied() }
            if previousPatchTime == nil { letGoOfUnreachedChainParts() }
            if let tally {
                if inspecting, let generation = intake.generationBeingApplied {
                    core.inspected(tally, generation: generation)
                }
                diagnostics.applied(tally, began: patchTime ?? 0, core: core)
            }
            patchTime = previousPatchTime
            patchReducesMotion = previousPatchReducesMotion
            tally = previousTally
            appliesCompleteMessage = previousComplete
            remakes = previousRemakes
            consumersChanged()
        }

        var transfers: [(MountedElement, @MainActor (Bool) -> Void)] = []
        if !scopedElements.isEmpty {
            var views: [MountedElement] = []
            takeScopedElements(in: patch, standing: root, parent: nil, moving: &views)
            for view in views.sorted(by: { $0.mount < $1.mount }) {
                if let finish = view.native.prepareToMove() { transfers.append((view, finish)) }
            }
        }
        defer { movingScopedElements.removeAll(keepingCapacity: true) }
        if let root, holdsRoot(of: patch), !patch.replace {
            root.apply(patch)
        } else if root == nil || complete || patch.replace {
            root?.leave()
            root = MountedElement.make(patch, tree: self, parent: nil)
        } else {
            intake.drifted("a sparse message describes a root '\(patch.id)' the tree does not hold")
        }
        for (element, finish) in transfers {
            // A field standing hidden holds no keyboard. Design: docs/design/host/runtime.md#the-focus
            finish(element.lifecycle == .active && element.isEffectivelyEnabled && element.isShownThroughout)
        }
        LeftOutAmongViews.complain(in: root, after: patch)
    }

    /// A scoped subtree moving between parents arrives complete. Unchanged native setters stay quiet,
    /// including a web view's document source. The rest of the surrounding message can remain sparse.
    func applyTransfer(_ patch: HostPatch, to element: MountedElement) {
        let wasComplete = appliesCompleteMessage
        appliesCompleteMessage = true
        defer { appliesCompleteMessage = wasComplete }
        element.apply(patch)
        element.roomTakerCameOrWent(whole: true)
    }

    /// The view that moves as `element` does, going on under `patch`: an anchor's is the one it holds, which has the native view -
    /// nil where the patch makes another in its place.
    private static func movingView(_ element: MountedElement, under patch: HostPatch) -> MountedElement? {
        guard element.type == .anchor else { return element }
        guard let held = element.children.first, let next = patch.children.first,
              next.id == held.id, next.type == held.type, !next.replace else { return nil }
        return movingView(held, under: next)
    }

    /// Unlinks each kept element `patch` puts under another parent, `views` the ones to be readied for their native move.
    private func takeScopedElements(
        in patch: HostPatch, standing: MountedElement?, parent: MountedElement?, moving views: inout [MountedElement]
    ) {
        var current = standing
        if patch.scopedIdentity, !patch.replace, let kept = scopedElements[patch.id]?.object,
           kept.type == patch.type, kept.parent !== parent || parent == nil && standing == nil {
            movingScopedElements[patch.id] = kept
            if let view = Self.movingView(kept, under: patch) {
                travelingLayouts.moving(view)
                views.append(view)
            }
            // A declaring branch leaving a page's path goes from it here, before its former holder knows.
            if kept.holdsDeclarations { kept.declaringTurned() }
            kept.roomTakerCameOrWent(whole: true)
            kept.parent?.takeScopedChild(kept)
            current = kept
        }
        if patch.replace { current = nil }
        for child in patch.children {
            let previous = current?.held.first { $0.id == child.id }
            takeScopedElements(in: child, standing: previous, parent: current, moving: &views)
        }
    }

    /// Whether the root standing is the element `patch` describes, which a message can change; a message describing
    /// another can only be complete.
    public func holdsRoot(of patch: HostPatch) -> Bool {
        root.map { $0.id == patch.id && $0.type == patch.type } ?? false
    }

    /// `popover` waits for its window, which its host makes once the render stands.
    func wait(_ popover: MountedElement) {
        waitingPopovers[popover.mount] = Weak(popover)
    }

    /// The popovers waiting for their window, in the order they were made, forgotten as they are taken: a host
    /// tries each again once its windows stand after a render.
    /// Design: docs/design/host/pages.md#a-popover
    public func takeWaitingPopovers() -> [MountedElement] {
        defer { waitingPopovers = [:] }
        let taken = waitingPopovers.sorted { $0.key < $1.key }.compactMap(\.value.object)
        for popover in taken { popover.isMoving = false }
        return taken
    }

    /// Whether the patches applied since the last take changed what the windows' chrome is made of; forgotten as
    /// it is taken.
    public func takeChromeTouched() -> Bool {
        defer { chromeTouched = false }
        return chromeTouched
    }

    /// Whether a sheet's page may ask another size since the last take; forgotten as it is taken.
    func takeSheetMeasured() -> Bool {
        defer { sheetMeasured = false }
        return sheetMeasured
    }

    /// A patch changed what `toolbar` shows.
    func touched(toolbar: MountedElement) {
        if !touchedToolbars.contains(where: { $0 === toolbar }) { touchedToolbars.append(toolbar) }
    }

    /// The toolbars standing in content whose bar the patches applied since the last take changed - those still
    /// standing - each once; forgotten as they are taken.
    public func takeTouchedToolbars() -> [MountedElement] {
        defer { touchedToolbars = [] }
        return touchedToolbars.filter { $0.tree != nil }
    }

    /// The user's text size changed: every view's words stand at another size, so each layout's program measures its
    /// views again, and each view still in the tree forgets what it and the layouts around it measured.
    /// Design: docs/design/host/layout.md#the-users-text-size
    public func textSizeChanged() {
        let standing = byMount.keys.sorted().compactMap { byMount[$0]?.object }.filter { $0.lifecycle == .active }
        for layout in standing where layout.layoutProgram != nil { layout.saysItsMeasure() }
        for element in standing { element.native.invalidateMeasurements() }
    }

    /// Refreshes the dividers' spoken name when the language changes and lays the tree out again when its direction turns.
    /// Design: docs/design/host/layout.md#right-to-left
    public func followTheLanguagesDirection() {
        let name = core.controlWords.divider
        if let previous = dividerName, previous != name {
            for entry in byMount.values {
                if let divider = entry.object, divider.type == .splitDivider, divider.lifecycle == .active {
                    divider.native.applied(changed: [.accessibilityLabel], wasDescribed: true)
                }
            }
        }
        dividerName = name
        let direction = core.languageDirection
        guard direction != languageDirection else { return }
        languageDirection = direction
        root?.directionTurned(arrangingItself: true)
    }

    /// Presents one frame's batch to the elements it touched - found by their mount and by the states they present -
    /// deepest first, every write in it the program's.
    /// Design: docs/design/host/patches.md#program-write
    @discardableResult
    public func present(states: [Int32: CarriedForm], properties: [UInt64: Set<PropertyKey>]) -> FrameImpact {
        var properties = properties
        // A shared presentation's run draws every view drawn from it: its move, scale, opacity and corner.
        for mount in properties.keys.sorted() {
            guard let entry = shared.entry(run: mount) else { continue }
            properties[mount] = nil
            for wearer in entry.wearers {
                properties[wearer.mount, default: []].formUnion(SharedPresentations.drawn(by: wearer, of: entry))
            }
        }
        return ProgramWrite.perform {
            var touched = Set(properties.keys)
            for state in states.keys { touched.formUnion(presenters[state] ?? []) }
            return MountedElement.presentFrame(
                touched.sorted().compactMap { byMount[$0]?.object }, states: states, properties: properties)
        }
    }

    /// `element` is mounted: a frame finds it by its mount.
    func mounted(_ element: MountedElement) {
        byMount[element.mount] = Weak(element)
        if element.type == .sheet { sheets[element.mount] = Weak(element) }
    }

    /// The pages `window`'s sheets present, in the order they showed: a sheet's page is made as it shows - the
    /// arrangement an anchor there holds standing in its place.
    /// Design: docs/design/host/tree.md#a-window-shown
    public func presentedSheets(in window: MountedElement) -> [MountedElement] {
        sheets.values.compactMap(\.object)
            .compactMap { $0.enclosing(type: .window) === window ? $0.children.first : nil }
            .sorted { $0.mount < $1.mount }
            .compactMap(\.placed)
    }

    /// The pages of `window`'s sheets closing as the window moves them out, kept until it says they went.
    /// Design: docs/design/host/tree.md#a-sheet-closing
    public func closingSheets(in window: MountedElement) -> [MountedElement] {
        sheets.values.compactMap(\.object)
            .filter { $0.enclosing(type: .window) === window }
            .flatMap(\.retainedExits)
            .sorted { $0.mount < $1.mount }
            .compactMap(\.placed)
    }

    /// The layouts at `root` or under it whose program one of `lanes` of `state` runs, by mount, in order.
    func layouts(runBy state: Int32, lanes: Lanes, under root: UInt64) -> [MountedElement] {
        layouts.values.sorted().compactMap { byMount[$0]?.object }.filter { element in
            guard element.layoutProgram?.place != nil, let worn = element.driven[.parameters], worn.state == state,
                  worn.lane.map(lanes.holds) ?? true
            else { return false }
            return element.stands(under: root)
        }
    }

    /// The lanes of `state` shown by an element standing at `mount` or under it.
    func shownLanes(of state: Int32, under mount: UInt64) -> Lanes {
        var shown: Lanes = []
        for presenter in (presenters[state] ?? []).sorted() {
            guard let view = byMount[presenter]?.object, view.stands(under: mount) else { continue }
            for input in view.canvas?.program.inputs ?? [] where input.state == state {
                guard let lane = input.lane else { return .all }
                shown.formUnion(Lanes([lane]))
            }
            for worn in view.driven.values where worn.state == state && worn.direction != .in {
                guard let lane = worn.lane else { return .all }
                shown.formUnion(Lanes([lane]))
            }
        }
        return shown
    }

    func presents(_ element: MountedElement, _ states: [Int32], before: [Int32]) {
        for state in before {
            presenters[state]?.remove(element.mount)
            if presenters[state]?.isEmpty == true { presenters[state] = nil }
        }
        for state in states { presenters[state, default: []].insert(element.mount) }
    }

    /// `element` is the application's no more, with the states it presented: nothing awaits it, follows it or
    /// places it. One `kept` as it leaves is still found by its mount, its properties' motions running on, until
    /// it is `released`.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    func deactivated(_ element: MountedElement, presenting states: [Int32], kept: Bool) {
        if let localDrag, localDrag.source === element || localDrag.target === element {
            localDrag.cancel(in: self)
        }
        waitingPopovers[element.mount] = nil
        sheets[element.mount] = nil
        element.cells?.left()
        frameCollectors.remove(element.mount)
        presents(element, [], before: states)
        left(element.mount)
        if element.layoutProgram != nil { changes.left(element.mount) }
        travelingLayouts.remove(mount: element.mount)
        if !kept { released(element) }
    }

    /// Nothing of `element` is drawn any more: no frame finds it again.
    func released(_ element: MountedElement) {
        if scopedElements[element.id]?.object === element { scopedElements[element.id] = nil }
        frameCollectors.remove(element.mount)
        chainScrollers.removeAll { $0 === element }
        element.letGoOfItsEdges()
        byMount[element.mount] = nil
        describedMotions.remove(mount: element.mount)
    }

    /// The time the message being applied stands at, else now.
    var time: Double { patchTime ?? now() }

    /// Starts, retargets or cuts short the animation of `property` on the element `mount`.
    @discardableResult
    public func receiveProperty(
        mount: UInt64,
        property: PropertyKey,
        standing: MemberValue?,
        target: MemberValue?,
        law: MotionLaw?,
        landed: (() -> Void)? = nil,
        velocity: [Double] = []
    ) -> Bool {
        let started = describedMotions.receive(
            key: DescribedMotionKey(mount: mount, property: property),
            standing: standing,
            target: target,
            law: law,
            landed: landed,
            velocity: velocity,
            now: patchTime ?? now(),
            reducesMotion: patchReducesMotion ?? reducesMotion())
        onAnimation()
        return started
    }

    /// Where a running animation of `property` on the element `mount` stands now, and how fast; nil where none runs.
    func standingProperty(mount: UInt64, property: PropertyKey) -> (value: MemberValue, velocity: [Double])? {
        describedMotions.standing(of: DescribedMotionKey(mount: mount, property: property), now: time)
    }

    /// The value a running animation draws for `property` on the element `mount`.
    public func presentedPropertyValue(mount: UInt64, property: PropertyKey) -> MemberValue? {
        describedMotions.presentedValue(for: DescribedMotionKey(mount: mount, property: property))
    }

    func standingValue(for attachment: HostStateAttachment, from carried: CarriedForm) -> CarriedForm {
        stateChannels.standingValue(
            for: attachment, from: carried, now: patchTime ?? now(), reducesMotion: patchReducesMotion ?? reducesMotion())
    }

    /// Consumers of state channels came or went: settled once the message being applied is whole, at once outside
    /// one, so a consumer that leaves one element for another in one message keeps its channel.
    /// Design: docs/design/host/motion.md#state-channels
    func consumersChanged() {
        if patchTime == nil { stateChannels.settle() }
    }

    func allocateMount() -> UInt64 {
        precondition(nextMount < .max, "the mounted tree ran out of numbers")
        nextMount += 1
        return nextMount
    }

}
