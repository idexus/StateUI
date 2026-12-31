// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A button with a caption, and a handler for the press.
public enum ButtonContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Button"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// A button is a view with a caption in a font, padded, bordered, with a
    /// picture fitted and placed beside it, and a menu it may open.
    public static let tiers: [any Tier.Type] = [
        ViewContract.self, TextualElementContract.self, LetterSpacingElementContract.self, FontElementContract.self,
        PaddingElementContract.self, BorderElementContract.self, ContentModeElementContract.self, FocusElementContract.self,
        ButtonMenuElementContract.self, TextAndIconElementContract.self, IconPlacementElementContract.self,
        PressElementContract.self,
        ControlContentElementContract.self,
        ClickElementContract.self,
        IconElementContract.self,
        ShortcutElementContract.self,
        LineBreakElementContract.self,
    ]

    /// What the button stands for in its window - its main action, the way out, or one destroying something - drawn
    /// as each platform draws it; Return presses the main action and Escape the way out.
    public static let role = ElementProperty<Self, ButtonRole>("role", layer: .adaptive)

    /// The form it takes - the platform's button or its link - which makes another native control: a button saying
    /// none is the platform's button, and one opening a menu the platform's menu button in either form.
    public static let kind = ElementProperty<Self, ButtonKind>("kind", layer: .adaptive, remakes: true)

    /// The address it opens as it is chosen, handed to the system as `application.launch` hands one, before its
    /// click is heard: what a `Link` holds. A host knows it, so a page's link is one the browser opens in a new tab.
    public static let address = ElementProperty<Self, String>("address", layer: .native)

    /// The element's own members.
    public static let members: [any ContractMember] = [role, kind, address]
}
