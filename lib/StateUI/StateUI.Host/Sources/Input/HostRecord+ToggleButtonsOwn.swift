// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostRecord {
    /// The members a toggle's button wears that its switch and its box never have - a button's box, and where its
    /// picture stands beside its words and how large - each never on those two forms: `reason` says why. A host
    /// judges them all alike.
    /// Design: docs/design/views/controls.md#a-toggles-form
    public static func toggleButtonsOwn(notPlanned reason: String) -> [HostRecord] {
        let members: [any ContractMember] = BorderElementContract.members + IconPlacementElementContract.members
            + PaddingElementContract.members
        return [ToggleKind.switch, .checkbox].flatMap { form in
            members.map { .notPlanned($0, where: ToggleContract.kind, is: form, reason: reason) }
        }
    }
}
