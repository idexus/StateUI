// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedTree {
    /// The element an act is aimed at, which its first argument names: where it stands, the keys from the root
    /// down - what a handle or an aim sends - or an element's own id or number alone, the first such from the root.
    /// An act that says what render its caller saw is for the view standing then: one made by a later message, in
    /// the same place, is another view.
    /// - Throws: `ActFailure` where the act names none, none such is on screen, or the one there was made since.
    /// Design: docs/design/host/runtime.md#an-act-is-for-the-view-its-caller-saw
    public func aimed(_ call: HostActCall) throws(ActFailure) -> MountedElement {
        let element = try named(by: call)
        if let seen = call.seen, let made = element.madeIn, PatchIntake.isLater(made, than: seen) {
            throw ActFailure("\(element.id) was made after `\(call.act.name)` was called: an act is for the view "
                + "its caller saw")
        }
        return element
    }

    /// The element the act's first argument names, whenever it was made.
    private func named(by call: HostActCall) throws(ActFailure) -> MountedElement {
        if case .values(let keys)? = call.arguments.first {
            let place = keys.compactMap(Self.key)
            guard !place.isEmpty, place.count == keys.count else {
                throw ActFailure("\(call.act.name) has to say which view it is for")
            }
            guard let element = root?.element(at: place) else {
                throw ActFailure("there is no view \(place.map { "\($0)" }.joined(separator: "/")) on screen")
            }
            return element
        }
        guard let target = call.arguments.first.flatMap(Self.key) else {
            throw ActFailure("\(call.act.name) has to say which view it is for")
        }
        guard let element = root?.first(id: target) else { throw ActFailure("there is no view \(target) on screen") }
        return element
    }

    /// The key `value` names: an author's name as text, a number; nil for anything else.
    private static func key(_ value: MemberValue) -> ElementID? {
        switch value {
        case .string(let name): .named(name)
        case .number: Int(memberValue: value).map(ElementID.numbered)
        default: nil
        }
    }
}
