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

/// Which numbers of a layout's parameters moved its views since the program was last asked, each by its place among the
/// axes.
/// Design: docs/design/host/layout.md#a-way-waited-for
struct LayoutProgramMoves: Equatable {
    /// The numbers that stand elsewhere, and those whose motion set out from elsewhere.
    var standing: Lanes = []
    var setOut: Lanes = []

    /// For each view, by key, the numbers that moved it, where other things moved in the same ask; nil where nothing did.
    var told: [Int: Lanes]?

    /// The numbers that moved the view `key`.
    func of(_ key: Int) -> Lanes { told.map { $0[key] ?? [] } ?? standing.union(setOut) }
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
    /// other description - and the numbers that moved its views then.
    private var asked: (described: [Int]?, moves: LayoutProgramMoves) = (nil, LayoutProgramMoves())

    /// Takes what the ask since the last take said of the description and the numbers.
    mutating func takeAsked() -> (described: [Int]?, moves: LayoutProgramMoves) {
        defer { asked = (nil, LayoutProgramMoves()) }
        return asked
    }

    /// Asks `program` its places at `samples` in `room`, the motion having set out from `from`. Another
    /// description, or another place the motion set out from, is measured first: asked where the last frame
    /// stood, each view it puts elsewhere than it was put is a change's - so the arithmetic is asked last where
    /// the parameters stand. Where `follows` - a view follows its place - what moved each view is told apart. Nil for a
    /// program that answers at no parameters.
    @MainActor
    mutating func ask(
        _ program: HostLayoutProgram, at samples: [Double], from: [Double], in room: Size, follows: () -> Bool = { false }
    ) -> HostLayoutAnswer? {
        guard let place = program.place else { return nil }

        // Each layout numbers its builds from one: another build is another number, or another layout's.
        let another = last.map { $0.slot != program.slot || $0.revision != program.revision } ?? true
        asked = (another ? [] : nil, LayoutProgramMoves())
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
        let (held, together) = numbersHeldBack(samples, from, in: room, another: another, follows: follows, place: place)
        let answer = place(samples, from, room.width, room.height)
        if !held.isEmpty {
            let targets = Dictionary(answer.children.map { ($0.key, $0.target) }) { $1 }
            var told: [Int: Lanes] = [:]
            for (lane, before) in held {
                for view in before.children where targets[view.key] != view.target {
                    told[view.key, default: []].formUnion(Lanes([lane]))
                }
            }
            // One no number alone keeps back, though all of them do, is every one's: either was enough.
            for view in together?.children ?? [] where told[view.key] == nil && targets[view.key] != view.target {
                told[view.key] = asked.moves.standing.union(asked.moves.setOut)
            }
            asked.moves.told = told
        }
        last = Asked(
            slot: program.slot, revision: program.revision, samples: samples, from: from, room: room,
            targets: Dictionary(answer.children.map { ($0.key, $0.target) }, uniquingKeysWith: { first, _ in first }))
        return answer
    }

    /// Notes which numbers moved since the last ask; and, where something else moved with one, asks where the views stand
    /// with each number held back where it stood, and with all of them: what moves then is what those numbers move.
    private mutating func numbersHeldBack(
        _ samples: [Double], _ from: [Double], in room: Size, another: Bool, follows: () -> Bool,
        place: ([Double], [Double], Double, Double) -> HostLayoutAnswer
    ) -> (each: [(lane: Int, answer: HostLayoutAnswer)], together: HostLayoutAnswer?) {
        guard let last, last.samples.count == samples.count, last.from.count == samples.count, from.count == samples.count
        else { return ([], nil) }

        let standing = samples.indices.filter { last.samples[$0] != samples[$0] }
        let setOut = from.indices.filter { last.from[$0] != from[$0] }
        asked.moves = LayoutProgramMoves(standing: Lanes(standing), setOut: Lanes(setOut))
        let moved = Set(standing + setOut).sorted()
        guard moved.count > 1 || !moved.isEmpty && (another || last.room != room), !setOut.isEmpty || follows()
        else { return ([], nil) }

        let each = moved.map { lane in
            var (at, start) = (samples, from)
            (at[lane], start[lane]) = (last.samples[lane], last.from[lane])
            return (lane: lane, answer: place(at, start, room.width, room.height))
        }
        return (each, moved.count > 1 ? place(last.samples, last.from, room.width, room.height) : nil)
    }
}
