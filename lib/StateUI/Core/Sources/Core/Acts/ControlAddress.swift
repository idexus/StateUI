// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where a `Control` is pinned: the elements wearing it now - none, one, or by an author's slip several - each by
/// the runs it owns while it stands, with the keys an act names it by. The differ pins and unpins as elements are
/// described and leave; nothing here is a state, so no body hears of it.
/// Design: docs/design/core/acts.md#a-handle-on-a-control
@MainActor
final class ControlAddress {
    /// One element the handle is pinned on.
    struct Pin {
        /// The element, by the runs it keeps for as long as it is the same one.
        let owner: ObjectIdentifier

        /// Where it stands: the keys from the root down to it.
        var place: [ElementID]

        /// The kind of element it is, whose contract says what acts it takes.
        var type: NodeType
    }

    /// The elements it is pinned on, in the order pinned.
    private(set) var pins: [Pin] = []

    nonisolated init() {}

    /// Pins it on the `type` element owning `runs`, standing at `place`; an element already wearing it stays one
    /// pin.
    func pin(on runs: ElementRuns, at place: [ElementID], type: NodeType) {
        let owner = ObjectIdentifier(runs)
        if let index = pins.firstIndex(where: { $0.owner == owner }) {
            pins[index].place = place
            pins[index].type = type
        } else {
            pins.append(Pin(owner: owner, place: place, type: type))
        }
    }

    /// Takes it off the element owning `runs`: it wears the handle no more, or left.
    func unpin(from runs: ElementRuns) {
        let owner = ObjectIdentifier(runs)
        pins.removeAll { $0.owner == owner }
    }

    /// The act argument naming the one element it is pinned on - each key from the root down, a number or the
    /// author's name as text - or why it names none.
    var target: MemberValue {
        get throws {
            guard let pin = pins.first else { throw StateUIError.controlOnNoView }
            guard pins.count == 1 else { throw StateUIError.controlOnSeveralViews }
            return .values(pin.place.map { key in
                switch key {
                case .numbered(let number): .number(Double(number))
                case .named(let name): .string(name)
                }
            })
        }
    }

    /// Says, once a walk is done, that it stands on several views - once for the views it stands on.
    func settle() {
        guard pins.count > 1 else { return }
        let places = pins.map { pin in
            pin.place.map { key in
                switch key {
                case .numbered(let number): "#\(number)"
                case .named(let name): name
                }
            }
            .joined(separator: "/")
        }
        .joined(separator: ", ")
        complain("One Control is pinned on \(pins.count) views (\(places)): a handle is for ONE control, and an act "
            + "through it throws until it is on one. Keep a handle for each.")
    }
}
