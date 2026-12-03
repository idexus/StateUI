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

        /// The identities a list wrote for one of its items, in the order they show; nil on what is no list.
        var items: ((Any) -> [String])?
    }

    /// The elements it is pinned on, in the order pinned.
    private(set) var pins: [Pin] = []

    nonisolated init() {}

    /// Pins it on the `type` element owning `runs`, standing at `place`; an element already wearing it stays one
    /// pin. A list described anew says its `items` anew; one left standing keeps what it said.
    func pin(on runs: ElementRuns, at place: [ElementID], type: NodeType, items: ((Any) -> [String])?) {
        let owner = ObjectIdentifier(runs)
        if let index = pins.firstIndex(where: { $0.owner == owner }) {
            pins[index].place = place
            pins[index].type = type
            if let items { pins[index].items = items }
        } else {
            pins.append(Pin(owner: owner, place: place, type: type, items: items))
        }
    }

    /// Takes it off the element owning `runs`: it wears the handle no more, or left.
    func unpin(from runs: ElementRuns) {
        let owner = ObjectIdentifier(runs)
        pins.removeAll { $0.owner == owner }
    }

    /// The one element it is pinned on, or why it is on none.
    var pinned: Pin {
        get throws {
            guard let pin = pins.first else { throw StateUIError.controlOnNoView }
            guard pins.count == 1 else { throw StateUIError.controlOnSeveralViews }
            return pin
        }
    }

    /// The act argument naming the one element it is pinned on - each key from the root down, a number or the
    /// author's name as text - or why it names none.
    var target: MemberValue {
        get throws { Self.argument(try pinned.place) }
    }

    /// The same for `act`, a member of `owner`, where the element takes it: its contract is known, wears `owner`,
    /// and `owner` declares the act. An act the element does not take is refused here, before anything is sent.
    /// Design: docs/design/core/acts.md#an-act-the-control-takes
    func target(taking act: any KeyedMember, of owner: any Contract.Type, named name: String) throws -> MemberValue {
        let pin = try pinned
        guard WornMembers.element(pin.type, takes: act, of: owner) else {
            throw StateUIError.notAnAct(act: name, control: WornMembers.name(of: pin.type))
        }
        return Self.argument(pin.place)
    }

    /// A place as an act names it.
    private static func argument(_ place: [ElementID]) -> MemberValue {
        .values(place.map { key in
            switch key {
            case .numbered(let number): .number(Double(number))
            case .named(let name): .string(name)
            }
        })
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
