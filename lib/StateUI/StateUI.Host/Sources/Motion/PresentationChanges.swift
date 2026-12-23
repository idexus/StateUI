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

    /// A movement a change watches: a property on its way, an element's place, or the way of one child of the layout `of` to
    /// the place its program puts it, by its number there.
    enum Member: Hashable {
        case described(DescribedMotionKey)
        case placed(UInt64)
        case way(of: UInt64, Int)
    }

    /// A run of a state's channel, or its write a hand holds back, by its number.
    private struct Run: Hashable {
        let state: Int32
        let number: Int
    }

    private final class Group {
        let change: HostPresentationChange
        let root: UInt64
        var members: Set<Member> = []

        /// The runs that carry numbers the change sent, each with those of them still traveling in it.
        var runs: [Run: Lanes] = [:]

        /// Whether a movement of the group ended otherwise than at rest.
        var interrupted = false

        /// The elements under the view the patch reached, until the layout placing each has arranged; and the
        /// frames its layout window still lasts.
        var touched: Set<UInt64> = []
        var framesLeft = 0

        /// The layouts under the view the patch described, until the program of each is asked: what that description sends
        /// is the change's.
        var descriptions: Set<UInt64> = []

        /// The numbers sent whose run is yet to come - their state has no channel, or the render itself sent them - until
        /// one takes each, or it lands at once.
        var states: [Int32: Lanes] = [:]

        /// The numbers it sent of the states an engine of the application's animates, each state by the destination the
        /// engine was handed: no run tells of them.
        var engines: [Int32: (sent: Int, lanes: Lanes)] = [:]

        /// The numbers the change sent that arrived, by state, until the layouts they run are looked at: a layout's children
        /// may follow them on their own way; and those looked at since.
        var arrived: [Int32: Lanes] = [:]
        var come: [Int32: Lanes] = [:]

        /// What it sent that was sent on before its render, of the states that had a channel then.
        let sentOn: [HostSentState]

        /// Those of `lanes` of `state` the group waits for a run to take that come by the crossing numbered `crossing`: a number
        /// may cross more than once, sent by a command before the change and by the change. A run of no crossing is a channel's
        /// that opens on the way: what crossed while nothing carried the state sets out with it.
        func arriving(_ lanes: Lanes, of state: Int32, by crossing: Int?, opens: Bool = false) -> Lanes {
            let own = (states[state] ?? []).intersection(lanes)
            guard !own.isEmpty, !opens || crossing != nil, let sent = change.states.first(where: { $0.state == state })
            else { return own }
            return sent.crossings.reduce(own) { $1.number == crossing ? $0 : $0.subtracting(Lanes(rawValue: $1.lanes)) }
        }

        /// Whether nothing is left for the group's window to wait for.
        var awaitsNothing: Bool { touched.isEmpty && states.isEmpty && descriptions.isEmpty }

        /// Whether everything the group waits for has ended.
        var isOver: Bool {
            members.isEmpty && runs.isEmpty && framesLeft == 0 && states.isEmpty && engines.isEmpty && arrived.isEmpty
        }

        init(_ change: HostPresentationChange, root: UInt64, sentOn: [HostSentState]) {
            self.change = change
            self.root = root
            self.sentOn = sentOn
        }
    }

    /// How many frames after its patch a change waits for a layout pass to place what the patch said: a toolkit
    /// that lays out after its frame's callback has done so by the second.
    static let layoutWindow = 2

    private let core: CoreLink

    /// The layouts under the element `root` whose program one of the state's `lanes` runs, by mount: the tree's to say.
    var layouts: (_ state: Int32, _ lanes: Lanes, _ root: UInt64) -> [MountedElement] = { _, _, _ in [] }

    /// The lanes of a state shown by the element `root` or under it, and where its channel stands, nil for a state of none:
    /// the tree's to say.
    var shown: (_ state: Int32, _ root: UInt64) -> Lanes = { _, _ in [] }
    var standing: (_ state: Int32) -> HostChannelLanes? = { _ in nil }

    /// Whether anything reads where a view stands: the runtime's to say.
    var framesAreRead: () -> Bool = { false }

    /// The groups whose render is being applied: what is born now joins them.
    private var opened: [Group] = []

    /// The changes whose view the render being applied brings, until it is made, each with what it sent that was sent on
    /// before.
    private var coming: [(change: HostPresentationChange, sentOn: [HostSentState])] = []

    /// The groups waiting for their members to end, in the order made.
    private var waiting: [Group] = []

    /// The changes that are over, in the order made, and whether the frame that rested each has ended: answered once
    /// what that frame shows is read.
    private var over: [(completion: Int, result: PresentationResult, shown: Bool)] = []

    /// The elements whose children were given places since the last frame ended.
    private var arranged: Set<UInt64> = []

    /// How the exit of an element being released ended, by its mount: what its movements end as.
    private var exits: [UInt64: End] = [:]

    /// The runs born since the render before and still under way, by state and number, each with its lanes, a write waiting
    /// for a hand among them: a write's run is born in the core's cycle, before the render that carries its change.
    private var recent: [Int32: [Int: Lanes]] = [:]

    /// Changes answered through `core`.
    public init(core: CoreLink) {
        self.core = core
    }

    /// How many changes wait for a movement to end, or for their layout window.
    public var waitingCount: Int { waiting.count }

    /// How many entries the changes' tables hold.
    var entries: Int { coming.count + opened.count + waiting.count + over.count + arranged.count + exits.count + recent.count }

    /// Whether a change waits for a layout pass, or for the frame that answers it: the frames go on for it.
    public var wantsFrames: Bool { !over.isEmpty || waitsForLayout || waiting.contains { !$0.arrived.isEmpty } }

    /// Whether a change's window for a layout pass is open.
    private var waitsForLayout: Bool { waiting.contains { $0.framesLeft > 0 } }

    /// A render brings `changes`, before its patch is applied to `tree`: each opens on the view it is made at - on one the
    /// render brings, or in a tree with nothing mounted yet, as that view is made - and one nothing shows is answered.
    public func begin(_ changes: [HostPresentationChange], in tree: MountedTree) {
        for change in changes {
            let sentOn = change.sentOn.filter { standing($0.state) != nil }
            if change.comesWithItsView || tree.root == nil {
                coming.append((change, sentOn))
            } else if let element = tree.root?.element(at: change.place), element.lifecycle == .active {
                opened.append(Group(change, root: element.mount, sentOn: sentOn))
            } else {
                answerNotPresented(change)
            }
        }
    }

    /// The patch being applied comes to `element`: a change made at a view it brings opens there, before anything under it moves.
    func applying(_ element: MountedElement) {
        guard !coming.isEmpty else { return }

        for each in coming where element.stands(at: each.change.place) {
            opened.append(Group(each.change, root: element.mount, sentOn: each.sentOn))
        }
        coming.removeAll { element.stands(at: $0.change.place) }
    }

    /// No view of the tree's shows `change`.
    private func answerNotPresented(_ change: HostPresentationChange) {
        core.answer(change.applied, applied: false)
        core.answer(change.settled, settled: .notPresented)
    }

    /// Takes the movements of the numbers `group`'s writes sent, of the states its view shows now that its patch is applied:
    /// those of a view the change brought, and none of one it took away.
    private func takeNumbers(for group: Group) {
        group.interrupted = group.interrupted || group.sentOn.contains {
            !shown($0.state, group.root).isDisjoint(with: Lanes(rawValue: $0.lanes))
        }
        for each in group.change.states {
            let state = each.state
            var landed = Lanes(rawValue: each.lanes).intersection(shown(state, group.root))
            guard !landed.isEmpty else { continue }

            if let movement = core.engineMovement(of: state) {
                if movement.ended == nil {
                    group.engines[state] = (movement.sent, landed)
                } else {
                    group.arrived[state] = landed
                }
                continue
            }
            // What has yet to cross goes by a run yet to come, whatever carries it now.
            let coming = landed.intersection(Lanes(rawValue: each.lanesToCome))
            if !coming.isEmpty { group.states[state] = coming }
            landed.subtract(coming)
            for (number, lanes) in recent[state] ?? [:] where !lanes.isDisjoint(with: landed) {
                group.runs[Run(state: state, number: number)] = lanes.intersection(landed)
                landed.subtract(lanes)
            }
            let standing = standing(state)
            if let standing { landed.formIntersection(Lanes(Array(standing.destination.indices))) }
            guard !landed.isEmpty else { continue }

            // They stand where they were sent.
            group.arrived[state] = landed
            if standing == nil { group.states[state, default: []].formUnion(landed) }
        }
    }

    /// The changes that wait for numbers of `state`, for a layout those run: the ones on their way or just come - of a change
    /// whose render is still to come too - and the ones whose children are waited for already.
    /// Design: docs/design/host/layout.md#a-way-waited-for
    func watches(of state: Int32) -> [LayoutProgramWatch] {
        // One whose patch is being applied takes its numbers as it closes: until then it is known by what it sent.
        var watches = (core.changesToCome + coming.map(\.change) + opened.map(\.change)).compactMap { change in
            change.states.first { $0.state == state }.map {
                LayoutProgramWatch(change: change.settled, coming: Lanes(rawValue: $0.lanes))
            }
        }
        for group in waiting {
            var watch = LayoutProgramWatch(change: group.change.settled, come: group.come[state] ?? [])
            watch.coming = (group.arrived[state] ?? []).union(group.states[state] ?? []).union(group.engines[state]?.lanes ?? [])
            for (run, lanes) in group.runs where run.state == state { watch.coming.formUnion(lanes) }
            if !watch.coming.isEmpty || !watch.come.isEmpty { watches.append(watch) }
        }
        return watches
    }

    /// What became of `lanes` of the run `number` of `state`, or of its write a hand holds back; `crossing` the state's that
    /// brought it, where one did.
    func heard(_ news: StateRunNews, of number: Int, lanes: [Int], of state: Int32, by crossing: Int? = nil) {
        let (run, lanes, groups) = (Run(state: state, number: number), Lanes(lanes), opened + waiting)
        switch news {
        case .born:
            recent[state, default: [:]][number] = lanes
            for group in groups {
                let own = group.arriving(lanes, of: state, by: crossing, opens: true)
                guard !own.isEmpty else { continue }

                group.runs[run] = own
                group.states.take(own, of: state)
                group.arrived.take(own, of: state)
            }
        case .landed:
            // A channel opening as a patch is applied stands where its state stood: what the render sent is still to cross.
            for group in waiting {
                let own = group.arriving(lanes, of: state, by: crossing)
                guard !own.isEmpty else { continue }

                group.states.take(own, of: state)
                group.arrived[state, default: []].formUnion(own)
            }
        case .goesOn(let next):
            recent[state]?[number] = nil
            for group in groups {
                guard let own = group.runs.removeValue(forKey: run) else { continue }
                group.runs[Run(state: state, number: next), default: []].formUnion(own)
            }
        case .ended(let result):
            // The lanes left in a run cut short go on under its number, for whoever waits for them and for a change to come.
            recent[state]?.take(lanes, of: number)
            if recent[state]?.isEmpty == true { recent[state] = nil }
            for group in groups {
                let own = (group.runs[run] ?? []).intersection(lanes)
                guard !own.isEmpty else { continue }

                group.runs.take(own, of: run)
                if result == .reached { group.arrived[state, default: []].formUnion(own) } else { group.interrupted = true }
            }
            settle()
        }
    }

    /// Another description of the layout `element` was asked, sending its children `keys` elsewhere; `left` numbers the ways
    /// it sent a child off, or took one away on. The changes whose patch said it wait for each child sent until it comes to
    /// its place, and one that waited for a way left is interrupted, as by any movement sent elsewhere - but for its own.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    func described(_ element: MountedElement, sending keys: [Int], offWays left: [Int]) {
        let groups = opened + waiting
        guard !groups.isEmpty else { return }

        let owners = groups.filter { $0.descriptions.remove(element.mount) != nil }
        for group in groups {
            let before = left.filter { group.members.remove(.way(of: element.mount, $0)) != nil }
            if !before.isEmpty, !owners.contains(where: { $0 === group }) { group.interrupted = true }
        }
        if !owners.isEmpty {
            for way in keys.compactMap(element.way(of:)) {
                for group in owners { group.members.insert(way) }
            }
        }
        settle()
    }

    /// The patch being applied says something of `element`: every open change it stands under remembers it, for
    /// the layout pass that places what the patch said - and for its program to be asked, where the patch `describesLayout`.
    func reached(_ element: MountedElement, describesLayout: Bool) {
        guard !opened.isEmpty else { return }

        let above = Self.mounts(from: element)
        for group in opened where above.contains(group.root) {
            group.touched.insert(element.mount)
            if describesLayout { group.descriptions.insert(element.mount) }
        }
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
        for group in opened + waiting {
            group.descriptions.remove(mount)
            let gone = group.members.filter { if case .way(of: mount, _) = $0 { true } else { false } }
            guard !gone.isEmpty else { continue }

            group.members.subtract(gone)
            group.interrupted = true
        }
        settle()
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
        coming.map(\.change).forEach(answerNotPresented)
        coming.removeAll()
        for group in waiting { letGoOfWhatLeft(group) }
        // In the order made, whichever view the patch came to first.
        opened.sort { $0.change.settled > $1.change.settled }
        for group in opened {
            takeNumbers(for: group)
            core.answer(group.change.applied, applied: true)
            group.framesLeft = group.awaitsNothing ? 0 : Self.layoutWindow
        }
        waiting.append(contentsOf: opened)
        opened.removeAll()
        recent.removeAll(keepingCapacity: true)
        settle()
    }

    /// A patch took from under `group`'s view, or away with it, what showed a number of the group's on its way: the movement is
    /// nobody's there, whoever shows the state on, and the change is interrupted.
    private func letGoOfWhatLeft(_ group: Group) {
        func left(_ lanes: Lanes, of state: Int32) -> Lanes {
            let gone = lanes.subtracting(shown(state, group.root))
            if !gone.isEmpty { group.interrupted = true }
            return gone
        }
        for (run, lanes) in group.runs { group.runs.take(left(lanes, of: run.state), of: run) }
        for (state, lanes) in group.states { group.states.take(left(lanes, of: state), of: state) }
        for (state, engine) in group.engines {
            let lanes = engine.lanes.subtracting(left(engine.lanes, of: state))
            group.engines[state] = lanes.isEmpty ? nil : (engine.sent, lanes)
        }
    }

    /// A display frame ended: what arranged since the last is no change's to wait for any more, and a window
    /// with nothing left to wait for, or as old as it gets, is over.
    public func frameEnded() {
        for group in waiting where group.framesLeft > 0 {
            group.touched.subtract(arranged)
            group.framesLeft = group.awaitsNothing ? 0 : group.framesLeft - 1
            guard group.framesLeft == 0 else { continue }

            group.touched.removeAll()
            group.descriptions.removeAll()
        }
        arranged.removeAll(keepingCapacity: true)
        answer()
        let ready = over.filter(\.shown)
        for index in over.indices { over[index].shown = true }
        deliver(ready)
    }

    /// What presents the changes ends, while the application goes on in another runtime: nobody is left to rest them. One
    /// already over is answered as it ended, every other interrupted.
    func endPresentation() {
        let left = opened + waiting
        opened.removeAll()
        waiting.removeAll()
        recent.removeAll()
        deliver(over)
        coming.map(\.change).forEach(answerNotPresented)
        coming.removeAll()
        for group in left {
            core.answer(group.change.applied, applied: true)
            core.answer(group.change.settled, settled: .interrupted)
        }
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
        for (state, handed) in group.engines {
            let movement = core.engineMovement(of: state)
            if let movement, movement.sent == handed.sent, movement.ended == nil { continue }
            group.engines[state] = nil
            if movement?.sent == handed.sent, movement?.ended == .reached {
                group.arrived[state] = handed.lanes
            } else {
                group.interrupted = true
            }
        }
    }

    /// The children of a layout run by numbers `group` sent may follow them past their arrival, each on its own way: the
    /// group waits for those the numbers sent, looked at as what the arrival moved is shown.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    private func childrenFollow(in group: Group) {
        for (state, lanes) in group.arrived {
            for layout in layouts(state, lanes, group.root) {
                group.members.formUnion(layout.ways(sentBy: group.change.settled))
            }
            group.come[state, default: []].formUnion(lanes)
        }
        group.arrived.removeAll()
    }

    /// What is shown is shown: every change that is over is answered, as a movement is. What tells no run is looked at
    /// here - after a frame, a render and a turn's drain alike: an engine stopped or gone may leave no frame to come.
    /// Design: docs/design/host/motion.md#a-change-and-what-it-started
    func answer() {
        for group in waiting {
            engineFrame(of: group)
            if group.framesLeft == 0 {
                // No run came for them: they stand where they were sent.
                for (state, lanes) in group.states { group.arrived[state, default: []].formUnion(lanes) }
                group.states.removeAll()
            }
            childrenFollow(in: group)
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

extension Dictionary where Value == Lanes {
    /// Takes `lanes` out of those `key` holds; an entry of none is no entry.
    fileprivate mutating func take(_ lanes: Lanes, of key: Key) {
        guard let left = self[key]?.subtracting(lanes) else { return }
        self[key] = left.isEmpty ? nil : left
    }
}
