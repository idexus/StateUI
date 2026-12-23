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

/// What an element running a layout program keeps to ask it in its own frame: where its motion set out, and what
/// it last asked - by which a change of the description is measured.
/// Design: docs/design/host/layout.md#asked-in-the-hosts-frame
struct LayoutProgramRequest: Equatable {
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

    /// The views another description put elsewhere, by key, in order, as the program was last asked; nil where that was no
    /// other description.
    private var described: [Int]?

    /// Takes what the description asked since the last take put elsewhere; nil where none was.
    mutating func takeDescribed() -> [Int]? {
        defer { described = nil }
        return described
    }

    /// Asks `program` its places at `samples` in `room`, the motion having set out from `from`. Another
    /// description, or another place the motion set out from, is measured first: asked where the last frame
    /// stood, each view it puts elsewhere than it was put is a change's - so the arithmetic is asked last where
    /// the parameters stand. Nil for a program that answers at no parameters.
    @MainActor
    mutating func ask(
        _ program: HostLayoutProgram, at samples: [Double], from: [Double], in room: Size
    ) -> HostLayoutAnswer? {
        guard let place = program.place else { return nil }

        // Each layout numbers its builds from one: another build is another number, or another layout's.
        let another = last.map { $0.slot != program.slot || $0.revision != program.revision } ?? true
        if another { described = [] }
        if let last, another || last.from != from {
            func moved(settingOut from: [Double]) -> [Int: HostPlacement] {
                let views = place(last.samples, from, last.room.width, last.room.height).children
                return Dictionary(views.filter { last.targets[$0.key] != $0.target }.map { ($0.key, $0.target) }) { $1 }
            }
            let places = moved(settingOut: from)
            if !places.isEmpty {
                // Built again to say the same, only the other place the motion set out from moved a view.
                if another { described = (last.from == from ? places : moved(settingOut: last.from)).keys.sorted() }
                change = LayoutProgramChange(
                    number: change.number &+ 1, places: places,
                    carried: Set(places.keys).subtracting(another ? described ?? [] : []))
            }
        }
        let answer = place(samples, from, room.width, room.height)
        last = Asked(
            slot: program.slot, revision: program.revision, samples: samples, from: from, room: room,
            targets: Dictionary(answer.children.map { ($0.key, $0.target) }, uniquingKeysWith: { first, _ in first }))
        return answer
    }
}
