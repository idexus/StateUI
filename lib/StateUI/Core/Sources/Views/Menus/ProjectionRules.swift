// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How a context takes what is written on a view standing there.
struct ProjectionRules {
    /// The members the caller carries itself - the words, the value - which the walk passes by.
    var own: Set<PropertyKey> = []

    /// The members the made node takes as written: those its contract wears.
    var carried: Set<InternedName>

    /// The members whose being written keeps the view off: a behavior the context cannot honor.
    var refusing: Set<PropertyKey> = []

    /// The members the made node takes from a state, read as it is described: whether an entry is enabled.
    var readStates: Set<PropertyKey> = []

    /// The events whose handlers the made node takes.
    var carriedEvents: Set<EventKey> = []

    /// The kinds of view standing in the view's slots that the caller takes or leaves itself.
    var passedChildren: Set<NodeType> = []

    /// The states the view declares it is in that the made node takes - a bar's button's look follows the pointer
    /// as a page's does - each with the setters of what the made node wears.
    var carriedControlStates: Set<InternedName> = []

    /// Where a picture stands and how large on a page: passed by in silence.
    /// Design: docs/design/views/builders.md#a-label-read-by-what-shows-it
    static let pageLook: Set<PropertyKey> = [
        IconPlacementElementContract.iconSide.token, IconPlacementElementContract.iconSize.token,
        IconPlacementElementContract.iconSpacing.token, PickerContract.iconSides.token,
    ]

    /// Whether the made node takes the keyed style the view asks for, as a bar's action does.
    var carriesStyle = false

    /// A search field keeps its handle when its bar takes over the field.
    var carriesControl = false

    /// The members `contract` wears, by name: what a node made of it takes as written.
    static func worn(by contract: any ElementContract.Type) -> Set<InternedName> {
        var keys: Set<InternedName> = []
        for worn in contract.worn {
            for case let member as any KeyedMember in worn.members { keys.insert(member.memberKey) }
        }
        return keys
    }
}
