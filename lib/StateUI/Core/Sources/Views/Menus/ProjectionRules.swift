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

    /// The flags the made node takes from a state, read as it is described: whether a menu entry is enabled.
    var flagsFromAState: Set<PropertyKey> = []

    /// The events whose handlers the made node takes.
    var carriedEvents: Set<EventKey> = []

    /// The kinds of view standing in the view's slots that the caller takes or leaves itself.
    var passedChildren: Set<NodeType> = []

    /// The members `contract` wears, by name: what a node made of it takes as written.
    static func worn(by contract: any ElementContract.Type) -> Set<InternedName> {
        var keys: Set<InternedName> = []
        for worn in contract.worn {
            for case let member as any KeyedMember in worn.members { keys.insert(member.memberKey) }
        }
        return keys
    }
}
