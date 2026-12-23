// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The presentation changes a tree's renders carry. Each watches the movements its patch started under the view
/// it is made at - as the patch is applied, and in the layout pass that places what the patch said - answers that
/// it was applied, and answers how they ended once the last has.
/// Design: docs/design/host/motion.md#a-change-and-what-it-started
@_spi(Host) @MainActor public final class PresentationChanges {
    /// How a movement a change watches ended.
    enum End {
        /// At rest where it was sent.
        case rested
        /// Otherwise: sent elsewhere, stopped where it stood, or cut short as its view left.
        case interrupted
    }

    /// A movement a change watches: a property on its way, an element's place, a run of a state's channel or its write a
    /// hand holds back, or the way of a layout's children to the places its program puts them, whoever moves its
    /// parameters.
    enum Member: Hashable {
        case described(DescribedMotionKey)
        case placed(UInt64)
        case run(state: Int32, number: Int)
        case children(of: UInt64)
    }

    private final class Group {
        let change: HostPresentationChange
        let root: UInt64
        var members: Set<Member> = []
        /// Whether a movement of the group ended otherwise than at rest.
        var interrupted = false

        /// The elements under the view the patch reached, until the layout placing each has arranged; and the
        /// frames its layout window still lasts.
        var touched: Set<UInt64> = []
        var framesLeft = 0

        /// The states the change's writes sent somewhere that are shown under the view, until a run of each is
        /// taken.
        var states: Set<Int32> = []

        /// The states of those an engine of the application's animates, each by the destination it was handed: no run
        /// tells of them.
        var engines: [Int32: Int] = [:]

        /// The states among them that arrived, until the layouts they run are looked at: a layout's children may follow it
        /// on their own way.
        var arrived: Set<Int32> = []

        /// Whether nothing is left for the group's window to wait for.
        var awaitsNothing: Bool { touched.isEmpty && states.isEmpty }

        /// Whether everything the group waits for has ended.
        var isOver: Bool {
            members.isEmpty && framesLeft == 0 && states.isEmpty && engines.isEmpty && arrived.isEmpty
        }

        init(_ change: HostPresentationChange, root: UInt64) {
            self.change = change
            self.root = root
        }
    }

    /// How many frames after its patch a change waits for a layout pass to place what the patch said: a toolkit
    /// that lays out after its frame's callback has done so by the second.
    static let layoutWindow = 2

    private let core: CoreLink

    /// The layouts under the element `mount` whose program the state runs, by mount: the tree's to say.
    var layouts: (Int32, UInt64) -> [UInt64] = { _, _ in [] }

    /// Whether a child of the layout `mount` is on its way to its place: the tree's to say.
    var bodiesMove: (UInt64) -> Bool = { _ in false }

    /// Whether anything reads where a view stands: the runtime's to say.
    var framesAreRead: () -> Bool = { false }

    /// The groups whose render is being applied: what is born now joins them.
    private var opened: [Group] = []

    /// The groups waiting for their members to end, in the order made.
    private var waiting: [Group] = []

    /// The changes that are over, in the order made, and whether the frame that rested each has ended: answered once
    /// what that frame shows is read.
    private var over: [(completion: Int, result: PresentationResult, shown: Bool)] = []

    /// The elements whose children were given places since the last frame ended.
    private var arranged: Set<UInt64> = []

    /// How the exit of an element being released ended, by its mount: what its movements end as.
    private var exits: [UInt64: End] = [:]

    /// The runs born since the render before and still under way, by state, a write waiting for a hand among them: a
    /// write's run is born in the core's cycle, before the render that carries its change.
    private var recent: [Int32: Set<Int>] = [:]

    /// Changes answered through `core`.
    public init(core: CoreLink) {
        self.core = core
    }

    /// How many changes wait for a movement to end, or for their layout window.
    public var waitingCount: Int { waiting.count }

    /// How many entries the changes' tables hold.
    var entries: Int { opened.count + waiting.count + over.count + arranged.count + exits.count + recent.count }

    /// Whether a change waits for a layout pass, or for the frame that answers it: the frames go on for it.
    public var wantsFrames: Bool { !over.isEmpty || waitsForLayout || waiting.contains { !$0.arrived.isEmpty } }

    /// Whether a change's window for a layout pass is open.
    private var waitsForLayout: Bool { waiting.contains { $0.framesLeft > 0 } }

    /// A render brings `changes`, before its patch is applied to `tree`: each opens on the view it is made at, and
    /// one nothing shows is answered at once.
    public func begin(_ changes: [HostPresentationChange], in tree: MountedTree) {
        for change in changes {
            guard let element = tree.root?.element(at: change.place), element.lifecycle == .active else {
                core.answer(change.applied, applied: false)
                core.answer(change.settled, settled: .notPresented)
                continue
            }
            let group = Group(change, root: element.mount)
            for state in change.states where tree.shows(state, under: element.mount) {
                if let movement = core.engineMovement(of: state) {
                    if movement.ended == nil { group.engines[state] = movement.sent } else { group.arrived.insert(state) }
                    continue
                }
                let runs = recent[state] ?? []
                if runs.isEmpty {
                    // It stands where it was sent, or its channel comes with this very patch: only that one's run is to come.
                    group.arrived.insert(state)
                    if tree.stateChannels.standing(state) == nil { group.states.insert(state) }
                }
                for number in runs { group.members.insert(.run(state: state, number: number)) }
            }
            opened.append(group)
        }
    }

    /// What became of the run `number` of `state`, or of its write a hand holds back.
    func heard(_ news: StateRunNews, of number: Int, of state: Int32) {
        let run = Member.run(state: state, number: number)
        switch news {
        case .born:
            recent[state, default: []].insert(number)
            for group in opened + waiting where group.states.remove(state) != nil { group.members.insert(run) }
        case .goesOn(let next):
            recent[state]?.remove(number)
            for group in opened + waiting where group.members.remove(run) != nil {
                group.members.insert(.run(state: state, number: next))
            }
        case .ended(let result):
            recent[state]?.remove(number)
            if recent[state]?.isEmpty == true { recent[state] = nil }
            if result == .reached {
                for group in opened + waiting where group.members.contains(run) { group.arrived.insert(state) }
            }
            ended(run, as: result == .reached ? .rested : .interrupted)
        }
    }

    /// Another description of the layout `element` put its children elsewhere, on their way there where one `moves`: the
    /// changes whose patch said it wait until they stand, and one that waited for the way before is interrupted, as by any
    /// movement sent elsewhere.
    func describedAnew(_ element: MountedElement, moves: Bool) {
        let way = Member.children(of: element.mount)
        for group in waiting where !group.touched.contains(element.mount) && group.members.remove(way) != nil {
            group.interrupted = true
        }
        if moves { born(way, on: element, inLayoutPass: true) }
        settle()
    }

    /// Every child of the layout `mount` stands at its place.
    func stand(childrenOf mount: UInt64) {
        guard !waiting.isEmpty else { return }
        ended(.children(of: mount), as: .rested)
    }

    /// The patch being applied says something of `element`: every open change it stands under remembers it, for
    /// the layout pass that places what the patch said.
    func reached(_ element: MountedElement) {
        guard !opened.isEmpty else { return }

        let above = Self.mounts(from: element)
        for group in opened where above.contains(group.root) { group.touched.insert(element.mount) }
    }

    /// The movement `member` was born on `element`. As a patch is applied it joins every change open on that
    /// element or on one holding it; `inLayoutPass` - no patch being applied - it joins every change whose patch
    /// reached the element or what holds it and whose layout has not placed it yet.
    func born(_ member: Member, on element: MountedElement, inLayoutPass: Bool) {
        guard !opened.isEmpty || (inLayoutPass && waitsForLayout) else { return }

        let above = Self.mounts(from: element)
        for group in opened where above.contains(group.root) { group.members.insert(member) }
        guard inLayoutPass else { return }

        for group in waiting where group.framesLeft > 0 && above.contains(group.root) {
            if group.touched.contains(element.mount) || element.parent.map({ group.touched.contains($0.mount) }) == true {
                group.members.insert(member)
            }
        }
    }

    /// A layout pass gives `element` a place: what holds it has arranged what a patch said of it.
    func placing(_ element: MountedElement) {
        guard waitsForLayout else { return }

        arranged.insert(element.mount)
        if let holder = element.parent { arranged.insert(holder.mount) }
    }

    /// The movement `member` ended as `end` - or, its element released as its exit ended, as that exit did:
    /// every change it was a member of has one fewer to wait for.
    func ended(_ member: Member, as end: End) {
        var end = end
        if case .described(let key) = member, let exit = exits[key.mount] { end = exit }
        for group in opened + waiting where group.members.remove(member) != nil {
            if end == .interrupted { group.interrupted = true }
        }
        settle()
    }

    /// The exit of the element `mount` ends as `result`, before the element is released: what its movements
    /// still under way end as. `released` says the release is over.
    func exitEnds(_ mount: UInt64, as result: ExitResult) {
        exits[mount] = result == .finished ? .rested : .interrupted
    }

    func released(_ mount: UInt64) {
        exits[mount] = nil
    }

    /// The element `mount` is the tree's no more, or no layout: its children come nowhere that was waited for.
    func left(_ mount: UInt64) {
        guard (opened + waiting).contains(where: { $0.members.contains(.children(of: mount)) }) else { return }

        ended(.children(of: mount), as: .interrupted)
    }

    /// A movement of `element` a patch asked for is not drawn: every change whose patch is being applied over it, or
    /// whose layout window is open over it, hears so, the movement born and ended in one step.
    func refused(_ element: MountedElement) {
        let hearing = opened + waiting.filter { $0.framesLeft > 0 }
        guard !hearing.isEmpty else { return }

        let above = Self.mounts(from: element)
        for group in hearing where above.contains(group.root) { group.interrupted = true }
    }

    /// The render's patch is applied: the changes it opened are answered so, and wait for their members and for
    /// the layout pass - one whose patch reached nothing under its view is settled at once.
    public func close() {
        for group in opened {
            core.answer(group.change.applied, applied: true)
            group.framesLeft = group.awaitsNothing ? 0 : Self.layoutWindow
        }
        waiting.append(contentsOf: opened)
        opened.removeAll()
        recent.removeAll(keepingCapacity: true)
        settle()
    }

    /// A display frame ended: what arranged since the last is no change's to wait for any more, and a window
    /// with nothing left to wait for, or as old as it gets, is over.
    public func frameEnded() {
        for group in waiting where group.framesLeft > 0 {
            group.touched.subtract(arranged)
            group.framesLeft = group.awaitsNothing ? 0 : group.framesLeft - 1
            if group.framesLeft == 0 { group.touched.removeAll() }
        }
        arranged.removeAll(keepingCapacity: true)
        answer()
        let ready = over.filter(\.shown)
        for index in over.indices { over[index].shown = true }
        deliver(ready)
    }

    private func settle() {
        let done = waiting.filter(\.isOver)
        guard !done.isEmpty else { return }

        waiting.removeAll(where: \.isOver)
        for group in done { over.append((group.change.settled, group.interrupted ? .interrupted : .settled, false)) }
    }

    /// What `group` waits for of the engines' movements, which tell no run: each until its engine finishes it, and
    /// interrupted where it was sent elsewhere, stopped, or its engine is gone.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    private func engineFrame(of group: Group) {
        for (state, sent) in group.engines {
            let movement = core.engineMovement(of: state)
            if let movement, movement.sent == sent, movement.ended == nil { continue }
            group.engines[state] = nil
            if movement?.sent == sent, movement?.ended == .reached {
                group.arrived.insert(state)
            } else {
                group.interrupted = true
            }
        }
    }

    /// The children of a layout run by a state of `group` may go on past the state's arrival, each on its own way: the group
    /// waits until they stand. Looked at once, as what the arrival moved is shown.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    private func childrenStillMove(in group: Group) {
        for state in group.arrived {
            for layout in layouts(state, group.root) where bodiesMove(layout) { group.members.insert(.children(of: layout)) }
        }
        group.arrived.removeAll()
    }

    /// What is shown is shown: every change that is over is answered, as a movement is. What tells no run is looked at
    /// here - after a frame, a render and a turn's drain alike: an engine stopped or gone may leave no frame to come.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    func answer() {
        for group in waiting {
            engineFrame(of: group)
            childrenStillMove(in: group)
            if group.framesLeft == 0 { group.states.removeAll() }
        }
        settle()
        if !framesAreRead() { deliver(over) }
    }

    /// Answers `ready`, changes that are over - as what rested them is shown, but where anything reads a frame as the next
    /// one ends: a toolkit lays the last place or size out in a pass of its own, in that frame or after it, a turn may come
    /// before the pass, and only the next frame finds it laid out and read on every host.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    private func deliver(_ ready: [(completion: Int, result: PresentationResult, shown: Bool)]) {
        guard !ready.isEmpty else { return }
        let answered = Set(ready.map(\.completion))
        over.removeAll { answered.contains($0.completion) }
        for each in ready { core.answer(each.completion, settled: each.result) }
    }

    /// The mounts of `element` and of everything holding it.
    private static func mounts(from element: MountedElement) -> Set<UInt64> {
        var above: Set<UInt64> = []
        var each: MountedElement? = element
        while let next = each {
            above.insert(next.mount)
            each = next.parent
        }
        return above
    }
}
