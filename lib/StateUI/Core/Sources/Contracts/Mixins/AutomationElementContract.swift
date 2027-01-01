// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Gives a view, menu entry, toolbar item or page arrangement an identifier for tests and UI automation.
public enum AutomationElementContract: Tier {
    /// The tier's name.
    public static let name = "AutomationElement"

    /// A stable name automation finds the element by. Nothing shows it and no
    /// screen reader says it.
    public static let accessibilityIdentifier = ElementProperty<Self, String>(
        "accessibilityIdentifier", layer: .native)

    /// The tier's own members.
    public static let members: [any ContractMember] = [accessibilityIdentifier]
}
