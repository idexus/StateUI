// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One element of the mounted tree: the runtime's live instance of a described node.
/// Design: docs/design/host/tree.md#the-mounted-tree
@_spi(Host) @MainActor public final class MountedElement {
    /// The element's key.
    public let id: ElementID

    /// The element's node type.
    public let type: NodeType

    /// The element's instance number, which its animations are filed under.
    public let mount: UInt64

    /// The generation of the message that made it; nil for one made outside any message.
    public let madeIn: Int32?

    /// The shared measurement and input of this split, for the life of its mount.
    public private(set) lazy var splitPresentation: SplitPresentation? =
        type == SplitViewContract.nodeType ? SplitPresentation(self) : nil

    /// The element that holds this one.
    public private(set) weak var parent: MountedElement?

    /// The elements this one holds, in order - a grid's, a ZStack's and a custom layout's in the order they are
    /// drawn, by `zIndex`, ties in the order written.
    public private(set) var children: [MountedElement] = []

    /// What an arrangement of pages declares beside its pages - its actions, its menus - kept
    /// apart, so its children are its pages alone; nothing for any other element.
    /// Design: docs/design/host/tree.md#an-arrangements-slots
    public private(set) var slots: [MountedElement] = []

    /// Each child's place in the order the last arrangement wrote them - known before the children are made.
    private(set) var writingOrder: [ElementID: Int] = [:]

    /// The order the children were written in before the patch being applied wrote them anew: kept while they are
    /// reconciled, so a child leaving, or moving between the content and a private structure, is told by where it
    /// stood; nil otherwise.
    private(set) var formerWritingOrder: [ElementID: Int]?

    /// The properties the patches described.
    public private(set) var properties: [PropertyKey: MemberValue] = [:]

    /// The semantic key a menu or entry composes by across page levels, separate from its scoped element id.
    public private(set) var menuKey: HostMenuKey?

    /// Whether the element wraps its content: its first child as written is the content, standing for it - an
    /// inset's, a scope's - and its other children are its own (`wrappedContent`).
    public private(set) var wrapsContent = false

    /// The properties bound to states, by property.
    public private(set) var driven: [PropertyKey: HostStateAttachment] = [:]

    /// The states whose channel this element follows with no property showing them: each a consumer of its channel.
    /// Design: docs/design/host/motion.md#state-channels
    public private(set) var consumed: [HostStateAttachment] = []

    /// The layout program the element runs: the host says it the room, and reads where its children stand.
    /// Design: docs/design/host/layout.md#a-layout-program
    public private(set) var layoutProgram: HostLayoutProgram?

    var canvas: CanvasPresentation?
    var canvasDrawing: MemberValue?

    /// What the user's hand moves on the element: the numbers of states it holds, moves and lets go.
    /// Design: docs/design/host/interaction.md#the-hold
    public private(set) var interaction: HostInteraction?

    /// The handlers of the events the tree listens to, by event.
    public private(set) var events: [EventKey: Int32] = [:]

    /// How this element's children animate, as its patches said; nil while it says nothing.
    public private(set) var layoutMotion: HostLayoutMotion?

    /// Whether this page tree is shown, as its phases last told.
    public internal(set) var isPagePresented = false

    /// Whether a message making again what the tree showed made the element - a complete one after a drift, another
    /// root: it enters by no transition.
    public let isRemade: Bool

    /// Whether the element fades out on its way to being hidden, which it still stands shown for.
    public internal(set) var isFadingOut = false

    /// Whether this element was last told the focus stands in it.
    var reportedKeyboardVisible = false
    var reportedFocusWithin = false
    var reportedFocus = false

    /// Whether the pointer stands over the element's view, as its toolkit last told it.
    var pointerIsOver = false

    /// Where the pointer last moved to over the element's view, since it came over it; nil before a move.
    var pointerMovedTo: Point?

    /// The scroller an inset chain this element begins keeps its bands clear on (`placesChildren(by:)`), by its mount,
    /// as the scroller's one chain part.
    var chainScroller: UInt64?

    /// What each chain reaching this scroller keeps clear of it, by its first inset's mount: the scroller keeps the
    /// widest of them on each side as its one chain part.
    var chainContributions: [UInt64: ChainContribution] = [:]

    /// The edges this scroller showed last; nil while it shows none.
    var shownScrollEdges: [RoomSide: ScrollEdge]?

    /// The surfaces the chain this inset begins stands over content that scrolls not at all; nil over a scroller, and
    /// over content that shows nothing.
    var stillSurfaces: [RoomSide: [EdgeSurface]]?

    /// The ground this inset's layer shows; nil while it shows none.
    var shownGround: InsetGround?
    var groundOwner: UInt64?

    /// The layers this scroller, or the first inset over still content, had show a ground, by their mounts.
    var groundedLayers: Set<UInt64> = []

    /// Where the inset chain this element's holder last placed its children by stood: a chain standing otherwise
    /// has every holder below it on the path lay out again.
    var chainStood: InsetChainPlaces.Standing?

    /// The layout space a room stands its content in, as its host last said (`standsContent(in:)`); nil before any.
    var roomSpace: LayoutSpace?

    /// What this room last stood its content by; nil before any.
    var contentStood: ContentStanding?

    /// The edges this room's bars showed last; nil before any.
    var shownBarEdges: [RoomSide: BarEdge]?

    /// The measure a room's host lays its content's views out by, as it last said it keeps its scroller clear; nil
    /// before.
    var roomMeasure: (@MainActor (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size)?

    /// Whether a read of the element's frame came since its host last said where it stands.
    var frameReportDue = false

    /// Which of its two rectangles the application reads by key, and what its host last said of where it stands,
    /// kept while anything reads it (MountedElement+Frames.swift).
    var viewFrameReads = ViewFrameReads()
    var standingFrame: StandingFrame?

    /// The room the toolkit last laid the element out in, and where it put it in what holds it; nil before it
    /// said.
    var laidOutRoom: (width: Double, height: Double)?
    var laidOutCorner: Point?

    weak var cells: ItemHolders?
    var frameRequest: HostFrameRequest?
    var collectedFrames: CollectedFrames?
    /// Whether the layout placing the element only measures it: out of sight and reach, its size still taken.
    public internal(set) var measuringOnly = false

    private func participation(_ only: Bool) {
        guard measuringOnly != only else { return }
        measuringOnly = only
        native.applied(changed: [.isVisible, .isEnabled, .ignoresInput], wasDescribed: false)
        enablementTurned()
    }

    /// Where the layout program last put the children, as the element presents them, and the children it was asked
    /// for, by their mounts.
    private(set) var programPlaces: [HostPlacement] = []
    private(set) var programPlacedChildren: [UInt64] = []
    /// The room the places the element shows were asked in.
    private(set) var programPlacedRoom: Size?

    /// How the layout program's children are measured: the child the arithmetic names by its place among the views
    /// as written, measured by its native half - nought for a place no child stands at.
    private lazy var childMeasure: HostChildMeasure = { [weak self] place, width, height in
        guard let self, let child = children.first(where: { self.writingOrder[$0.id] == place }) else {
            return HostChildSize(size: .zero, firstBaseline: nil)
        }
        let answered = child.native.measured(width: width, height: height)
        programMeasured[place] = (width, height, answered)
        return answered
    }

    /// What each child last answered the layout program, by its place, in the room it was offered.
    private var programMeasured: [Int: (width: Double?, height: Double?, answered: HostChildSize)] = [:]

    /// Tells the layout program how its children are measured - and, told again, that one may measure otherwise.
    /// Design: docs/design/host/layout.md#a-layout-program
    func saysItsMeasure() {
        programMeasured.removeAll(keepingCapacity: true)
        layoutProgram?.measuredBy(childMeasure)
    }

    /// The nearest element from this one up that runs a layout program hears its views may measure otherwise.
    func measuredAgainForItsLayout() {
        var each: MountedElement? = self
        while let element = each {
            if element.layoutProgram != nil { return element.saysItsMeasure() }
            each = element.parent
        }
    }

    /// The element's toolkit laid its view out again, or sized it anew, with nothing the tree changed - a picture
    /// that arrived: the nearest layout program from this element up measures its views again in the display's
    /// next frame, where one it measured now measures otherwise - and hears nothing where each answers as it did.
    /// - Returns: the layout told, which measures otherwise itself; nil where none was.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    @discardableResult
    public func viewsSizedAnew(in runtime: HostRuntime) -> MountedElement? {
        var each: MountedElement? = self
        while let element = each, element.layoutProgram == nil { each = element.parent }
        guard let layout = each, layout.lifecycle == .active, layout.measuresOtherwise else { return nil }

        layout.saysItsMeasure()
        runtime.displayCycle.hold()
        return layout
    }

    /// Whether a child the layout program measured answers another size now, in the room it was offered then.
    private var measuresOtherwise: Bool {
        programMeasured.contains { place, last in
            guard let child = children.first(where: { writingOrder[$0.id] == place }) else { return false }
            return child.native.measured(width: last.width, height: last.height) != last.answered
        }
    }

    /// What the element shows of its program's answers: the children's bodies on their way.
    private(set) var programPresentation = LayoutProgramPresentation()

    /// What the element keeps to ask its layout program in its own frame, and whether the layout stood at rest
    /// when it was last asked.
    var programRequest = LayoutProgramRequest()
    var programRested = true

    /// What the user's hand does to the element's own presentation, and whether a child's changed since the
    /// element last stepped its program's places.
    /// Design: docs/design/host/interaction.md#a-views-own-press-and-drag
    var local = HandOffsetSprings()
    var childrenMovedLocally = false

    /// The view's own press as its effect is handed it, and where the hand took the view it holds by itself.
    var framedPress = FramedPress()
    var handOffset = HandOffset()
    var dragFrom = Point.zero
    var dragOrigin = Rect.zero

    /// Whether the element was told the hand holds it by its drag, `ViewContract.heldChanged`.
    var toldHeld = false

    /// The view's way out once the user threw it away, what its handlers are told when it is out, and how many
    /// of the runs they started have not ended yet.
    /// Design: docs/design/host/interaction.md#a-view-thrown-away
    var flight: DismissalFlight?
    var flownFrom: Rect?
    var dismissing: (way: ScreenDirection, velocity: Point)?
    var awaitedDismissals = 0

    /// How far from its place a press caught the view on its way out; nil once a hand moved it or let it go.
    var caught: Point?

    /// Where the element stands in its life: active until it leaves the tree.
    /// Design: docs/design/host/tree.md#leaving
    public private(set) var lifecycle = ElementLifecycle.active

    /// Whether the element's view goes on being drawn though it is the application's no more: it is kept as it
    /// leaves, or stands under one that is. What its native half reads as it is told to deactivate.
    public private(set) var staysDrawn = false

    /// The children kept as they leave, each drawn until its exit ends, and the order the element's views stand in
    /// with them - nil while it keeps none. Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    var retainedExits: [MountedElement] = []
    var presentedOrder: [MountedElement]?

    /// A window's run of a pointer's taps, its last tap; nil before one (`placeInRun(ofTapAt:time:measured:)`).
    var windowTapRun: TapRun?

    /// How many of the numbers its exit moves are still on their way; whether an element leaving above it took
    /// its exit over.
    var exitsRunning = 0
    var isAbsorbed = false

    /// Where each number its exit moves ends: what the view is drawn with once that number landed, until its release.
    var exitEnds: [PropertyKey: Double] = [:]

    /// Where its layout had placed it as it left, and - for a view come back as the one of its id was leaving -
    /// how that one was drawn then. Design: docs/design/host/tree.md#the-same-view-coming-back
    var exitPlace: Rect?
    var returned: Returned?

    /// Where each number of its transform the patch being applied changes stood as its last frame drew it, until the
    /// patch sets it moving; nil outside one. Design: docs/design/host/motion.md#a-shared-presentation-drawn-by-both
    var stoodAt: [PropertyKey: Double]?

    /// What its shared entry draws in front until it lands, and how many of the entry's numbers are on their way.
    var raisedByEntry: [RaisedChild] = []
    var entryRunsLeft = 0

    /// The shared presentation it is drawn from, and - kept for its partner - the numbers it stood at, with their
    /// speed, as it stopped being the application's.
    /// Design: docs/design/host/motion.md#a-shared-presentation-drawn-by-both
    var presentation: SharedPresentation?
    var standsAt: [PropertyKey: (value: Double, velocity: Double)] = [:]

    /// The id a view of the element's authored identity is known by as it comes back: the one its render said it
    /// returns as, else its own - a name is the same in every life.
    let returnID: ElementID

    /// Whether a view standing in the element may be thrown out of it: the room it leaves is this element's.
    private(set) var holdsDismissing = false

    /// A view standing in the element says a dismissal it did not, or says one no more. Kept out of the mount's
    /// own frame, which every level of the tree stacks.
    @inline(never)
    func dismissingChanged() {
        holdsDismissing = children.contains { $0.interaction?.drag?.dismissal != nil }
    }

    /// The element's program came after `before`: where it says a dismissal it did not, or says one no more, what
    /// holds the element is told.
    @inline(never)
    private func dismissalDeclared(after before: HostInteraction?) {
        if (before?.drag?.dismissal != nil) != (interaction?.drag?.dismissal != nil) {
            parent?.dismissingChanged()
        }
    }

    /// Where the element last showed the child at `place` of its program's places; nil where it shows none there.
    func programPlace(at place: Int) -> HostPlacement? {
        programPlaces.indices.contains(place) ? programPlaces[place] : nil
    }

    /// Whether a child is still on its way to the place the program gave it.
    var programBodiesMove: Bool { programPresentation.moves }

    /// Takes what the layout program answers now, at `now`; whether that changed what the element presents.
    /// Design: docs/design/host/layout.md#bodies
    func takeProgramPlaces(at now: Double, reducesMotion: Bool) -> Bool {
        guard let program = layoutProgram else { return false }

        // A view is the body it says itself, else the layout's for every child - a spring answering a change where
        // the layout says none.
        let bodies = value(LayoutElementContract.layoutBodies.token)
            .flatMap(LayoutBody.init(memberValue:)) ?? .onChange()
        childrenMovedLocally = false
        programPlacedChildren = children.map(\.mount)
        programPlacedRoom = laidOutRoom.map { Size(width: $0.width, height: $0.height) }
        let answer = askProgram(program) { bodies.host?.follows == true || programPresentation.childFollows }
            ?? program.answered()
        for (index, child) in children.enumerated() {
            child.participation(answer.children.indices.contains(index) && answer.children[index].target.measuringOnly)
        }
        let asked = programRequest.takeAsked()
        let left = asked.described.map {
            programPresentation.dropWays(of: $0, leftOutOf: answer, holdsChildren: !children.isEmpty)
        } ?? []
        let placed = programPresentation.take(
            answer, change: programRequest.change, moves: asked.moves, layoutBodies: bodies, locals: children.map(\.placedLocal),
            room: laidOutRoom.map { Size(width: $0.width, height: $0.height) }, at: now, reducesMotion: reducesMotion)
        if let sent = asked.described { tree?.changes.described(self, sending: sent, offWays: left) }
        tellEndedWays()
        return presents(placed)
    }

    /// Steps the children on their way to `now`; whether that changed what the element presents.
    func stepProgramPlaces(to now: Double) -> Bool {
        guard layoutProgram != nil, programPresentation.moves || childrenMovedLocally else { return false }

        childrenMovedLocally = false
        let placed = programPresentation.step(to: now, locals: children.map(\.placedLocal))
        tellEndedWays()
        return presents(placed)
    }

    /// Tells the changes that wait how each child's way they waited for ended.
    private func tellEndedWays() {
        for each in programPresentation.takeEndedWays() {
            tree?.changes.ended(.way(of: mount, each.way), as: each.arrived ? .rested : .interrupted)
        }
    }

    /// Takes the ways of the children the numbers of the change `sender` sent on their way.
    func ways(sentBy sender: Int) -> [PresentationChanges.Member] {
        programPresentation.ways(sentBy: sender).map { .way(of: mount, $0) }
    }

    /// Takes the way the child `key` is on for a change to wait for; nil where it stands at its place.
    func way(of key: Int) -> PresentationChanges.Member? {
        programPresentation.way(of: key).map { .way(of: mount, $0) }
    }

    /// Where `child`, one of the views the program places, is shown and where the program puts it, while the two
    /// differ: as every host stands them, turned about the layout's room where the run is placed right to left.
    /// Design: docs/design/host/layout.md#right-to-left
    func programTravel(of child: MountedElement) -> (standing: Rect, destination: Rect)? {
        guard layoutProgram != nil, let place = writingOrder[child.id], let room = laidOutRoom,
              let way = programPresentation.travel(at: place)
        else { return nil }
        let within = Rect(x: 0, y: 0, width: room.width, height: room.height)
        return (HostPlacements.stands(way.standing, in: within, direction: placementDirection),
                HostPlacements.stands(way.destination, in: within, direction: placementDirection))
    }

    private func presents(_ placed: [HostPlacement]) -> Bool {
        guard placed != programPlaces else { return false }
        programPlaces = placed
        windowTurned()
        return true
    }

    /// The width the program's own size was last asked in, and what it said; nil before any ask.
    private var saidSize: (width: Double?, size: Size?)?

    /// The size last handed to a host that writes it on the view (`writtenProgramSize`); nil where none was.
    var saidWritten: Size??

    /// The size the layout program says for the layout itself in the width offered, for the host's view to answer
    /// when it is measured; nil where the program says none and the layout takes the room it is given. The height
    /// it is handed is the tree's (`knownContentHeight`), never the toolkit's ask: one width has one answer.
    /// Design: docs/design/host/layout.md#a-known-height
    public private(set) lazy var programSize: @MainActor (_ width: Double?) -> Size? = { [weak self] width in
        guard let self else { return nil }
        let said = programSizeNow(width)
        saidSize = (width, said)
        return said
    }

    /// What the program says for the layout's own size in `width` and the height the tree knows now, kept nowhere.
    func programSizeNow(_ width: Double?) -> Size? {
        layoutProgram?.measure?(width, knownContentHeight)
    }

    /// Has the toolkit measure the layout again where its program now says another size than it last answered - in
    /// the width asked then, and the height the tree knows now - or than the size last written on its view.
    func measuredAgainWhereItsSizeMoved() {
        let asked = saidSize.map { programSizeNow($0.width) != $0.size } ?? false
        let written = saidWritten.map { writtenProgramSizeNow() != $0 } ?? false
        guard asked || written else { return }
        saidSize = nil
        saidWritten = nil
        native.invalidateMeasurements()
    }

    /// Where a sidebar view last said its sidebar stands, and onto which state; nil before it said.
    var reportedOverlays: (attachment: HostStateAttachment, over: Bool)?

    /// A drag between views over the element's view, as the element tells it.
    var dragOver = DragOver()

    /// What the view's own drag under way was offered with, and whether it carries a value of the application's; nil while none is.
    var ownDrag: (offer: DragAndDropOffer, carriesValue: Bool)?

    /// The hand over the element, where it is a layout a hand moves.
    var handReading = HandReading()

    /// What the hand said since the last frame, the moves between two frames as one, waiting for the next.
    var handOutbox: [HandReading.Report] = []

    /// Two fingers over the element, where it is a layout they move, and what they said since the last frame.
    var fingersReading = FingersReading()
    var pinchOutbox: [FingersReading.Report] = []

    /// A wheel turned as a pinch over the element, while one is under way.
    var wheelPinch = WheelPinch()

    /// A press on the view as a button takes it, while the view hears taps.
    var buttonPress = ButtonPress()

    /// Whether the view's own drag took the press under way: a tap its toolkit tells after it is none.
    var tapTaken = false

    /// Whether the hand over the layout took the presses in it, in the touch under way.
    var handTookPresses = false

    /// A press dragged with ⌥/Alt over the element, read as two fingers, while one is under way.
    var mirroredFingers = MirroredFingers()

    /// How far the pinch heard on the element has spread since it began - what it tells, as a pan tells its totals;
    /// nil while none is under way.
    var pinchFromStart: Double?

    /// How far the two fingers heard on the element have turned since they began, in degrees; nil while they are not.
    var rotationFromStart: Double?

    /// How far the pan heard on the element has come since it began, as it last told.
    var panFromStart = Point(x: 0, y: 0)

    /// Whether a pan heard on the element is under way: begun, and not yet ended or cancelled.
    var panUnderWay = false

    /// The runs of input taken away from the element while their platform's goes on: heard no more until each ends.
    /// Design: docs/design/host/interaction.md#a-hand-taken-away
    var takenAway: Set<HeardGesture> = []

    /// How fast the pan, the pinch and the rotation heard on the element go (`GestureVelocity`).
    var panVelocity = GestureVelocity()
    var pinchVelocity = GestureVelocity()
    var rotationVelocity = GestureVelocity()

    /// The toolkit's half of the element.
    public private(set) var native: (any NativeElement)!

    /// Whether the last patch changed the element's children - one added, moved, taken away or changed.
    public private(set) var childrenChanged = false

    /// Whether the patch last applied asks the element to arrange its children again: a new arrangement, a child made
    /// anew or drawn by the element, a page's own values - its title on a tab - a child's place, size or drawing
    /// order changed; not a change inside a child that stands where it stood.
    /// Design: docs/design/host/tree.md#a-patch-arranges-what-moved
    public private(set) var childrenNeedArranging = false

    /// The one the host keeps for this element as a child another's view draws, once one was asked for.
    var keptChild: HostChild?

    private(set) weak var tree: MountedTree?
    private var wornStates: [Int32] = []
    private var presentedStates: [Int32] = []
    private var drivenValues: [PropertyKey: CarriedForm] = [:]

    /// The driven properties a state the control is in sets: shown as set, their channels going on beneath.
    /// Design: docs/design/views/styles.md#a-state-over-a-binding
    private var covered: Set<PropertyKey> = []
    private var created = false
    private var described = false

    /// Whether this popover is on its way to a view made anew (`showsAnew`).
    var isMoving = false

    /// How many elements are alive: those the tree holds, and any a host still holds after the tree dropped it.
    /// Design: docs/design/host/conformance.md#nothing-left-behind
    public private(set) static var liveCount = 0

    /// The element `patch` describes under `parent`, made, then applied with its children: the frame that made it is
    /// gone before they are.
    /// Design: docs/design/host/runtime.md#the-mounts-stack
    static func make(_ patch: HostPatch, tree: MountedTree, parent: MountedElement?) -> MountedElement {
        let element = MountedElement(patch, tree: tree, parent: parent)
        if patch.scopedIdentity { tree.scopedElements[element.id] = Weak(element) }
        element.apply(patch)
        if !element.isRemade { tree.shared.made(element) }
        return element
    }

    private init(_ patch: HostPatch, tree: MountedTree, parent: MountedElement?) {
        Self.liveCount += 1
        id = patch.id
        returnID = tree.returnsAs[patch.id] ?? patch.id
        type = patch.type
        menuKey = patch.menuKey
        self.tree = tree
        self.parent = parent
        isRemade = tree.remakes
        mount = tree.allocateMount()
        madeIn = tree.intake.generationBeingApplied
        native = nil
        tree.mounted(self)
        madeOrLeftByRender()
        // A toolbar made shows what it holds from its first frame: one made holding nothing is hidden before it is
        // drawn. Design: docs/design/host/pages.md#a-toolbar-standing-in-content
        if type == .toolbar { tree.touched(toolbar: self) }
        made = patch
        native = tree.makeNative(self)
        made = nil
        tree.tally?.made += 1
    }

    isolated deinit {
        Self.liveCount -= 1
    }

    /// The patch the element is made from while its native half is made - what a toolkit making another control of
    /// what the element holds reads (`ControlReports.made`); nil after.
    public private(set) var made: HostPatch?

    /// Applies a patch of this element. The tree is made and applied by recursion - an element, then its children -
    /// through this frame, kept small: the element's own work is done in steps that return before its children are.
    /// Design: docs/design/host/runtime.md#the-mounts-stack
    public func apply(_ patch: HostPatch) {
        guard let tree else { return }

        tree.changes.applying(self)
        let applying = received(patch, tree: tree)
        if case .unchanged = patch.children {} else { willShowAnew() }
        childrenApplied(patch.children, tree: tree)
        settled(patch, applying, tree: tree)
        if childrenChanged { showsAnew() }
    }

    /// `patch`, of a complete message, as this element takes it: a property, a handler or a tie it does not name is
    /// one the element no longer has.
    /// Design: docs/design/host/patches.md#a-complete-message
    private func completed(_ patch: HostPatch) -> HostPatch {
        var whole = patch
        whole.clearedProperties = Set(patch.clearedProperties)
            .union(properties.keys.filter { patch.properties[$0] == nil }).sorted()
        if patch.frames == nil, frameRequest != nil { whole.frames = .replace(nil) }
        if patch.events == nil, !events.isEmpty { whole.events = .replace([:]) }
        if patch.driven == nil, !driven.isEmpty { whole.driven = .replace([:]) }
        if patch.consumed == nil, !consumed.isEmpty { whole.consumed = .replace([]) }
        if patch.layout == nil, layoutProgram != nil { whole.layout = .clear }
        if patch.canvas == nil, canvas != nil { whole.canvas = .clear }
        if patch.interaction == nil, interaction != nil { whole.interaction = .clear }
        if patch.wrapsContent == nil, wrapsContent { whole.wrapsContent = false }
        return whole
    }

    /// What applying a patch carries from before the children to after them: when a scene began, the pages shown,
    /// the properties that changed and the values they stood at.
    private final class Applying {
        let sceneBegan: ContinuousClock.Instant?
        let previouslyShown: [MountedElement]
        let changed: Set<PropertyKey>
        let received: Set<PropertyKey>
        let standing: [PropertyKey: MemberValue]
        let untouched: Bool

        init(
            sceneBegan: ContinuousClock.Instant?, previouslyShown: [MountedElement], changed: Set<PropertyKey>,
            received: Set<PropertyKey>, standing: [PropertyKey: MemberValue], untouched: Bool
        ) {
            self.sceneBegan = sceneBegan
            self.previouslyShown = previouslyShown
            self.changed = changed
            self.received = received
            self.standing = standing
            self.untouched = untouched
        }
    }

    /// The patch's own values taken: its properties, events, driven states and motion, before its children.
    @inline(never)
    private func received(_ patch: HostPatch, tree: MountedTree) -> Applying {
        // Design: docs/design/host/runtime.md#the-mounts-stack
        let patch = tree.appliesCompleteMessage ? completed(patch) : patch
        if let key = patch.menuKey { menuKey = key }
        // A view turning into a wrapper, or out of one, moves its room's content path and the page's declarations.
        let roleTurned = patch.wrapsContent.map { $0 != wrapsContent } ?? false
        if let wraps = patch.wrapsContent { wrapsContent = wraps }
        if roleTurned { contentRoleTurned() }
        let sceneBegan: ContinuousClock.Instant? = tree.tally != nil && patch.type == .scene ? .now : nil
        tree.tally?.nodes += 1

        let previouslyShown = isPagePresented ? shownChildren : []
        let heardPull = hearsPull
        // A complete message names what stands as well as what changed: only what it names otherwise is a change.
        // Design: docs/design/host/patches.md#a-complete-message
        let complete = tree.appliesCompleteMessage
        var changed = Set(patch.clearedProperties)
        changed.formUnion(patch.properties.keys.filter { !complete || properties[$0] != patch.properties[$0] })
        if let before = inheritedBeforeMove {
            inheritedBeforeMove = nil
            if before.enabled != (parent?.isEffectivelyEnabled ?? true) { changed.insert(.isEnabled) }
            if inheritsDirection, before.direction != layoutDirection { changed.insert(.layoutDirection) }
        }
        if changed.contains(.items) { cells?.recordsWillChange() }
        switch patch.driven {
        case .replace(let replacement, let covered)?:
            let named = Set(driven.keys).union(replacement.keys)
            changed.formUnion(named.filter { !complete || driven[$0] != replacement[$0] })
            changed.formUnion(cover(covered))
        case .cover(let covered)?:
            changed.formUnion(cover(covered))
        case nil:
            break
        }

        // Nothing of an element being made runs to be cut short: it receives what it animates and what a state drives,
        // whose channel its first reading opens.
        var bound: Set<PropertyKey> = []
        if case .replace(let driven, _) = patch.driven { bound = Set(driven.keys) }
        let received = described ? changed : changed.filter { patch.describedMotions[$0] != nil || bound.contains($0) }
        let standing = Dictionary(uniqueKeysWithValues: received.compactMap { property in
            standingValue(property, target: patch.properties[property]).map { (property, $0) }
        })
        let moved = changed.filter { Self.transformProperties.contains($0) && driven[$0] == nil }
        stoodAt = !described ? nil : moved.reduce(into: [:]) { stood, property in
            let drawn = tree.presentedPropertyValue(mount: mount, property: property) ?? properties[property]
            stood[property] = (drawn ?? identity(of: property))?.number
        }

        for property in patch.clearedProperties {
            properties[property] = nil
        }

        for (property, value) in patch.properties {
            properties[property] = value
        }
        // A patch that says something of the element or of its children is one a change's layout pass places.
        if case .unchanged = patch.children, changed.isEmpty, patch.layout == nil {} else {
            tree.changes.reached(self, describesLayout: patch.layout != nil)
        }

        if case .replace(let request) = patch.frames {
            let changedScope = frameRequest?.collects != request?.collects
            if changedScope { collectedFrames = nil }
            let keptPlace = frameRequest?.preserveItem == true
            frameRequest = request
            if keptPlace, request?.preserveItem != true { cells?.placeIsKeptNoMore() }
            if request?.items == nil { cells?.nobodyHearsWhatShows() }
            if request?.collects != nil || request?.items != nil || request?.preserveItem == true {
                tree.frameCollectors.insert(mount)
            } else {
                tree.frameCollectors.remove(mount)
            }
            if changedScope { refreshCollectedReaders() }
        }
        var eventsReplaced = false
        if case .replace(let events) = patch.events {
            let heardHeld = handler(.heldChanged) != nil
            self.events = events
            eventsReplaced = true
            heldHeardAnew(heardBefore: heardHeld, in: tree)
        }

        if case .replace(let driven, _) = patch.driven {
            self.driven = driven
            drivenValues = drivenValues.filter { driven[$0.key] != nil }
        }
        if let change = patch.canvas {
            switch change {
            case .replace(let program):
                canvas = CanvasPresentation(program)
                tree.dirtyCanvases.insert(mount)
            case .clear:
                canvas = nil
                canvasDrawing = nil
                tree.dirtyCanvases.remove(mount)
            }
        }
        if patch.driven != nil || patch.canvas != nil {
            let inputs = canvas?.program.inputs.map(\.state) ?? []
            let presented = (driven.values.filter { $0.direction != .in }.map(\.state) + inputs).sorted()
            if presented != presentedStates {
                tree.presents(self, presented, before: presentedStates)
                presentedStates = presented
            }
        }
        if case .replace(let followed) = patch.consumed { self.consumed = followed }
        switch patch.layout {
        case .replace(let program)?:
            let stood = layoutProgram?.slot == program.slot
            if !stood {
                if let before = layoutProgram { tree.layoutLeft(before.slot) }
                tree.layoutStands(program.slot, on: self)
            }
            layoutProgram = program
            // The room the toolkit laid it out in stands: a program that came since is told it; a layout come
            // since, how its children are measured; and its own size, said otherwise, is measured again.
            if !stood { saysItsMeasure() }
            if let room = laidOutRoom { program.layOut(room.width, room.height) }
            measuredAgainWhereItsSizeMoved()
        case .clear?:
            if let before = layoutProgram { tree.layoutLeft(before.slot) }
            // Its children come to no place of its own any more: a change that waits for them hears so.
            tree.changes.left(mount)
            layoutProgram = nil
            programPlaces = []
            for child in children { child.participation(false) }
            programPlacedChildren = []
            programPresentation = LayoutProgramPresentation()
        case nil:
            break
        }
        if let update = patch.interaction {
            let before = interaction
            if case .replace(let program) = update { interaction = program } else { interaction = nil }
            tree.interactionChanged(self, before)
            localInteractionChanged(in: tree)
            dismissalDeclared(after: before)
        }
        wear(driven)
        // A state followed with no property has no view to read it: its channel opens here.
        if patch.consumed != nil {
            for attachment in consumed {
                if let carried = tree.core.value(for: attachment) { _ = tree.standingValue(for: attachment,
                    from: carried) }
            }
        }
        for (property, attachment) in driven where attachment.direction != .in {
            drivenValues[property] = tree.core.value(for: attachment)
        }
        // What hears the pull changed: the offer its view is given follows (`offeredRefresh`).
        if hearsPull != heardPull { changed.insert(.isRefreshEnabled) }

        if let motion = patch.layoutMotion {
            self.layoutMotion = motion
            // The application says its motion once; every layout that says none animates under it.
            if type == .application { tree.travelingLayouts.applicationLaw = motion.law }
        } else if tree.appliesCompleteMessage {
            // A complete message that says no motion says the inherited one.
            self.layoutMotion = nil
        }

        if case .unchanged = patch.children { childrenChanged = false } else { childrenChanged = true }
        if described, !changed.isEmpty || eventsReplaced { changedByRender(changed) }
        if !changed.isDisjoint(with: Self.knownHeightSources) { knownHeightMoved() }

        // A child a new arrangement names for its order alone: nothing of it changed - the hand's program included,
        // which the native half takes as it is applied.
        let untouched = described && changed.isEmpty && !eventsReplaced && patch.layoutMotion == nil && !childrenChanged
            && patch.wrapsContent == nil
            && patch.interaction == nil && patch.canvas == nil
        return Applying(
            sceneBegan: sceneBegan, previouslyShown: previouslyShown, changed: changed, received: received,
            standing: standing, untouched: untouched)
    }

    /// The children the patch arranges or changes, made or applied.
    private func childrenApplied(_ children: HostChildrenUpdate, tree: MountedTree) {
        switch children {
        case .unchanged:
            childrenNeedArranging = false

        case .arranged(let childPatches):
            let (declaringBefore, words, stood) = (declaringOnItsPath, scrollEdgeWords, arrangedChildren.map(\.mount))
            formerWritingOrder = writingOrder
            defer { formerWritingOrder = nil }
            writingOrder = Dictionary(childPatches.enumerated().map { ($1.id, $0) }) { first, _ in first }
            arrange(childPatches, tree: tree)
            if declaringOnItsPath != declaringBefore { declaringTurned() }
            if scrollEdgeWords != words { scrollEdgeWordsTurned() }
            childrenNeedArranging = true
            heldTurned(measures: arrangedChildren.map(\.mount) != stood)
            // Other children stand at the places a layout program measures by.
            measuredAgainForItsLayout()

        case .changed(let childPatches):
            for childPatch in childPatches {
                applied(childPatch, tree: tree)
            }
            // A child made anew in its place, or turned into a view wrapping its content, is another on the way.
            if childPatches.contains(where: { $0.replace || $0.wrapsContent != nil }) { heldTurned(measures: true) }
            childrenNeedArranging = childPatches.contains(where: asksArranging)
            // A child that may measure otherwise is measured again by the layout program placing it.
            if childrenNeedArranging { measuredAgainForItsLayout() }
        }
    }

    /// What this view holds turned. Where other views stand in it than stood, `measures`, it and every layout around it
    /// measure again - but a list, whose size never follows its rows, and an arrangement, which takes its room; a word
    /// said on it alone measures nothing. Each chain and the room seeking its scroller through it looks again.
    /// Design: docs/design/host/layout.md#measured-once
    private func heldTurned(measures: Bool) {
        if measures, described, type != .itemsView, !isArrangement { native.invalidateMeasurements() }
        if measures { measureMoved() }
        chainScrollerTurned()
    }

    /// Whether `childPatch` asks this element to arrange its children again (`childrenNeedArranging`).
    private func asksArranging(_ childPatch: HostPatch) -> Bool {
        let ownValues = !childPatch.properties.isEmpty || !childPatch.clearedProperties.isEmpty
        if childPatch.replace || childPatch.driven != nil || childPatch.layoutMotion != nil || childPatch.wrapsContent != nil
            || NodeType.pageTypes.contains(childPatch.type) && ownValues {
            return true
        }
        let child = children.first { $0.id == childPatch.id } ?? slots.first { $0.id == childPatch.id }
        guard let child, child.native.presentsView else { return true }
        // What its measure reads may size it anew - its words - as its place, size and drawing order move it.
        return childPatch.properties.keys.contains { !Self.unmeasuredProperties.contains($0) }
            || childPatch.clearedProperties.contains { !Self.unmeasuredProperties.contains($0) }
    }

    /// A child the patch names among those it has, applied - or made again where it is replaced.
    private func applied(_ childPatch: HostPatch, tree: MountedTree) {
        // A new child arrives only in an arranged list; a sparse list naming a stranger drifted.
        let isSlot = self.isSlot(childPatch)
        guard let index = (isSlot ? slots : children).firstIndex(where: { $0.id == childPatch.id }) else {
            tree.intake.drifted("a patch names child '\(childPatch.id)' that '\(id)' does not have")
            return
        }
        let child = isSlot ? slots[index] : children[index]

        if child.type == childPatch.type, !childPatch.replace {
            child.apply(childPatch)
        } else if childPatch.replace {
            // Another kind of view of the same id: the one it replaces is its partner, kept for it where it can be.
            let presented = presentedChildren
            let keyed = !tree.remakes && tree.shared.dropped(child)
            if !child.awaitsPartner(in: self, holdingAKey: keyed) { child.leave() }
            let anew = MountedElement.make(childPatch, tree: tree, parent: self)
            if isSlot { slots[index] = anew } else { children[index] = anew }
            orderPresented(after: presented)
            changedByRender([])
        } else {
            tree.intake.drifted(
                "a patch describes '\(childPatch.id)' as \(childPatch.type) where '\(id)' holds \(child.type)")
        }
    }

    /// The patch's changes told to the native half, its children in place: each property, the stacking, the
    /// enablement and the direction, the frames read and the pages presented.
    @inline(never)
    private func settled(_ patch: HostPatch, _ applying: Applying, tree: MountedTree) {
        stoodAt = nil
        let changed = applying.changed
        for property in applying.received.sorted() {
            let hasDrivenPresentation = driven[property].map { $0.direction != .in } ?? false
            tree.receiveProperty(
                mount: mount,
                property: property,
                standing: applying.standing[property],
                target: resolvedValue(property) ?? identity(of: property),
                law: hasDrivenPresentation || !native.animates(property)
                    ? nil
                    : patch.describedMotions[property]?.law)
        }

        if restack(), described { reorderedByRender() }
        if changed.contains(.isEnabled), described { enablementTurned() }
        if changed.contains(.layoutDirection) {
            directionTurned(arrangingItself: false, carried: described)
        } else if !described {
            native.directionChanged()
        }
        // Made in a disabled branch, it presents an `isEnabled` it never wrote; a page made under an arrangement's
        // ground, a `background` it never wrote; untouched, it presents nothing.
        var presenting = changed
        if !described, parent?.isEffectivelyEnabled == false { presenting.insert(.isEnabled) }
        if presenting.contains(.isEnabled) { presenting.formUnion(followingEnablement) }
        if !described, type == .page, value(.background) == nil, pageBackground != nil { presenting.insert(.background) }
        // The chain its path reaches stands otherwise, its first row still. Design: docs/design/host/motion.md#a-room-the-safe-area-turned
        if changed.contains(.ignoresSafeArea), described { ignoredEdgeTurned() }
        if changed.contains(.clipsContent), described { windowTurned() }
        if changed.contains(.isVisible), described, insetBandTurned() { tree.chromeTouched = true }
        if type == ScrollEdgeContract.nodeType, described, !changed.isEmpty { parent?.scrollEdgeWordsTurned() }
        if changed.contains(.background), described { pageGroundTurned() }
        // Its value taken away or given to another surface takes the native source away, and with it the call that would end its drag.
        if described, tree.appliesCompleteMessage || changed.contains(ViewContract.localDragScope.token) { cancelUnownedDrag() }
        if !applying.untouched { native.applied(changed: presenting, wasDescribed: described) }
        if described, changed.contains(ZStackContract.localDropScope.token) { for child in held { child.localReceiverTurned() } }
        described = true
        reconcilePresentation(from: applying.previouslyShown)

        if let sceneBegan = applying.sceneBegan {
            tree.tally?.scenes[patch.id, default: .zero] += ContinuousClock.now - sceneBegan
        }
    }

    /// Tells the element's handler of `event` as a phase, rendered in its turn before what comes after it.
    func tellPhase(_ event: EventKey) {
        guard let handler = handler(event) else { return }
        tree?.tellPhase(handler)
    }

    /// Reconciles a complete child arrangement by key - an arrangement of pages keeping its slots apart.
    private func arrange(_ patches: [HostPatch], tree: MountedTree) {
        let (before, pagesBefore) = (held, children)
        let presented = presentedChildren
        let previous = Self.byId(before)
        var children: [MountedElement] = []
        var slots: [MountedElement] = []

        // The children first, then the pages kept apart, each in its order.
        for patch in patches where !isSlot(patch) {
            children.append(mounted(patch, continuing: previous[patch.id], tree: tree))
        }
        for patch in patches where isSlot(patch) {
            slots.append(mounted(patch, continuing: previous[patch.id], tree: tree))
        }
        self.children = children
        self.slots = slots
        dismissingChanged()
        takeBack(children, heldBefore: before)
        leave(before, pages: pagesBefore, presented: presented)
        if described { arrangedByRender(from: before) }
    }

    /// `elements` by their identity, the first of two that share one.
    @inline(never)
    private static func byId(_ elements: [MountedElement]) -> [ElementID: MountedElement] {
        Dictionary(elements.map { ($0.id, $0) }) { first, _ in first }
    }

    /// Whether `patch` describes a page this arrangement keeps apart.
    private func isSlot(_ patch: HostPatch) -> Bool {
        holdsSlotsApart && NodeType.arrangementSlotTypes.contains(patch.type)
    }

    /// The child `patch` describes: `standing` applied where it is the same kind of element, made anew otherwise.
    private func mounted(_ patch: HostPatch, continuing standing: MountedElement?, tree: MountedTree) -> MountedElement {
        let source = patch.scopedIdentity ? tree.movingScopedElements[patch.id] : nil
        if let child = standing ?? source, child.type == patch.type, !patch.replace {
            child.parent = self
            // Kept and described whole: from another parent, or gone and back within the one message.
            if child === source || patch.scopedIdentity && !tree.appliesCompleteMessage { tree.applyTransfer(patch, to: child) }
            else { child.apply(patch) }
            return child
        }

        return MountedElement.make(patch, tree: tree, parent: self)
    }

    /// What a kept element going to another parent had from the one before: what it takes from the new one is told only where it
    /// is another.
    private var inheritedBeforeMove: (enabled: Bool, direction: LayoutDirection)?

    /// Unlinks a scoped child before either branch applies its new arrangement.
    func takeScopedChild(_ child: MountedElement) {
        child.inheritedBeforeMove = (isEffectivelyEnabled, layoutDirection)
        children.removeAll { $0 === child }
        slots.removeAll { $0 === child }
        presentedOrder?.removeAll { $0 === child }
    }

    /// Whether this element is an arrangement of pages, whose children are its pages alone.
    private var holdsSlotsApart: Bool { NodeType.arrangements.contains(type) }

    /// Everything this element holds: its children, then its slots.
    var held: [MountedElement] { children + slots }

    /// Puts a grid's or a ZStack's children in the order they are drawn: by `zIndex`, ties in the order
    /// written. Answers whether the order moved.
    /// Design: docs/design/host/layout.md#drawing-order
    @discardableResult
    private func restack() -> Bool {
        guard Self.layered.contains(type), children.count > 1 else { return false }

        let drawnBefore = { (lhs: MountedElement, rhs: MountedElement) -> Bool in
            let (lower, upper) = (lhs.zIndex, rhs.zIndex)
            if lower != upper { return lower < upper }
            return (self.writingOrder[lhs.id] ?? .max) < (self.writingOrder[rhs.id] ?? .max)
        }
        guard zip(children, children.dropFirst()).contains(where: { drawnBefore($1, $0) }) else { return false }
        children.sort(by: drawnBefore)
        return true
    }

    /// The direction this element lays out in turned: it and every element under it that inherits the direction
    /// hear it, and every layout among them arranges its children again, the element itself when its patch will not.
    /// Design: docs/design/host/layout.md#right-to-left
    func directionTurned(arrangingItself: Bool, carried: Bool = false) {
        native.directionChanged()
        if type == .rectangle, case .numbers? = presented(.cornerRadius) { native.presentFrame([.cornerRadius]) }
        // A custom layout's run stands in its direction: presented again, it turns with it.
        if !ownPlacementProperties.isEmpty { native.presentFrame(ownPlacementProperties) }
        // A turn a patch said carries every layout under it to its new places, as it carries the turned one.
        if arrangingItself, !children.isEmpty {
            if carried { configureLayoutMotion() }
            native.arrangeChildren()
        }
        // Everything it holds: an arrangement's insets and declarations stand apart from its pages.
        for child in held where child.inheritsDirection {
            child.directionTurned(arrangingItself: true, carried: carried)
        }
        // The sides a start and an end name turned: the content may run under others.
        (isRoom ? self : roomOfContent)?.contentPathTurned()
    }

    /// Whether this element says no direction of its own.
    private var inheritsDirection: Bool {
        LayoutDirection(rawValue: value(.layoutDirection)?.enumeration ?? 0).map { $0 == .inherited } ?? true
    }

    /// Where this element is drawn among its overlapping siblings, higher nearer the front.
    private var zIndex: Double { number(.zIndex) ?? 0 }

    /// The layouts whose children can overlap, drawn in `zIndex` order.
    static let layered: Set<NodeType> = [.grid, .zStack, .layout]

    /// Every one of `previous` that is no longer a child leaves: kept as it goes where it exits by a transition
    /// and this element's view keeps one, else gone at once. `pages` are the children it held before, its slots
    /// apart; `presented` is how the views stood before.
    private func leave(_ previous: [MountedElement], pages: [MountedElement], presented: [MountedElement]) {
        let staying = Set(held.map(ObjectIdentifier.init))
        // A stack's pop moves its top page out alone: one move back, however many pages go. Its path is its pages,
        // whatever it declares around them.
        var popped: MountedElement?
        if type == .navigationStack, case .pop? = StackPathChange.of(from: pages, to: children, same: ===) {
            popped = pages.last
        }
        for child in previous where !staying.contains(ObjectIdentifier(child)) {
            if type == .sheet, child.keptAsItCloses(self) { continue }
            let keyed = tree?.remakes == false && tree?.shared.dropped(child) == true
            if !child.exit(from: self, asPoppedPage: child === popped),
               !child.awaitsPartner(in: self, holdingAKey: keyed) { child.leave() }
        }
        orderPresented(after: presented)
    }

    /// Ties this element to the channels of the states its properties wear and of those whose channel it follows.
    private func wear(_ driven: [PropertyKey: HostStateAttachment]) {
        let worn = (driven.values.filter { $0.door == .animated } + consumed).map(\.state).sorted()
        guard worn != wornStates, let tree else { return }

        for state in wornStates { tree.stateChannels.detach(state) }
        for state in worn { tree.stateChannels.attach(state) }
        wornStates = worn
    }

    /// This element and everything under it leave the tree for good: deactivated, then released, at once.
    /// Design: docs/design/host/tree.md#leaving
    public func leave() {
        deactivate()
        release()
    }

    /// This element and everything under it stop being the application's: the whole subtree is exiting before
    /// anything of it is let go, then each lets go of its states, motions, programs and what its native half
    /// attached. Said again, it does nothing.
    /// Design: docs/design/host/tree.md#leaving
    public func deactivate() {
        deactivate(kept: false)
    }

    /// Deactivates the element, `kept` where its view goes on being drawn as it leaves: found by its mount, its
    /// properties' motions running, until it is released.
    func deactivate(kept: Bool) {
        guard lifecycle == .active else { return }

        exits()
        detach(kept: kept)
        tree?.consumersChanged()
    }

    /// The presentation of this element and everything under it ends: deactivated first where it was not, then
    /// nothing of the host holds its view - nor the views kept under it as they left. Said again, it does nothing.
    public func release() {
        guard lifecycle != .released else { return }

        deactivate()
        lowerEntry()
        lifecycle = .released
        for child in held + retainedExits { child.release() }
        if staysDrawn { native.releasePresentation() }
        retainedExits = []
        presentedOrder = nil
        tree?.released(self)
        tree?.exits.ended(self, as: .cancelled)
    }

    /// Marks the subtree exiting, before any of it is detached: nothing a detaching tells finds part of it active.
    private func exits() {
        lifecycle = .exiting
        for child in held { child.exits() }
    }

    /// Lets go of what ties the element and everything under it to the runtime; the element itself `kept` where
    /// its view goes on being drawn. A view kept under it as it left is its own leaving's part from here on.
    private func detach(kept: Bool) {
        staysDrawn = kept || parent?.staysDrawn == true
        madeOrLeftByRender()
        if let tree {
            for state in wornStates { tree.stateChannels.detach(state) }
            tree.deactivated(self, presenting: presentedStates, kept: kept)
            if let program = layoutProgram { tree.layoutLeft(program.slot) }
        }
        lowerEntry()
        layoutProgram = nil
        canvas = nil
        tree?.dirtyCanvases.remove(mount)
        interaction = nil
        flight = nil
        wornStates = []
        presentedStates = []
        isFadingOut = false
        // The chain's part is its scroller's: the tree lets it go once no chain reaches the scroller.
        chainScroller = nil
        native.deactivate()
        for child in held { child.detach(kept: false) }
        for exit in retainedExits { exit.absorbed() }
    }

    /// Whether the element is the one at `mount`, or stands in it.
    func stands(under mount: UInt64) -> Bool {
        var each: MountedElement? = self
        while let element = each {
            if element.mount == mount { return true }
            each = element.parent
        }
        return false
    }

    /// The first element of `type` in this subtree, this one first.
    public func first(type sought: NodeType) -> MountedElement? {
        if type == sought { return self }

        for child in held {
            if let found = child.first(type: sought) { return found }
        }

        return nil
    }

    /// The nearest element of `type` holding this one, this one first.
    public func enclosing(type sought: NodeType) -> MountedElement? {
        var element: MountedElement? = self
        while let each = element, each.type != sought { element = each.parent }
        return element
    }

    /// The window elements in this subtree, in the tree's order; a window holds none.
    public var windows: [MountedElement] {
        type == .window ? [self] : children.flatMap(\.windows)
    }

    /// The pages in this subtree, in the tree's order, this one first.
    public var pages: [MountedElement] { pages(passing: { _ in }) }

    /// The same, `arrangement` told of each arrangement of pages on the way, in the tree's order.
    func pages(passing arrangement: (MountedElement) -> Void) -> [MountedElement] {
        if isArrangement { arrangement(self) }
        return (type == .page ? [self] : []) + held.flatMap { $0.pages(passing: arrangement) }
    }

    /// The first element with key `sought` in this subtree, this one first.
    public func first(id sought: ElementID) -> MountedElement? {
        if id == sought { return self }

        for child in held {
            if let found = child.first(id: sought) { return found }
        }

        return nil
    }

    /// The element standing at `place` - the keys from this one down, this one's first, each the next's among
    /// those it holds; nil where none stands so.
    public func element(at place: [ElementID]) -> MountedElement? {
        guard place.first == id else { return nil }
        var element = self
        for key in place.dropFirst() {
            guard let next = element.held.first(where: { $0.id == key }) else { return nil }
            element = next
        }
        return element
    }

    /// Whether it stands at `place`, the keys from the root down.
    func stands(at place: [ElementID]) -> Bool {
        var each: MountedElement? = self
        for key in place.reversed() {
            guard let here = each, here.id == key else { return false }
            each = here.parent
        }
        return each == nil
    }

    /// The element numbered `sought` in this subtree, this one first; nil where none is.
    public func first(mount sought: UInt64) -> MountedElement? {
        if mount == sought { return self }

        for child in held {
            if let found = child.first(mount: sought) { return found }
        }

        return nil
    }

    /// Every element with key `sought` in this subtree.
    public func all(id sought: ElementID) -> [MountedElement] {
        var found = id == sought ? [self] : []
        for child in held {
            found.append(contentsOf: child.all(id: sought))
        }
        return found
    }

    /// The handlers of `created` raised by no render yet, in tree order; a window raises its own.
    public func takeCreatedHandlers() -> [Int32] {
        var handlers: [Int32] = []

        if !created {
            created = true
            if type != .window, let handler = events[.created] {
                handlers.append(handler)
            }
        }

        for child in held {
            handlers.append(contentsOf: child.takeCreatedHandlers())
        }

        return handlers
    }

    /// Drops the first element in this subtree that `matches`, as a runtime that lost part of its tree would.
    public func forgetForTesting(where matches: (MountedElement) -> Bool) {
        if let index = children.firstIndex(where: matches) {
            children[index].leave()
            children.remove(at: index)
            return
        }
        for child in held { child.forgetForTesting(where: matches) }
    }

    /// Presents one frame on the elements it touches - those presenting a state that moved or holding a property
    /// that moved - and what that asks of the elements around them, deepest first: each parent arranges once,
    /// after its children; one showing no view of its own passes its children's moves on to its own parent; one
    /// whose child's order moved draws its children in order again. No other element is visited.
    /// Design: docs/design/host/runtime.md#one-frame
    static func presentFrame(
        _ touched: [MountedElement],
        states valuesByState: [Int32: CarriedForm],
        properties propertiesByMount: [UInt64: Set<PropertyKey>]
    ) -> FrameImpact {
        struct Waiting {
            let element: MountedElement
            var descendants = FrameImpact.none
            var restacks = false
        }
        func depth(of element: MountedElement) -> Int {
            var depth = 0
            var above = element.parent
            while let each = above {
                depth += 1
                above = each.parent
            }
            return depth
        }

        var waiting: [UInt64: Waiting] = [:]
        var byDepth: [Int: [UInt64]] = [:]
        for element in touched {
            waiting[element.mount] = Waiting(element: element)
            byDepth[depth(of: element), default: []].append(element.mount)
        }
        guard let deepest = byDepth.keys.max() else { return .none }

        var impact = FrameImpact.none
        for level in stride(from: deepest, through: 0, by: -1) {
            for mount in (byDepth[level] ?? []).sorted() {
                guard let entry = waiting[mount] else { continue }
                let element = entry.element
                element.tree?.frameVisits += 1

                var changed = propertiesByMount[mount] ?? []
                if let canvas = element.canvas,
                   changed.contains(.input) || canvas.program.inputs.contains(where: { valuesByState[$0.state] != nil }) {
                    element.tree?.dirtyCanvases.insert(mount)
                    changed.remove(.input)
                }
                for (property, attachment) in element.driven where attachment.direction != .in {
                    guard let value = valuesByState[attachment.state] else { continue }
                    element.drivenValues[property] = value
                    changed.insert(property)
                }

                // A child's place a bound member chose anew is carried there under its layout's motion, as a patch's.
                // Design: docs/design/host/motion.md#layout-motion
                if !changed.isDisjoint(with: Self.placeChoiceProperties) { element.layoutParent?.configureLayoutMotion() }
                let own = changed.isEmpty ? FrameImpact.none : element.presentFrame(changed)
                // A branch its bound state turns turns the views in it, as a branch described anew does.
                // Design: docs/design/host/runtime.md#a-disabled-branch
                if changed.contains(.isEnabled) { element.enablementTurned() }
                // An element sized anew on a frame measures otherwise for the layout program placing it.
                if own.arrangesParent {
                    element.parent?.measuredAgainForItsLayout()
                    element.carryLayouts(changed)
                }
                if !changed.isDisjoint(with: MountedElement.knownHeightSources) { element.knownHeightMoved() }
                // A child's place is its parent's business; an element with no view passes it up.
                let restacked = entry.restacks && element.restack()
                if own.arrangesChildren || entry.descendants.arrangesParent || restacked {
                    element.native.arrangeChildren()
                }
                var passed = entry.descendants
                if element.native.presentsView { passed.arrangesParent = false }
                let said = own.union(passed)
                impact.arrangesChildren = impact.arrangesChildren || said.arrangesChildren
                impact.windowChrome = impact.windowChrome || said.windowChrome

                guard let parent = element.parent else {
                    impact.arrangesParent = said.arrangesParent
                    continue
                }
                let ordered = changed.contains(.zIndex)
                guard said.arrangesParent || ordered else { continue }

                if waiting[parent.mount] == nil {
                    waiting[parent.mount] = Waiting(element: parent)
                    byDepth[level - 1, default: []].append(parent.mount)
                }
                if said.arrangesParent { waiting[parent.mount]?.descendants.arrangesParent = true }
                if ordered { waiting[parent.mount]?.restacks = true }
            }
        }
        return impact
    }

    /// What a frame hands the native half as a patch does.
    private static let appliedOnAFrame: Set<PropertyKey> = [.isVisible, ViewContract.isDraggable.token, ViewContract.dragText.token]

    /// Presents `changed` on a frame and says what that asks around the element, the same on every host: its own
    /// presentation; its parent's arrangement where it moved in its slot or shows no view of its own, being drawn
    /// by its parent's; the window's chrome where the chrome shows what moved. A custom layout's phase moves its
    /// children through its run's places alone.
    /// Design: docs/design/host/tree.md#a-frame-arranges-what-moved
    private func presentFrame(_ changed: Set<PropertyKey>) -> FrameImpact {
        // A visibility its bound state turned crosses as a described one: it fades, and its layout closes over it.
        // Design: docs/design/host/motion.md#showing-and-hiding
        // What a drag offers is the host's own source, made as a patch is applied: a state turning it makes it again.
        let applied = described ? changed.intersection(Self.appliedOnAFrame) : []
        if !applied.isEmpty { native.applied(changed: applied, wasDescribed: true) }
        let presented = changed.subtracting(applied)
        if !presented.isEmpty { native.presentFrame(presented) }
        // An edge the content or a view on its path ignores anew turns the chain its path reaches: its first inset
        // lays out again, and the views below it after it. Design: docs/design/host/layout.md#a-chains-places-turning
        if changed.contains(.ignoresSafeArea) { ignoredEdgeTurned() }
        if changed.contains(.clipsContent) || changed.contains(.padding)
            || !changed.isDisjoint(with: Self.arrangedProperties) { windowTurned() }
        let turnsTheBars = changed.contains(.isVisible) && insetBandTurned()
        if type == ScrollEdgeContract.nodeType { parent?.scrollEdgeWordsTurned() }
        if changed.contains(.background) { pageGroundTurned() }
        measureMoved(changed)
        let moved = changed.subtracting(ownPlacementProperties).subtracting([.parameters])
        return FrameImpact(
            arrangesChildren: !moved.subtracting(Self.drawnOverProperties).isEmpty,
            arrangesParent: !native.presentsView || !moved.isDisjoint(with: Self.arrangedProperties),
            windowChrome: turnsTheBars || WindowChrome.follows(type, changed: changed))
    }

    /// The value `property` presents: a running animation's, else the described or bound one - none where it is a
    /// number that is none.
    /// Design: docs/design/core/contracts.md#a-number-that-is-none
    public func value(_ property: PropertyKey) -> MemberValue? {
        if property == .drawing, let canvasDrawing { return canvasDrawing }
        let shown = presentationValue(property) ?? plainValue(property)
        guard let value = GeometryArithmetic.value(shown, for: property), !value.holdsNonFiniteNumber else { return nil }
        return value
    }

    /// Takes `named` as the covered properties; answers those that came or went. Apart from `apply`, whose frame
    /// every level of a tree being mounted stands on.
    @inline(never)
    private func cover(_ named: [PropertyKey]) -> Set<PropertyKey> {
        let taken = Set(named)
        defer { covered = taken }
        return taken.symmetricDifference(covered)
    }

    /// The value `property` presents with no way worked out over it: a bound one's while the element is the
    /// application's - else a running animation's, where it ended or stood as it left, else the described one.
    func plainValue(_ property: PropertyKey) -> MemberValue? {
        // A state's setter over a bound property: its value, as described or on its way there.
        if covered.contains(property) {
            return tree?.presentedPropertyValue(mount: mount, property: property) ?? properties[property]
        }
        if driven[property].map({ $0.direction != .in }) == true, lifecycle == .active || standsAt[property] == nil {
            return resolvedValue(property)
        }
        return tree?.presentedPropertyValue(mount: mount, property: property)
            ?? exitEnds[property].map(MemberValue.number) ?? standsAt[property].map { .number($0.value) }
            ?? resolvedValue(property)
    }

    /// The text value of `property`.
    public func string(_ property: PropertyKey) -> String? { value(property)?.string }

    /// The name value of `property`.
    public func name(_ property: PropertyKey) -> String? { value(property)?.name }

    /// The number value of `property`.
    public func number(_ property: PropertyKey) -> Double? { value(property)?.number }

    /// The whole number a property presents, rounded as its contract says; nil for another kind or a number outside Int.
    public func whole(_ property: PropertyKey) -> Int? { value(property).flatMap(Int.init(memberValue:)) }

    /// The Boolean value of `property`.
    public func bool(_ property: PropertyKey) -> Bool? { value(property)?.bool }

    /// The four sides `property` gives - leading, top, trailing, bottom - or nothing all round where it gives none.
    public func insets(_ property: PropertyKey) -> Insets {
        guard let sides = value(property)?.numbers, sides.count >= 4 else { return Insets(0) }
        return Insets(start: sides[0], top: sides[1], end: sides[2], bottom: sides[3])
    }

    /// The handler of `event`, when the tree listens to it.
    public func handler(_ event: EventKey) -> Int32? { events[event] }

    /// The direction this element lays out in: its own, or where it inherits, its parent's - the
    /// language's at the root, as the host reported the locale.
    /// Design: docs/design/host/layout.md#right-to-left
    public var layoutDirection: LayoutDirection {
        switch value(.layoutDirection)?.enumeration.flatMap(LayoutDirection.init(rawValue:)) {
        case .leftToRight?: return .leftToRight
        case .rightToLeft?: return .rightToLeft
        default: return parent?.layoutDirection ?? tree?.core.languageDirection ?? .leftToRight
        }
    }

    /// What a layout reads of this element as its child.
    /// Design: docs/design/host/layout.md#the-layout-arithmetic
    public var layoutValues: LayoutValues {
        var values = LayoutValues()
        if let sides = value(.margin)?.numbers, sides.count >= 4 {
            values.margin = insets(.margin)
        }
        // An element saying no horizontal alignment fills its slot; a button in a link's form stands at its words'
        // size at the start - read and clicked on its words, as every platform's link is.
        values.horizontal = value(.horizontalAlignment)?.enumeration ?? (ButtonForm.of(self) == .link ? 0 : 3)
        values.vertical = value(.verticalAlignment)?.enumeration ?? 3
        values.width = stated(VisualElementContract.width.token)
        values.height = stated(VisualElementContract.height.token)
        values.minimumWidth = stated(VisualElementContract.minimumWidth.token)
        values.minimumHeight = stated(VisualElementContract.minimumHeight.token)
        values.maximumWidth = stated(VisualElementContract.maximumWidth.token)
        values.maximumHeight = stated(VisualElementContract.maximumHeight.token)
        values.preferredWidth = stated(SpacerContract.preferredWidth.token)
        values.preferredHeight = stated(SpacerContract.preferredHeight.token)
        func cell(_ key: PropertyKey) -> Int? {
            guard let raw = value(key) else { return nil }
            if case .number = raw { return raw.int }
            guard let rule = Thresholds<Int>(memberValue: raw) else { return nil }
            values.gridRules[key] = rule
            return rule.value(at: .infinity)
        }
        values.row = cell(.gridRow) ?? 0
        values.column = cell(.gridColumn) ?? 0
        values.rowSpan = max(cell(.gridRowSpan) ?? 1, 1)
        values.columnSpan = max(cell(.gridColumnSpan) ?? 1, 1)
        values.area = value(.area).flatMap(Area.init(memberValue:))
        values.grows = type == .spacer
        // A control standing content in place of its words lays out none: its place travels as its content asks.
        values.words = showsContent ? .none : NodeType.laidOutWords[type] ?? .none
        values.wordsAnchor = wordsAnchor
        values.cutsWords = values.words != .bare || value(.background).map { $0 != .nothing } == true
        // Its own body wins; else what its layout says for every child. A custom layout's view is a body of that
        // layout, whose program places its holder: in the holder it stands as the holder does.
        if parent?.parent?.type != .layout {
            values.body = value(ViewContract.layoutBody.token).flatMap(LayoutBody.init(memberValue:))
                ?? parent?.value(LayoutElementContract.layoutBodies.token).flatMap(LayoutBody.init(memberValue:))
        }
        return values
    }

    /// Where its words stand in its box: a text's by their alignment across - the start its reading's - and down, a
    /// button's in its middle.
    private var wordsAnchor: WordsOnTheWay.Anchor {
        guard type == .text else { return .middle }
        func alignment(_ property: PropertyKey) -> TextAlignment {
            value(property)?.enumeration.flatMap(TextAlignment.init(rawValue:)) ?? .start
        }
        return WordsOnTheWay.Anchor(
            across: WordsOnTheWay.anchor(alignment(TextAlignmentElementContract.horizontalTextAlignment.token), direction: layoutDirection),
            down: WordsOnTheWay.anchor(alignment(TextContract.verticalTextAlignment.token), direction: .leftToRight))
    }

    /// A size the element states for itself; a negative one asks to be measured - but on its way to a size, where a
    /// spring passes its end, it is nothing.
    /// Design: docs/design/host/layout.md#a-length-below-nothing
    private func stated(_ property: PropertyKey) -> Double? {
        guard let value = number(property), value.isFinite else { return nil }
        if value >= 0 { return value }
        guard let end = (destination(property) ?? resolvedValue(property))?.number, end >= 0 else { return nil }
        return 0
    }

    /// The bound state's value for `property`, as the last frame carried it or the core holds it.
    public func carriedValue(_ property: PropertyKey) -> CarriedForm? {
        guard let attachment = driven[property] else { return nil }
        return drivenValues[property] ?? tree?.core.value(for: attachment)
    }

    /// Where `property` is headed: the destination of the channel its state carries it on; nil where no state does,
    /// or a control state's setter covers it - what it settles at is then the setter, as described.
    /// Design: docs/design/views/styles.md#a-state-over-a-binding
    public func destination(_ property: PropertyKey) -> MemberValue? {
        guard let attachment = driven[property], attachment.direction != .in, attachment.door == .animated,
              !covered.contains(property),
              let carried = carriedValue(property),
              let standing = HostBoundary.channelLanes(from: tree?.standingValue(for: attachment,
                  from: carried) ?? carried)
        else { return nil }
        return CarriedForm.lanes(attachment.worn(of: standing.destination)).memberValue(as: attachment.laneKind)
    }

    /// The value `property` settles at: the bound state's, else the described one.
    public func resolvedValue(_ property: PropertyKey) -> MemberValue? {
        guard let attachment = driven[property], attachment.direction != .in, !covered.contains(property) else {
            return properties[property]
        }

        guard let state = drivenValues[property] ?? tree?.core.value(for: attachment) else {
            return properties[property]
        }

        switch (attachment.door, state) {
        case (.text, .string(let text)):
            return .string(text)

        case (.plain, .lanes(let lanes)):
            return CarriedForm.lanes(lanes).memberValue(as: attachment.laneKind)

        case (.animated, let carried):
            let presented = tree?.standingValue(for: attachment, from: carried) ?? carried
            guard let standing = HostBoundary.channelLanes(from: presented) else {
                return properties[property]
            }
            return CarriedForm.lanes(attachment.worn(of: standing.value)).memberValue(as: attachment.laneKind)

        default:
            return properties[property]
        }
    }

    /// Where `property` stands before a change animates it.
    /// Design: docs/design/host/tree.md#standing-values
    private func standingValue(_ property: PropertyKey, target: MemberValue?) -> MemberValue? {
        if let presented = tree?.presentedPropertyValue(mount: mount, property: property) {
            return presented
        }
        if let inherited = inheritedLineSpacing(for: property) { return inherited }
        if let native = native.standingValue(property) { return native }
        if let value = resolvedValue(property) { return value }
        guard native.animates(property) else { return nil }

        switch property {
        case .margin:
            return .numbers([0, 0, 0, 0])
        case .padding:
            // A button untold stands in its toolkit's own padding, which no resting value names.
            return type == .button ? nil : .numbers([0, 0, 0, 0])
        case StackElementContract.spacing.token, ToolbarGroupContract.spacing.token, GridContract.rowSpacing.token, .columnSpacing:
            return .number(0)
        case ShapeContract.lineWidth.token, BorderElementContract.lineWidth.token:
            return .number(1)
        case .dashPhase:
            return .number(0)
        case .from, .to:
            return .numbers([0, 0])
        case .miterLimit:
            return .number(10)
        case .cornerRadius:
            if target?.number != nil {
                return .number(0)
            }
            if let radii = target?.numbers, radii.count == 4 {
                return .numbers(Array(repeating: 0, count: radii.count))
            }
            return nil
        default:
            return identity(of: property)
        }
    }

    /// What a transform the tree states none of stands at, on every host: no turn, no shift, a scale of one. A
    /// transform taken away travels back there, as it traveled out from there.
    /// Design: docs/design/host/tree.md#standing-values
    private func identity(of property: PropertyKey) -> MemberValue? {
        switch property {
        case .rotation, .translationX, .translationY:
            .number(0)
        case .scale:
            .number(1)
        case .scaleX, .scaleY:
            .number(resolvedValue(.scale)?.number ?? 1)
        case .geometryTransform:
            .values([
                .number(1), .number(0), .number(0),
                .number(1), .number(0), .number(0),
            ])
        default:
            nil
        }
    }
}
