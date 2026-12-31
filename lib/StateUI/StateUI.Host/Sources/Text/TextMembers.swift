// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an element showing words takes of the text tiers, read the same on every host: the words in their case,
/// and the look its font and color give them.
/// Design: docs/design/host/tree.md#runs-of-words
@_spi(Host) public enum TextMembers {
    /// What every element showing words takes: the words in their case, their look, and the room around them.
    public static let members = PropertyList(TextElementContract.text, TextualElementContract.textCase)
        + lookMembers + PropertyList(PaddingElementContract.padding)

    /// What a control takes for the words it says - a link's, a toggle's beside its switch or box: the words in their
    /// case and their color.
    public static let captionMembers = PropertyList(
        TextElementContract.text, TextualElementContract.textCase, TextColorElementContract.textColor)

    /// The font of words a control says where its contract gives them one - a toggle's; a link's stand in the
    /// platform's own font.
    public static let captionFontMembers = fontMembers + PropertyList(FontElementContract.isFontAutoScalingEnabled)

    /// What the words' look is made of, which `look` reads: the font, whether it follows the user's text size, and
    /// the words' color.
    public static let lookMembers = fontMembers
        + PropertyList(FontElementContract.isFontAutoScalingEnabled, TextColorElementContract.textColor)

    /// What the words' font is made of: its style, size, weight, slant and family.
    public static let fontMembers = PropertyList(
        FontElementContract.textRole, FontElementContract.fontSize, FontElementContract.fontWeight,
        FontElementContract.fontAttributes, FontElementContract.fontFamily)

    /// A toggle's words beside it in their case, whether or not they changed; empty where it says none.
    @MainActor
    public static func caption<Realized>(_ values: ElementValues<Realized>) -> String {
        let text = values[TextElementContract.text] ?? ""
        return values[TextualElementContract.textCase]?.applied(to: text) ?? text
    }

    /// The look of the words a control says: their color, and the font the tree gives them where the control wears
    /// one - the platform's own where it says none.
    @MainActor
    public static func captionLook<Realized>(_ values: ElementValues<Realized>) -> TextLook {
        look(of: values)
    }

    /// The words in their case, where the words or their case changed; nil where neither did.
    @MainActor
    public static func words<Realized>(_ values: ElementValues<Realized>) -> String? {
        guard values.changed(TextElementContract.text) || values.changed(TextualElementContract.textCase) else {
            return nil
        }
        let text = values[TextElementContract.text] ?? ""
        return values[TextualElementContract.textCase]?.applied(to: text) ?? text
    }

    /// The look the font, its scaling and the color give the words, where one of them changed; nil where none did.
    @MainActor
    public static func look<Realized>(_ values: ElementValues<Realized>) -> TextLook? {
        guard values.changed(FontElementContract.textRole) || values.changed(FontElementContract.fontWeight)
            || values.changed(FontElementContract.fontSize) || values.changed(FontElementContract.fontAttributes)
            || values.changed(FontElementContract.fontFamily) || values.changed(TextColorElementContract.textColor)
            || values.changed(FontElementContract.isFontAutoScalingEnabled)
        else { return nil }
        return look(of: values)
    }

    /// The look the font and the color give the words, each member as `value` reads it - an element no registry
    /// realizes, a bar's item drawn by its host.
    public static func look(reading value: (PropertyKey) -> MemberValue?) -> TextLook {
        var look = TextLook()
        look.role = value(.textRole).flatMap(TextRole.init(memberValue:))
        look.size = value(.fontSize)?.number
        look.weight = value(.fontWeight).flatMap(FontWeight.init(memberValue:))
        look.attributes = value(.fontAttributes).flatMap(FontAttributes.init(memberValue:)) ?? []
        look.attributesGiven = value(.fontAttributes) != nil
        look.family = value(.fontFamily).flatMap(FontFamily.init(memberValue:))
        look.color = value(.textColor)
        look.scales = value(.isFontAutoScalingEnabled)?.bool ?? true
        return look
    }

    /// The look the font and the color give the words, whether or not they changed.
    @MainActor
    public static func look<Realized>(of values: ElementValues<Realized>) -> TextLook {
        var look = TextLook()
        look.role = values[FontElementContract.textRole]
        look.size = values[FontElementContract.fontSize]
        look.weight = values[FontElementContract.fontWeight]
        look.attributes = values[FontElementContract.fontAttributes] ?? []
        look.attributesGiven = values[FontElementContract.fontAttributes] != nil
        look.family = values[FontElementContract.fontFamily]
        look.color = values[TextColorElementContract.textColor]?.memberValue
        look.scales = values[FontElementContract.isFontAutoScalingEnabled] ?? true
        return look
    }
}
