// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What of a control a style is worn for, over the style every control of its type gets: the value of one of its
/// members - a button's role, a picker's presentation - or the element its kind names - a text field's.
/// Design: docs/design/views/styles.md#a-style-for-a-variant
struct StyleVariant: Equatable {
    /// The node type of the controls wearing it.
    let target: NodeType

    /// The member's value they hold; nil where the node type alone says the variant.
    let held: Held?

    /// A member's value, and what a control saying none of the member holds - a picker is a menu, a button an
    /// ordinary one.
    struct Held: Equatable {
        let member: PropertyKey
        let value: MemberValue
        let unsaid: MemberValue?
    }

    init<Owner: ElementContract, Value>(
        _ member: ElementProperty<Owner, Value>, _ value: Value, unsaid: Value? = nil
    ) {
        target = Owner.nodeType
        held = Held(member: member.token, value: value.memberValue, unsaid: unsaid?.memberValue)
    }

    /// The variant of a control of several kinds that `element` is the element of.
    init(element: any ElementContract.Type) {
        target = element.nodeType
        held = nil
    }

    /// Whether `node` is of the variant.
    func worn(by node: Node) -> Bool {
        guard node.type == target else { return false }
        guard let held else { return true }
        return (node.properties[held.member] ?? held.unsaid) == held.value
    }
}
