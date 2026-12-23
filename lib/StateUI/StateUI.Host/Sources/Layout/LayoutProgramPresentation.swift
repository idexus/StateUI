// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an element running a layout program shows of the program's answers: each child where the layout puts it -
/// moved by what its own press answers - shifted by its body - set out at a change of the layout, carried by a
/// place that moves, stepped on the display's frames - or exactly where the hand holds it.
/// Design: docs/design/host/layout.md#bodies
struct LayoutProgramPresentation {
    /// Where a child's layout last put it, and where the element showed it.
    private struct Stood {
        var target: HostPlacement
        var shown: HostPlacement
    }

    /// The answer shown, which a frame with no new one steps again.
    private var answer = HostLayoutAnswer()

    /// The change of the layout last set out; nil before any answer was taken.
    private var applied: UInt64?

    /// Where each child stood at the last answer or frame, by its key.
    private var stood: [Int: Stood] = [:]

    private var bodies = LayoutBodies()

    /// What decides a child's body, and whether the user asked for less motion, as the last answer was taken.
    private var layoutBodies = LayoutBody.onChange()
    private var reducesMotion = false

    /// The offset each child's press last moved its place by, and each child a hand holds by itself as it was
    /// shown when the hand took it, by key.
    /// Design: docs/design/host/interaction.md#a-views-own-press-and-drag
    private var offsets: [Int: PresentationOffset] = [:]
    private var taken: [Int: HostPlacement] = [:]

    /// The room the last answer was taken in; nil before one said its room.
    private var lastRoom: Size?

    /// The ways waited for that ended since they were last told: each its number, and whether its child came to its place.
    private var endedWays: [(way: Int, arrived: Bool)] = []

    /// Whether a child is still on its way to its place.
    var moves: Bool { !bodies.isEmpty }

    /// How many ways somebody waits for.
    var waysWaitedFor: Int { bodies.ways.count }

    /// Whether a child follows its place: what moved each is told apart then.
    var follows: Bool { layoutBodies.host?.follows == true || answer.children.contains { $0.body?.host?.follows == true } }

    /// Takes the way the child `key` is on, by its number, for whoever waits for it; nil where it stands at its place.
    mutating func way(of key: Int) -> Int? { bodies.way(of: key) }

    /// Takes the ways of the children `lanes` of the parameters sent on their way - carried along by their places, or set
    /// off by where the motion set out.
    mutating func ways(sentBy lanes: Lanes) -> [Int] {
        bodies.bodies.keys.sorted().compactMap { key in
            let own = lanes.intersection(bodies[key]?.carried ?? [])
            return own.isEmpty ? nil : bodies.way(of: key, sentBy: own)
        }
    }

    /// Lets go of the ways of the children another description sends off them - `keys`, which it puts elsewhere, and those it
    /// leaves out of its `answer` - and answers their numbers.
    mutating func dropWays(of keys: [Int], leftOutOf answer: HostLayoutAnswer, holdsChildren: Bool) -> [Int] {
        guard !bodies.ways.isEmpty else { return [] }

        let standing = answer.children.isEmpty && holdsChildren ? nil : Set(answer.children.map(\.key))
        return bodies.dropWays { keys.contains($0.view) || standing?.contains($0.view) == false }
    }

    /// Takes the ways that ended since the last take.
    mutating func takeEndedWays() -> [(way: Int, arrived: Bool)] {
        defer { endedWays.removeAll() }
        return endedWays
    }

    /// Takes `answer` at `now` and says where each child is shown, in the children's order. A child is the body it
    /// says itself, else `layoutBodies`, its layout's for every child. A `change` the element has not set out yet
    /// sets each child it names out from where it was shown - one never shown, from nothing - at the speed it had,
    /// or the hand's; a child following its place is carried by its place's move; less motion, and a child of no
    /// body, stand at their places.
    mutating func take(
        _ answer: HostLayoutAnswer, change: LayoutProgramChange = LayoutProgramChange(),
        moves: LayoutProgramMoves = LayoutProgramMoves(), layoutBodies: LayoutBody = .onChange(),
        locals: [HandOffsetSprings] = [], room: Size? = nil, at now: Double, reducesMotion: Bool
    ) -> [HostPlacement] {
        endWays(sentOnBy: moves, to: answer)
        // The first answer shows the layout as it stands: nothing was shown for a change to set out from.
        let sets = applied != nil && applied != change.number
        applied = change.number
        self.layoutBodies = layoutBodies
        self.reducesMotion = reducesMotion
        // The room moved by itself since the last answer: a child put further than it moved jumps, and sets out from
        // where it was shown as a change's would. Design: docs/design/host/motion.md#a-place-jumping-as-its-room-moves
        let roomMoved = room.flatMap { room in lastRoom.map { Size(width: room.width - $0.width, height: room.height - $0.height) } }
            .flatMap { $0.width != 0 || $0.height != 0 ? $0 : nil }
        if let room { lastRoom = room }

        var bodied = Set<Int>()
        for view in answer.children {
            guard !view.target.measuringOnly, stood[view.key]?.target.measuringOnly != true,
                  let body = (view.body ?? layoutBodies).host, !reducesMotion else { continue }

            bodied.insert(view.key)
            var last = stood[view.key]?.target
            if sets, let discrete = change.places[view.key] {
                let shift = stood[view.key].map { LayoutShift(from: $0.shown, to: discrete) } ?? .joining(discrete)
                let going = bodies[view.key]
                if shift != .none || going != nil {
                    let velocity = going?.velocity ?? LayoutShift.none.lanes
                    bodies.set(
                        view.key, lanes: shift.lanes, velocity: velocity, spring: body, at: now,
                        carried: change.carried.contains(view.key)
                            ? moves.of(view.key).intersection(moves.setOut).union(going?.carried ?? []) : [])
                }
                last = discrete
            } else if let roomMoved, let standing = stood[view.key],
                      PlaceJump.jumps(from: standing.target.bounds, to: view.target.bounds, as: roomMoved) {
                let going = bodies[view.key]
                bodies.set(view.key, lanes: LayoutShift(from: standing.shown, to: view.target).lanes,
                           velocity: going?.velocity ?? LayoutShift.none.lanes, spring: body, at: now,
                           carried: going?.carried ?? [])
                last = view.target
            }
            if body.follows, let last, last != view.target {
                bodies.carry(
                    view.key, by: LayoutShift(from: last, to: view.target).lanes, spring: body, at: now,
                    numbers: moves.of(view.key))
            }
        }
        bodies.keep(only: bodied)
        endWays(of: answer, bodied: bodied, holdsChildren: !locals.isEmpty)
        self.answer = answer
        return step(to: now, locals: locals)
    }

    /// Ends the ways of the children `answer` leaves with no body: one at its place has come to it, one gone never does. An
    /// answer of nothing for a layout that holds children is a room of nothing, and ends none.
    private mutating func endWays(of answer: HostLayoutAnswer, bodied: Set<Int>, holdsChildren: Bool) {
        guard !bodies.ways.isEmpty, !answer.children.isEmpty || !holdsChildren else { return }

        let standing = Set(answer.children.map(\.key))
        endedWays += bodies.dropWays { !standing.contains($0.view) }.map { ($0, false) }
        endedWays += bodies.dropWays { !bodied.contains($0.view) }.map { ($0, true) }
    }

    /// Ends the ways a number sent whose child the same number, sent on, now puts elsewhere.
    private mutating func endWays(sentOnBy moves: LayoutProgramMoves, to answer: HostLayoutAnswer) {
        guard !moves.standing.isEmpty, bodies.ways.values.contains(where: { !$0.lanes.isEmpty }) else { return }

        let moved = Set(answer.children.filter { view in stood[view.key].map { $0.target != view.target } ?? false }.map(\.key))
        endedWays += bodies.dropWays { way in
            moved.contains(way.view) && !moves.of(way.view).intersection(moves.standing).isDisjoint(with: way.lanes)
        }.map { ($0, false) }
    }

    /// Where the child at `index` of the answer is shown and where its layout puts it, while the two differ.
    func travel(at index: Int) -> (standing: Rect, destination: Rect)? {
        guard answer.children.indices.contains(index), let child = stood[answer.children[index].key],
              child.shown.bounds != child.target.bounds
        else { return nil }
        return (child.shown.bounds, child.target.bounds)
    }

    /// Steps the bodies to `now` and says where each child of the answer last taken is shown, the children's own
    /// presses and holds - `locals`, in the children's order - laid over the layout's places.
    mutating func step(to now: Double, locals: [HandOffsetSprings] = []) -> [HostPlacement] {
        func local(at index: Int) -> HandOffsetSprings {
            locals.indices.contains(index) ? locals[index] : HandOffsetSprings()
        }
        func body(of child: HostLayoutChild) -> HostLayoutBody? {
            reducesMotion ? nil : (child.body ?? layoutBodies).host
        }
        // A press moves its view's place: a body following its layout is carried by that move as by any other.
        for (index, view) in answer.children.enumerated() {
            let (offset, before) = (local(at: index).pressed, offsets[view.key] ?? .identity)
            guard offset != before else { continue }

            offsets[view.key] = offset == .identity ? nil : offset
            if let body = body(of: view), body.follows {
                let moved = LayoutShift(from: before.applied(to: view.target), to: offset.applied(to: view.target))
                bodies.carry(view.key, by: moved.lanes, spring: body, at: now)
            }
        }
        // A view the hand let go sets out from where it was shown, at the hand's speed - one of no body is at
        // its place at once.
        for (index, view) in answer.children.enumerated() where taken[view.key] != nil && local(at: index).held == nil {
            taken[view.key] = nil
            guard let body = body(of: view), let shown = stood[view.key]?.shown else { continue }

            var velocity = LayoutShift.none.lanes
            velocity[LayoutShift.x] = local(at: index).letGo.x
            velocity[LayoutShift.y] = local(at: index).letGo.y
            let from = LayoutShift(from: shown, to: local(at: index).pressed.applied(to: view.target))
            bodies.set(view.key, lanes: from.lanes, velocity: velocity, spring: body, at: now)
        }
        endedWays += bodies.step(to: now).map { ($0, true) }

        var standing: [Int: Stood] = [:]
        standing.reserveCapacity(answer.children.count)
        var held: [Int] = []
        var shown = answer.children.enumerated().map { index, view -> HostPlacement in
            let target = local(at: index).pressed.applied(to: view.target)
            var placement = bodies[view.key].map { LayoutShift(lanes: $0.lanes).applied(to: target) } ?? target
            if let moved = local(at: index).held {
                // Taken as it was last shown, and pinned to the hand from there whatever its place does meanwhile.
                let from = taken[view.key] ?? stood[view.key]?.shown ?? target
                taken[view.key] = from
                placement = target.pinned(to: from, moved: moved)
                held.append(index)
            }
            standing[view.key] = Stood(target: view.target, shown: placement)
            return placement
        }
        taken = taken.filter { standing[$0.key] != nil }
        if !offsets.isEmpty { offsets = offsets.filter { standing[$0.key] != nil } }
        Self.raise(held, in: &shown)
        stood = standing
        return shown
    }

    /// Ranks the views at `held` over every other of `shown`: one above the highest - the others ranked anew, in
    /// their order, where that is the highest an integer holds.
    private static func raise(_ held: [Int], in shown: inout [HostPlacement]) {
        guard !held.isEmpty else { return }

        let others = shown.indices.filter { !held.contains($0) }
        var top = others.map { shown[$0].zIndex }.max() ?? 0
        if top > .max - held.count {
            let ordered = others.sorted { shown[$0].zIndex != shown[$1].zIndex ? shown[$0].zIndex < shown[$1].zIndex : $0 < $1 }
            for (rank, index) in ordered.enumerated() { shown[index] = shown[index].ranked(rank) }
            top = ordered.count - 1
        }
        for (place, index) in held.enumerated() { shown[index] = shown[index].ranked(top + 1 + place) }
    }
}
