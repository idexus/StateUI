// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an element showing words and a picture has - a button, a bar's item: which of them show.
public enum TextAndIconElementContract: Tier {
    /// The tier's name.
    public static let name = "TextAndIconElement"

    /// Which of its words and picture show; words left out still name it to assistive technology. An element with no
    /// picture shows its words whatever this says.
    public static let shows = ElementProperty<Self, TextAndIconShown>("shows", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [shows]
}
