// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A view a layout places, at a rectangle in its layout's coordinates, y growing down.
@_spi(Host) @MainActor public protocol PlacedView: AnyObject {
    /// The rectangle the view stands at.
    var placedFrame: Rect { get set }

    /// Where the view's place travels, told as it sets out, and nil once it stands: a layout lays its children out
    /// at that size while its place travels, never at the sizes it passes through.
    /// Design: docs/design/host/motion.md#a-layout-bound-for-a-size
    func travels(to destination: Rect?)

    /// The frame its words stand in, in its own coordinates, while its box travels - laid out once at that frame's
    /// size, cut to its box - and nil once it stands. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: Rect? { get set }

    /// Whether it stands its words in the frame the host layer gives it while its box travels (`wordsFrame`); one
    /// that cannot - a button's words beside its picture - travels as a view laying out none.
    var takesWordsFrame: Bool { get }

    /// The size its box stands at as the toolkit lays it out now: its place's, where the host places it.
    var laidOutSize: Size { get }
}

extension PlacedView {
    /// Nothing of the view's own follows where its place travels.
    public func travels(to destination: Rect?) {}

    /// A view laying out no words stands none.
    public var wordsFrame: Rect? {
        get { nil }
        set {}
    }

    /// A view takes no words' frame unless it says so.
    public var takesWordsFrame: Bool { false }

    /// The host lays the view out at its place.
    public var laidOutSize: Size { Size(width: placedFrame.width, height: placedFrame.height) }
}

/// How one arrangement of a layout places its children.
@_spi(Host) public struct ArrangementMotion {
    /// The timing children animate and fade in under; none where they arrive.
    public var law: MotionLaw

    /// Which sides of a changed place animate; none where every child arrives.
    public var lanes: MotionLanes

    /// Whether a patch reached the layout as it stood: a child given its first place joins it.
    public var joins: Bool

    /// An arrangement that animates `lanes` under `law`; a child given its first place joins a standing layout
    /// when `joins`.
    public init(law: MotionLaw = .none, lanes: MotionLanes = [], joins: Bool = false) {
        self.law = law
        self.lanes = lanes
        self.joins = joins
    }
}

/// The places layouts give their children, animated there instead of jumped to.
/// Design: docs/design/host/motion.md#layout-motion
@_spi(Host) @MainActor public final class TravelingLayouts {
    /// The place a layout gave one child; the view is held weakly.
    private struct Seat {
        weak var view: (any PlacedView)?
        var standing: Rect?
        var destination = Rect(x: 0, y: 0, width: 0, height: 0)
        /// The place its layout last gave the child, and the room that layout laid out in.
        var placed = Rect(x: 0, y: 0, width: 0, height: 0)
        var room: Size?
        /// The size the words of a traveling child are laid out at, where its box is bound; nil for one standing
        /// none in a frame, or whose box only moves.
        var words: Size?
        /// Whether its layout hides the child: the place it is shown at next it takes at once.
        var hidden = false
        /// Whether the child stands its words in the frame it is given (`PlacedView.wordsFrame`): its box travels
        /// its own size, and its anchor travels as two lanes of its place's animation.
        var framesWords = false
        /// Whether its box cuts its words on the way; else the view stands at its words' frame, whole.
        var cutsWords = true
        /// Where its words stand in its box, as last asked, and as they stand on the way.
        var anchor: WordsOnTheWay.Anchor?
        var standingAnchor: WordsOnTheWay.Anchor?

        /// The frame its words stand in while its box stands at `standing`, its anchor at `anchor`.
        func wordsFrame(_ standing: Rect, anchor: WordsOnTheWay.Anchor?) -> Rect? {
            guard framesWords, let words, let anchor else { return nil }
            return WordsOnTheWay.frame(box: Size(width: standing.width, height: standing.height), words: words, anchor: anchor)
        }
    }

    private let animator: Animator
    private let now: () -> Double
    private let reducesMotion: () -> Bool
    private var transfers: [UInt64: ScopedLayoutMove] = [:]
    private var seats: [UInt64: Seat] = [:]

    /// How many entries the tables hold: a seat a view, and a count a window.
    var entries: Int { seats.count + inFront.count + passes.count }

    /// The children a shared entry draws in front of their siblings, by mount, each with how many entries do.
    private var inFront: [UInt64: Int] = [:]

    /// Whether a shared entry draws the child `mount` in front of its siblings.
    public func drawsInFront(_ mount: UInt64) -> Bool { inFront[mount] != nil }

    /// A shared entry draws the child `mount` in front, or no longer does.
    func raise(_ mount: UInt64) { inFront[mount, default: 0] += 1 }
    func lower(_ mount: UInt64) {
        guard let count = inFront[mount] else { return }
        inFront[mount] = count > 1 ? count - 1 : nil
    }

    /// The application's law, which a layout that says nothing of its own animates under.
    public var applicationLaw: MotionLaw = .none

    /// The words children under a room traveling by itself - a page beside a sliding sidebar - by mount: the box each
    /// stood in as the room set out, and the one it will rest in.
    private var boundWords: [UInt64: (from: Size, to: Size)] = [:]

    /// How far a room traveling by itself has come: 0 where it set out, 1 where it rests. Each step tells every bound
    /// words child to measure again: its box follows the progress, which nothing measured above it knows.
    public var roomProgress = 0.0 {
        didSet { if roomProgress != oldValue { measureBoundAgain() } }
    }

    /// The elements of the words children bound, by mount.
    private var boundElements: [UInt64: Weak<MountedElement>] = [:]

    /// Binds the words of every child under `element` that stands its words in a frame while the room around them
    /// travels by itself, every other box following the room live: the boxes they stand in are read, `rest` lays the
    /// room out once where it will rest, and they are read again. Each such box grows from the first to the second
    /// with `roomProgress` - never measured at the widths between - its words laid out in the second from the start.
    /// Design: docs/design/host/motion.md#a-sidebar-sliding
    public func bindWords(under element: MountedElement, restingAt rest: () -> Void) {
        let from = Self.wordsBoxes(under: element)
        // Measured at rest as it stands there, not as a binding before it would.
        boundWords = [:]
        rest()
        let to = Self.wordsBoxes(under: element)
        let bound = from.reduce(into: [UInt64: (from: Size, to: Size)]()) { bound, box in
            if let end = to[box.key] { bound[box.key] = (box.value.size, end.size) }
        }
        boundElements = bound.keys.reduce(into: [:]) { elements, mount in elements[mount] = Weak(to[mount]?.element) }
        bindWords(bound)
    }

    /// Binds each child's words in `bound`, by mount, to the box it stood in and the one it will rest in.
    func bindWords(_ bound: [UInt64: (from: Size, to: Size)]) {
        boundWords = bound
        roomProgress = 0
    }

    /// The room turns back amid its travel: each bound box grows from the one it was bound to rest in back to the one
    /// it stood in - at the progress the room has left, where it stands now - its words laid out there.
    public func turnBoundWords() {
        boundWords = boundWords.mapValues { (from: $0.to, to: $0.from) }
        roomProgress = 1 - roomProgress
    }

    /// The frame the words of the child `mount`, bound while its room travels, stand in in a box `box` - laid out in
    /// the box they will rest in, standing at `anchor` of it; nil for a child not bound.
    public func boundWordsFrame(of mount: UInt64, box: Size, anchor: WordsOnTheWay.Anchor) -> Rect? {
        boundWords[mount].map { WordsOnTheWay.frame(box: box, words: $0.to, anchor: anchor) }
    }

    /// Lets the words go as the room rests: a child standing still stands its words itself at once; one traveling
    /// keeps its own frame.
    public func letWordsGo() {
        let released = boundWords.keys
        boundWords = [:]
        for mount in released {
            guard let seat = seats[mount], seat.standing == nil, let view = seat.view else { continue }
            Self.stand(view, wordsIn: nil)
        }
        let elements = boundElements
        boundElements = [:]
        for element in elements.values { element.object?.native?.invalidateMeasurements() }
    }

    /// Tells every bound words child, and the layouts above it, to measure again.
    /// Design: docs/design/host/motion.md#a-sidebar-sliding
    private func measureBoundAgain() {
        guard !boundWords.isEmpty else { return }
        for element in boundElements.values { element.object?.native?.invalidateMeasurements() }
    }

    /// The size a words child bound while its room travels is measured at: its box between the one it stood in and
    /// the one it will rest in, at the room's progress, no wider than `width` offers; nil for any other child.
    public func boundSize(of mount: UInt64, offered width: Double?) -> Size? {
        guard let bound = boundWords[mount] else { return nil }
        let progress = min(max(roomProgress, 0), 1)
        let along = bound.from.width + (bound.to.width - bound.from.width) * progress
        return Size(
            width: width.map { min(along, $0) } ?? along,
            height: bound.from.height + (bound.to.height - bound.from.height) * progress)
    }

    /// The box each child under `element` that stands its words in a frame stands in, and the child, by mount: a
    /// button holding content stands no words.
    private static func wordsBoxes(under element: MountedElement) -> [UInt64: (size: Size, element: MountedElement)] {
        var boxes: [UInt64: (size: Size, element: MountedElement)] = [:]
        func read(_ child: MountedElement) {
            if child.layoutValues.words != .none, let view = child.native?.placedView, view.takesWordsFrame {
                boxes[child.mount] = (view.laidOutSize, child)
            }
            child.children.forEach(read)
        }
        read(element)
        return boxes
    }

    /// Called when an animation starts, so the frame clock is held while it runs.
    public var onStart: () -> Void = {}

    /// Layout motion whose animations `animator` advances, on `now`'s time.
    public init(animator: Animator, now: @escaping () -> Double, reducesMotion: @escaping () -> Bool) {
        self.animator = animator
        self.now = now
        self.reducesMotion = reducesMotion
    }

    /// How an arrangement places a layout's children: `said` when a patch reached the layout, `resized` when its
    /// own width changed. Whether a frame is read changes nothing: a reader of `\.layoutFrame` is told the
    /// destination, one of `\.presentationFrame` each place on the way.
    public func arrangement(said: Bool, resized: Bool, layoutMotion: HostLayoutMotion?) -> ArrangementMotion {
        let lanes = layoutMotion?.lanes ?? .all

        guard said, !lanes.isEmpty, let law = law(of: layoutMotion) else { return ArrangementMotion(joins: said) }

        return ArrangementMotion(law: law, lanes: resized ? [] : lanes, joins: true)
    }

    /// How a child that is a body is placed in an arrangement whose other children are placed as `arrangement`
    /// says: a body of none arrives; one answering a change travels on its spring where a patch `said` the
    /// arrangement and the layout's own width stands, whatever the layout's own motion; one following its place
    /// travels on its spring whenever its place moves. Under less motion it arrives.
    /// Design: docs/design/host/motion.md#a-child-that-is-a-body
    public func arrangement(
        of body: LayoutBody, said: Bool, resized: Bool, among arrangement: ArrangementMotion
    ) -> ArrangementMotion {
        guard let spring = body.host, !reducesMotion(), spring.follows || (said && !resized)
        else { return ArrangementMotion(joins: arrangement.joins) }

        let law = MotionLaw.spring(response: .milliseconds(Int64(spring.milliseconds.rounded())), damping: spring.damping)
        return ArrangementMotion(law: law, lanes: .all, joins: arrangement.joins)
    }

    /// The layout passes that are over, by their window's mount, where a toolkit's pass may leave out a layout a size
    /// moved in: how far one moved before a pass ended carries nothing after it.
    private(set) var passes: [UInt64: Int] = [:]

    /// A pass of `window` is over: every layout in it the pass did not reach stands as it did.
    public func passEnded(in window: UInt64) { passes[window, default: 0] += 1 }

    /// Told as a place is given, as one sets out on its way, and as that way ends: what watches the movements a
    /// change started.
    var placing: ((UInt64) -> Void)?
    var born: ((UInt64) -> Void)?
    var ended: ((UInt64, PresentationChanges.End) -> Void)?

    /// The timing `motion` resolves to, or nil where nothing animates.
    public func law(of layoutMotion: HostLayoutMotion?) -> MotionLaw? {
        allowed(layoutMotion.map { $0.law.kind == .inherited ? applicationLaw : $0.law } ?? applicationLaw)
    }

    /// `law` where it moves and the user asked for no less motion; nil otherwise.
    public func allowed(_ law: MotionLaw) -> MotionLaw? {
        law.animates && !reducesMotion() ? law : nil
    }

    /// The lanes along which `target` stands no further from the child `mount`'s last place than `carried` - how far the
    /// sizes around it moved by themselves - to half a point.
    func lanes(of mount: UInt64, to target: Rect, within carried: Size) -> MotionLanes {
        guard let placed = seats[mount]?.placed else { return [] }
        var lanes: MotionLanes = []
        func moved(_ lane: MotionLanes, _ side: KeyPath<Rect, Double>, within carried: Double) {
            if carried > 0, abs(target[keyPath: side] - placed[keyPath: side]) <= carried + 0.5 { lanes.insert(lane) }
        }
        moved(.x, \.x, within: carried.width)
        moved(.width, \.width, within: carried.width)
        moved(.y, \.y, within: carried.height)
        moved(.height, \.height, within: carried.height)
        return lanes
    }

    /// The lanes along which `target` stands elsewhere than `from`.
    private static func lanes(from: Rect, to target: Rect) -> MotionLanes {
        var lanes: MotionLanes = []
        if from.x != target.x { lanes.insert(.x) }
        if from.y != target.y { lanes.insert(.y) }
        if from.width != target.width { lanes.insert(.width) }
        if from.height != target.height { lanes.insert(.height) }
        return lanes
    }

    /// Stands `view` at `target`, or on its way there; `stated` are the sides it sizes itself, and a view laying out
    /// `words` in the frame it is given is measured by `natural` at the width it is bound for as its place sets out,
    /// standing them by `anchor`.
    public func place(
        _ view: any PlacedView,
        mount: UInt64,
        at target: Rect,
        stated: MotionLanes,
        words: LaidOutWords,
        anchor: WordsOnTheWay.Anchor = WordsOnTheWay.Anchor(across: 0, down: 0),
        cutsWords: Bool = true,
        natural: (Double) -> Size,
        enter: ((LayoutEntry) -> Void)?,
        in arrangement: ArrangementMotion,
        room: Size?, underHand: Bool = false
    ) {
        guard mount != 0 else {
            view.placedFrame = target
            return
        }
        placing?(mount)

        let transfer = transfers[mount].flatMap { $0.starting(from: view.placedFrame) }
        if transfer != nil { transfers[mount] = nil }
        var arrangement = arrangement
        if let transfer {
            // Where nothing animates it arrives, as in any arrangement.
            let law = law(of: transfer.motion)
            let motion = ArrangementMotion(law: law ?? .none, lanes: law == nil ? [] : transfer.motion?.lanes ?? .all, joins: true)
            arrangement = transfer.body.map { self.arrangement(of: $0, said: true, resized: false, among: motion) } ?? motion
            if seats[mount] == nil { seats[mount] = Seat(view: view) }
            seats[mount]?.hidden = false
        }
        // The turn goes with this placement.
        let arrives = arrivals.remove(mount) != nil
        if arrives, transfer == nil { arrangement = ArrangementMotion(joins: arrangement.joins) }

        // A child with no seat yet is already where it belongs, and enters there.
        let framesWords = words != .none && view.takesWordsFrame
        guard let seat = seats[mount] else {
            var seat = Seat(view: view)
            (seat.placed, seat.room) = (target, room)
            (seat.framesWords, seat.anchor, seat.cutsWords) = (framesWords, framesWords ? anchor : nil, cutsWords)
            seats[mount] = seat
            Self.stand(view, wordsIn: nil)
            view.placedFrame = target
            enter?(arrangement.joins ? .joining(under: arrangement.law) : .appearing)
            return
        }

        seats[mount]?.view = view
        seats[mount]?.placed = target
        seats[mount]?.room = room
        let formerAnchor = seat.framesWords ? seat.standingAnchor ?? seat.anchor ?? anchor : anchor
        seats[mount]?.framesWords = framesWords
        seats[mount]?.anchor = framesWords ? anchor : nil
        seats[mount]?.cutsWords = cutsWords
        if underHand || seat.hidden {
            seats[mount]?.hidden = false
            arrive(view, at: target, mount: mount)
            return
        }
        let key = AnimationTarget.placed(mount)
        // A child standing its words in their frame travels its anchor as two lanes more: across and down.
        let destination = Self.lanes(target) + (framesWords ? [anchor.across, anchor.down] : [])
        let running = animator.animation(for: key)

        // The same place asked for again keeps its animation rather than starting it over.
        if transfer == nil, let running, running.destination == destination {
            if let standing = seat.standing {
                Self.show(view, at: standing, words: seats[mount]?.wordsFrame(standing, anchor: seat.standingAnchor),
                          cutting: cutsWords)
            }
            return
        }

        let from = transfer?.frame ?? seat.standing ?? view.placedFrame
        let lanes = arrangement.lanes.subtracting(stated)
        let anchorMoves = framesWords && formerAnchor != anchor && arrangement.law.animates

        // A room or a size moving by itself takes the box at once; words still turning to their anchor go on there, but
        // where the patch says to move nothing.
        let travels = !lanes.isDisjoint(with: Self.lanes(from: from, to: target))
        if !travels, arrangement.law.animates || !arrangement.joins, framesWords, let running,
           Self.turns(running, toward: anchor, at: now()), Self.isReal(target) {
            return goOnTurning(view, mount: mount, at: target, toward: anchor, running: running, natural: natural)
        }
        guard !lanes.isEmpty || anchorMoves, Self.isReal(from), Self.isReal(target) else {
            arrive(view, at: target, mount: mount)
            return
        }

        // A running animation bends from where it has reached, at the speed it has.
        let position = running.map { $0.position(at: now()) }.flatMap { $0.value.count == destination.count ? $0 : nil }
        var start = transfer == nil
            ? (position?.value ?? Self.lanes(from) + (framesWords ? [formerAnchor.across, formerAnchor.down] : []))
            : Self.lanes(from) + (framesWords ? [formerAnchor.across, formerAnchor.down] : [])
        var velocity = position?.velocity ?? [Double](repeating: 0, count: destination.count)

        for (index, lane) in Self.order.enumerated() where !lanes.contains(lane) {
            start[index] = destination[index]
            velocity[index] = 0
        }
        // A size within half a point of its destination takes it at once: no box stands a hair short of its words.
        // Design: docs/design/host/motion.md#words-on-the-way
        for (index, lane) in Self.order.enumerated()
        where (lane == .width || lane == .height) && abs(start[index] - destination[index]) <= 0.5 {
            start[index] = destination[index]
            velocity[index] = 0
        }

        let animation = Animation(from: start, destination: destination, velocity: velocity, law: arrangement.law, began: now())

        guard !animation.arrives else {
            arrive(view, at: target, mount: mount)
            return
        }

        let standing = Self.rect(start)
        let startAnchor = framesWords ? Self.anchor(start) : nil
        // Words framed are measured once for each place they are bound for, at its width - where the box's size or
        // their anchor travels: a box only moving holds them as they stand.
        let reframes = framesWords && (abs(standing.width - target.width) > 0.5
            || abs(standing.height - target.height) > 0.5 || startAnchor != anchor)
        let measured: Size? = reframes
            ? (seat.destination == target && seat.words != nil ? seat.words : Self.ownWords(of: view, natural, at: target.width))
            : nil
        if running != nil { ended?(mount, .interrupted) }
        animator.start(animation, for: key)
        born?(mount)
        seats[mount]?.standing = standing
        seats[mount]?.standingAnchor = startAnchor
        seats[mount]?.destination = target
        seats[mount]?.words = measured
        view.travels(to: target)
        Self.show(view, at: standing, words: seats[mount]?.wordsFrame(standing, anchor: startAnchor), cutting: cutsWords)
        onStart()
    }

    /// The size `view`'s words take `width` wide, measured standing by themselves: a toolkit asked while they stand
    /// in a frame answers the frame's size. Design: docs/design/host/motion.md#words-on-the-way
    private static func ownWords(of view: any PlacedView, _ natural: (Double) -> Size, at width: Double) -> Size {
        guard let frame = view.wordsFrame else { return natural(width) }
        view.wordsFrame = nil
        defer { view.wordsFrame = frame }
        return natural(width)
    }

    /// Whether `running` still carries a framed child's words toward `anchor` at `time`.
    private static func turns(_ running: Animation, toward anchor: WordsOnTheWay.Anchor, at time: Double) -> Bool {
        guard running.destination.count == 6, running.destination[4] == anchor.across,
              running.destination[5] == anchor.down
        else { return false }
        let at = running.position(at: time).value
        return at.count == 6 && (abs(at[4] - anchor.across) > 1e-9 || abs(at[5] - anchor.down) > 1e-9)
    }

    /// Stands `view`'s box at `target` at once - its room moved by itself - while its words go on toward `anchor` on
    /// the way `running` set out on, at its pace: the same movement, told nothing new.
    /// Design: docs/design/host/motion.md#words-on-the-way
    private func goOnTurning(
        _ view: any PlacedView, mount: UInt64, at target: Rect, toward anchor: WordsOnTheWay.Anchor,
        running: Animation, natural: (Double) -> Size
    ) {
        let box = Self.lanes(target)
        let animation = Animation(
            from: box + running.from.suffix(2), destination: box + [anchor.across, anchor.down],
            velocity: [0, 0, 0, 0] + running.velocity.suffix(2), law: running.law, began: running.began)
        animator.start(animation, for: .placed(mount))
        if seats[mount]?.destination != target || seats[mount]?.words == nil {
            seats[mount]?.words = Self.ownWords(of: view, natural, at: target.width)
        }
        seats[mount]?.destination = target
        seats[mount]?.standing = target
        seats[mount]?.standingAnchor = Self.anchor(animation.position(at: now()).value)
        Self.show(view, at: target, words: seats[mount]?.wordsFrame(target, anchor: seats[mount]?.standingAnchor),
                  cutting: seats[mount]?.cutsWords ?? true)
    }

    /// Stands each animating child where the animator put it.
    public func follow(_ steps: [AnimationStep]) {
        for step in steps {
            guard case .placed(let mount) = step.target else { continue }

            let standing = Self.rect(step.value)
            seats[mount]?.standing = step.rested ? nil : standing
            seats[mount]?.standingAnchor = step.rested || step.value.count < 6 ? nil : Self.anchor(step.value)
            if step.rested { ended?(mount, .rested) }
            if step.rested {
                seats[mount]?.words = nil
                seats[mount]?.view?.travels(to: nil)
            }
            if let view = seats[mount]?.view {
                let words = step.rested ? nil : seats[mount]?.wordsFrame(standing, anchor: seats[mount]?.standingAnchor)
                Self.show(view, at: standing, words: words, cutting: seats[mount]?.cutsWords ?? true)
            }
        }
    }

    /// Where the child `mount` stands on its way and the place it travels to; nil for one standing at its place.
    public func travel(of mount: UInt64) -> (standing: Rect, destination: Rect)? {
        guard let seat = seats[mount], let standing = seat.standing else { return nil }
        return (standing, seat.destination)
    }

    /// The place its layout last gave the child `mount`, and the room that layout laid out in; nil for a child no
    /// layout placed.
    public func placed(_ mount: UInt64) -> (place: Rect, room: Size?)? {
        seats[mount].map { ($0.placed, $0.room) }
    }

    /// Stops the child `mount` where it stands as its layout hides it: the place it is shown at next it takes at once,
    /// rather than travel there from where it was last seen.
    /// Design: docs/design/host/motion.md#layout-motion
    public func hide(_ mount: UInt64) {
        guard seats[mount] != nil else { return }
        if animator.animation(for: .placed(mount)) != nil { ended?(mount, .interrupted) }
        animator.halt(.placed(mount))
        seats[mount]?.standing = nil
        seats[mount]?.standingAnchor = nil
        seats[mount]?.words = nil
        seats[mount]?.hidden = true
        if let view = seats[mount]?.view { Self.stand(view, wordsIn: nil) }
        seats[mount]?.view?.travels(to: nil)
    }

    /// The children whose next place arrives whatever their arrangement says: an inset chain's underlap turned
    /// (`underlapTurned`), which a turn back before their placement withdraws.
    private var arrivals: Set<UInt64> = []

    /// Notes whether `element`, an inset chain's content, runs under other sides than its chain was last placed by:
    /// where it does, its next place and its children's arrive, as the depth a scroller in it keeps clear does, so its
    /// rows stand where they stood - each waiting for the arrangement that places it, whatever passes and patches come
    /// first; where it does again as it was placed, before that placement came, nothing of the turn is left to arrive.
    /// Design: docs/design/host/motion.md#a-room-the-safe-area-turned
    func underlapTurned(_ element: MountedElement, turned: Bool) {
        let mounts = [element.mount] + element.arrangedChildren.map(\.mount)
        if turned { arrivals.formUnion(mounts) } else { arrivals.subtract(mounts) }
    }

    func moving(_ element: MountedElement) {
        transfers[element.mount] = ScopedLayoutMove(element)
        if transfers[element.mount] == nil { hide(element.mount) }
    }

    /// Forgets the place of an element that leaves the tree.
    public func remove(mount: UInt64) {
        passes[mount] = nil
        transfers[mount] = nil
        arrivals.remove(mount)
        if let view = seats[mount]?.view { Self.stand(view, wordsIn: nil) }
        seats[mount] = nil
        if animator.animation(for: .placed(mount)) != nil { ended?(mount, .interrupted) }
        animator.halt(.placed(mount))
    }

    /// Stands `view` at `box` on its way, its words in `frame` - or, where its box cuts nothing, the view itself at its
    /// words' frame, so they stand whole.
    /// Design: docs/design/host/motion.md#words-on-the-way
    private static func show(_ view: any PlacedView, at box: Rect, words frame: Rect?, cutting: Bool) {
        guard !cutting, let frame else {
            view.placedFrame = box
            stand(view, wordsIn: frame)
            return
        }
        stand(view, wordsIn: nil)
        view.placedFrame = Rect(x: box.x + frame.x, y: box.y + frame.y, width: frame.width, height: frame.height)
    }

    /// Hands `view` its words' frame: with each place of its box on the way, as the frame's reach follows the box,
    /// and nil only over a frame - a view standing still is told nothing.
    private static func stand(_ view: any PlacedView, wordsIn frame: Rect?) {
        guard frame != nil || view.wordsFrame != nil else { return }
        view.wordsFrame = frame
    }

    private func arrive(_ view: any PlacedView, at target: Rect, mount: UInt64) {
        if animator.animation(for: .placed(mount)) != nil { ended?(mount, .interrupted) }
        animator.halt(.placed(mount))
        seats[mount]?.standing = nil
        seats[mount]?.standingAnchor = nil
        seats[mount]?.words = nil
        view.travels(to: nil)
        view.placedFrame = target
        // Words bound while their room travels stand laid out in the box they will rest in, with each place of theirs.
        let bound = boundWordsFrame(
            of: mount, box: Size(width: target.width, height: target.height),
            anchor: seats[mount]?.anchor ?? WordsOnTheWay.Anchor(across: 0, down: 0))
        Self.stand(view, wordsIn: bound)
    }

    private static func isReal(_ rect: Rect) -> Bool {
        rect.width > 0 && rect.height > 0
    }

    /// A place's lanes in animation order: across, down, wide, tall.
    private static let order: [MotionLanes] = [.x, .y, .width, .height]

    private static func lanes(_ rect: Rect) -> [Double] {
        [rect.x, rect.y, rect.width, rect.height]
    }

    private static func rect(_ lanes: [Double]) -> Rect {
        Rect(x: lanes[0], y: lanes[1], width: lanes[2], height: lanes[3])
    }

    /// The anchor a framed child's lanes carry after its place's four.
    private static func anchor(_ lanes: [Double]) -> WordsOnTheWay.Anchor {
        WordsOnTheWay.Anchor(across: lanes[4], down: lanes[5])
    }
}
