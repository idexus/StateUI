// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostRecord {
    /// The members of the look a bar's items wear where a host draws the bar itself, each on every item wearing it,
    /// realized in full: on each item, its style, its background and the pointer over it, a press on a button, the
    /// box and the words - `BorderElement`'s, `PaddingElement`'s, `TextColorElement`'s and `FontElement`'s - and the
    /// room between the bar's groups and inside a group; words on a bar wear the same but the pointer and the press. Each is judged on the items alone, never on a view wearing
    /// the same tier. A host judges them all alike.
    /// Design: docs/design/host/pages.md#a-bars-items-in-the-applications-look
    public static var barItemStyling: [HostRecord] {
        barItemStyling(tier: { .complete($0) }, item: { .complete($0, on: $1) })
    }

    /// The members of the look a bar's items wear, each on every item wearing it, not planned on a host whose bar
    /// is the platform's own: `reason` says why.
    public static func barItemStyling(notPlanned reason: String) -> [HostRecord] {
        barItemStyling(tier: { .notPlanned($0, reason: reason) }, item: { .notPlanned($0, on: $1, reason: reason) })
    }

    /// The records `tier` and `item` make of each member.
    private static func barItemStyling(
        tier: (any ContractMember) -> HostRecord, item: (any ContractMember, any Contract.Type) -> HostRecord
    ) -> [HostRecord] {
        let own: [any ContractMember] = StyledElementContract.members + BackgroundElementContract.members
            + HoverElementContract.members
        let box = BorderElementContract.members + PaddingElementContract.members
        let words = TextColorElementContract.members + FontElementContract.members
        let buttons: [any Contract.Type] = [ToolbarButtonContract.self, ToolbarToggleContract.self]
        let items: [any Contract.Type] = buttons + [ToolbarGroupContract.self]
        let pressed = PressElementContract.members.flatMap { member in buttons.map { item(member, $0) } }
        // Words nobody chooses take the look without the pointer's states.
        let label = StyledElementContract.members + BackgroundElementContract.members + box + words
        return [tier(BarElementContract.barGroupSpacing), tier(BottomBarElementContract.bottomBarGroupSpacing)] + pressed
            + [item(ToolbarGroupContract.spacing, ToolbarGroupContract.self)]
            + items.flatMap { element in (own + box).map { item($0, element) } }
            + buttons.flatMap { element in words.map { item($0, element) } }
            + label.map { item($0, ToolbarLabelContract.self) }
    }
}
