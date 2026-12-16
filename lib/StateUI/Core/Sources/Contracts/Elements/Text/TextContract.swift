// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A read-only piece of text.
public enum TextContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Text"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// Text is a view of words in a font - aligned, spaced, decorated and
    /// padded.
    public static let tiers: [any Tier.Type] = [
        ViewContract.self, TextualElementContract.self, FontElementContract.self,
        TextAlignmentElementContract.self, LineHeightElementContract.self, LetterSpacingElementContract.self,
        TextDecorationsElementContract.self, PaddingElementContract.self,
        LineBreakElementContract.self,
    ]

    /// How many lines show before the text is cut; -1 for no limit.
    public static let maximumLines = ElementProperty<Self, Int>(
        "maximumLines", layer: .native, travels: false)

    /// Where the text sits down its element - a field's or a picker's text
    /// sits where its control puts it.
    public static let verticalTextAlignment = ElementProperty<Self, VerticalTextAlignment>(
        "verticalTextAlignment", layer: .native)

    /// Whether the user can select the words and copy them. Another value
    /// makes the text anew: a toolkit may show selectable words in another
    /// control.
    public static let isSelectable = ElementProperty<Self, Bool>("isSelectable", layer: .native, remakes: true)

    /// The element's own members.
    public static let members: [any ContractMember] = [maximumLines, verticalTextAlignment, isSelectable]
}
