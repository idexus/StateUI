// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a control standing an author's views in place of its words and picture has - a button's, a toggle's, a link's.
public enum ControlContentElementContract: Tier {
    /// The tier's name.
    public static let name = "ControlContentElement"

    /// Whether the control stands the content it holds in place of its words and picture; a control is made anew
    /// when it changes.
    @_spi(Host) public static let showsContent = ElementProperty<Self, Bool>(
        "showsContent", layer: .adaptive, remakes: true)

    /// The tier's own members.
    public static let members: [any ContractMember] = [showsContent]
}
