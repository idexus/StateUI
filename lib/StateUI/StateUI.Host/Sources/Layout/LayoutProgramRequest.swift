// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A change of a layout's places as the element running its program measured it: which change it was - of another
/// description, or of another place the motion set out from - and where it puts each view it moves, asked where the last
/// frame stood - by the view's key.
struct LayoutProgramChange: Equatable {
    var number: UInt64 = 0
    var places: [Int: HostPlacement] = [:]

    /// The views among them no description moved: where the motion set out did, so the parameters sent them.
    var carried: Set<Int> = []
}

/// A change that waits for numbers of a layout's parameters it sent, by its own number: those on their way or just come, and
/// those whose children it already waits for - each by its place among the axes.
/// Design: docs/design/host/layout.md#a-way-waited-for
struct LayoutProgramWatch: Equatable {
    let change: Int
    var coming: Lanes = []
    var come: Lanes = []
}

/// Whose numbers moved a layout's views since its program was last asked, as far as a change waits to know.
/// Design: docs/design/host/layout.md#a-way-waited-for
struct LayoutProgramMoves: Equatable {
    /// Some of the views, by key; or every one that moved.
    enum Views: Equatable {
        case all
        case these(Set<Int>)

        func holds(_ key: Int) -> Bool {
            switch self {
            case .all: true
            case .these(let keys): keys.contains(key)
            }
        }
    }

    /// The views each change's numbers moved, on their way there; and those moved by numbers of its that had come, sent on
    /// since by something else.
    var sent: [Int: Views] = [:]
    var sentOn: [Int: Views] = [:]

    /// The changes that wait for the layout's numbers, whether or not those moved.
    var waiting: Set<Int> = []

    /// The changes whose numbers moved the view `key`.
    func senders(of key: Int) -> Set<Int> { Set(sent.filter { $0.value.holds(key) }.keys) }
}

/// What an element running a layout program keeps to ask it in its own frame: where its motion set out, and what
/// it last asked - by which a change of the description is measured.
/// Design: docs/design/host/layout.md#asked-in-the-hosts-frame
struct LayoutProgramRequest {
    /// What the element last asked the program, and what it was answered.
    private struct Asked: Equatable {
        var slot: UInt64
        var revision: UInt64
        var samples: [Double]
        var from: [Double]
        var room: Size
        var targets: [Int: HostPlacement]
    }

    private var last: Asked?

    /// Where the motion set out, the parameters' numbers as they stood then.
    var from: [Double]?

    /// The last change of the places that moved a view.
    private(set) var change = LayoutProgramChange()

    /// The views another description put elsewhere, by key, in order, as the program was last asked - nil where that was no
    /// other description - and whose numbers moved its views then.
    private var asked: (described: [Int]?, moves: LayoutProgramMoves) = (nil, LayoutProgramMoves())

    /// Takes what the ask since the last take said of the description and of the changes.
    mutating func takeAsked() -> (described: [Int]?, moves: LayoutProgramMoves) {
        defer { asked = (nil, LayoutProgramMoves()) }
        return asked
    }

    /// Asks `program` its places at `samples` in `room`, the motion having set out from `from`. Another
    /// description, or another place the motion set out from, is measured first: asked where the last frame
    /// stood, each view it puts elsewhere than it was put is a change's - so the arithmetic is asked last where
    /// the parameters stand. For the changes `watches` that wait for its numbers, which views those moved is noted - on their
    /// way there only where a view `follows` its place, or the motion set out anew. Nil for a program that answers at no
    /// parameters.
    @MainActor
    mutating func ask(
        _ program: HostLayoutProgram, at samples: [Double], from: [Double], in room: Size, for watches: [LayoutProgramWatch] = [],
        follows: () -> Bool = { true }
    ) -> HostLayoutAnswer? {
        guard let place = program.place else { return nil }

        // Each layout numbers its builds from one: another build is another number, or another layout's.
        let another = last.map { $0.slot != program.slot || $0.revision != program.revision } ?? true
        asked = (another ? [] : nil, LayoutProgramMoves(waiting: Set(watches.map(\.change))))
        if let last, another || last.from != from {
            func moved(settingOut from: [Double]) -> [Int: HostPlacement] {
                let views = place(last.samples, from, last.room.width, last.room.height).children
                return Dictionary(views.filter { last.targets[$0.key] != $0.target }.map { ($0.key, $0.target) }) { $1 }
            }
            let places = moved(settingOut: from)
            if !places.isEmpty {
                // Built again to say the same, only the other place the motion set out from moved a view; and one the two
                // moved back where it stood is sent nowhere.
                if another {
                    let said = last.from == from ? places : moved(settingOut: last.from)
                    asked.described = places.keys.filter { said[$0] != nil }.sorted()
                }
                change = LayoutProgramChange(
                    number: change.number &+ 1, places: places,
                    carried: Set(places.keys).subtracting(asked.described ?? []))
            }
        }
        let probes = probes(
            for: watches, at: samples, from: from, in: room, another: another, follows: follows, place: place)
        let answer = place(samples, from, room.width, room.height)
        if !probes.isEmpty {
            let targets = Self.targets(of: answer)
            func moved(_ before: [Int: HostPlacement]) -> Set<Int> { Set(before.filter { targets[$0.key] != $0.value }.keys) }
            for probe in probes {
                switch probe.of {
                case .sent(let change): asked.moves.sent[change] = .these(moved(probe.targets))
                case .sentOn(let change): asked.moves.sentOn[change] = .these(moved(probe.targets))
                case .together(let changes):
                    // One no change alone keeps back is each one's that is enough to bring it there, whoever else sends it.
                    let left = moved(probe.targets).filter { asked.moves.senders(of: $0).isEmpty }
                    for (change, alone) in changes {
                        guard case .these(let own)? = asked.moves.sent[change] else { continue }
                        asked.moves.sent[change] = .these(own.union(alone.map { left.subtracting(moved($0)) } ?? left))
                    }
                }
            }
        }
        last = Asked(
            slot: program.slot, revision: program.revision, samples: samples, from: from, room: room,
            targets: Self.targets(of: answer))
        return answer
    }

    /// Where the views would stand without the numbers of a change that waits, of one's sent on since, or with none moved.
    private struct Probe {
        enum Of { case sent(Int), sentOn(Int), together([(change: Int, alone: [Int: HostPlacement]?)]) }
        let of: Of
        let targets: [Int: HostPlacement]
    }

    private static func targets(of answer: HostLayoutAnswer) -> [Int: HostPlacement] {
        Dictionary(answer.children.map { ($0.key, $0.target) }) { first, _ in first }
    }

    /// Asks, for each change of `watches` a number of which moved since the last ask, where the views would stand had it not:
    /// what stands elsewhere then, the change moved. Where nothing else moved, whatever moved is its, and nothing is asked.
    /// Design: docs/design/host/layout.md#a-way-waited-for
    private mutating func probes(
        for watches: [LayoutProgramWatch], at samples: [Double], from: [Double], in room: Size, another: Bool,
        follows: () -> Bool, place: ([Double], [Double], Double, Double) -> HostLayoutAnswer
    ) -> [Probe] {
        guard !watches.isEmpty, let last, last.samples.count == samples.count, last.from.count == samples.count,
              from.count == samples.count
        else { return [] }

        let standing = Lanes(samples.indices.filter { last.samples[$0] != samples[$0] })
        let setOut = Lanes(from.indices.filter { last.from[$0] != from[$0] })
        let moved = standing.union(setOut)
        guard !moved.isEmpty else { return [] }

        /// Where the views would stand with the numbers `lanes` where they stood, and the others where they are.
        func without(_ lanes: Lanes) -> [Int: HostPlacement] {
            var (at, start) = (samples, from)
            for lane in samples.indices where lanes.holds(lane) { (at[lane], start[lane]) = (last.samples[lane], last.from[lane]) }
            return Self.targets(of: place(at, start, room.width, room.height))
        }
        let alone = !another && last.room == room
        var probes: [Probe] = []
        var (senders, all): ([(change: Int, lanes: Lanes)], Lanes) = ([], [])
        // A view that answers a change alone goes with its place, nothing of it behind: unless a jumping room sends it off,
        // or it is described anew - it may follow its place from now on.
        let comeOnBehind = another || last.room != room || !setOut.isEmpty || follows()
        for watch in watches {
            let (coming, come) = (watch.coming.intersection(moved), watch.come.intersection(standing))
            if !coming.isEmpty, comeOnBehind {
                if alone, moved.isSubset(of: coming) {
                    asked.moves.sent[watch.change] = .all
                } else {
                    probes.append(Probe(of: .sent(watch.change), targets: without(coming)))
                    senders.append((watch.change, coming))
                    all.formUnion(coming)
                }
            }
            if !come.isEmpty {
                if alone, moved.isSubset(of: come) {
                    asked.moves.sentOn[watch.change] = .all
                } else {
                    probes.append(Probe(of: .sentOn(watch.change), targets: without(come)))
                }
            }
        }
        let others = !moved.isSubset(of: all)
        if senders.count > 1 || (others && !senders.isEmpty) {
            // Of two senders alone, neither kept it back: each is enough. Beside anyone else, one may have nothing to do with it.
            let asksEach = senders.count > 2 || others
            probes.append(Probe(
                of: .together(senders.map { ($0.change, asksEach ? without(moved.subtracting($0.lanes)) : nil) }),
                targets: alone ? last.targets : without(moved)))
        }
        return probes
    }
}
