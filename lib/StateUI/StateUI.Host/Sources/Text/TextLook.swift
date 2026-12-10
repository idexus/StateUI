// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How words look where the tree says, in the contract's terms - each nil or empty for the host's own - which a
/// host turns into its toolkit's attributes.
/// Design: docs/design/host/tree.md#runs-of-words
@_spi(Host) public struct TextLook: Equatable, Sendable {
    /// The step of the platform's type ramp the words are set in.
    public var role: TextRole?

    /// The font's size in points.
    public var size: Double?

    /// The font's weight.
    public var weight: FontWeight?

    /// The font's slant.
    public var attributes: FontAttributes = []

    /// Whether the tree gave the slant - upright included: a toolkit whose theme draws words italic draws them
    /// upright then; given nothing, the theme's own stands.
    public var attributesGiven = false

    /// The font's family: one by name, the platform's own said, or its family of letters one width.
    public var family: FontFamily?

    /// The words' color, as the tree gives it.
    public var color: MemberValue?

    /// What stands behind the words: the run's background as a host that blurs nothing paints it.
    public var background: MemberValue?

    /// The space between the letters, in points.
    public var letterSpacing = 0.0

    /// Whether the tree gave the space between the letters - none included: a run given none stands so in a label
    /// that gives some.
    public var letterSpacingGiven = false

    /// A line's height as a multiple of the font's own.
    public var lineHeight: Double?

    /// The lines under or through the words.
    public var decorations: TextDecorations = []

    /// Whether the tree gave the lines - none included: a run given none stands so in a label that gives some.
    public var decorationsGiven = false

    /// Whether the words' size follows the user's text-size setting.
    public var scales = true

    /// A look saying nothing: the host's own throughout.
    public init() {}

    /// Whether it says any part of the words' font - a style, a size, a weight, a slant or digits, a family, words
    /// that hold still; where it says none, the words stand in the platform's own font.
    public var saysFont: Bool {
        role != nil || size != nil || weight != nil || attributesGiven || family != nil || !scales
    }

    /// The family's name where a toolkit takes a family by its name: the name the tree gives; `monospaced` and
    /// `system` - the toolkit's own names for them - for the platform's family of letters one width and for its own
    /// font said, which stands so over a family a run's label names; nil where the look says no family.
    /// Design: docs/design/host/tree.md#a-fonts-family
    public func familyName(monospaced: String, system: String) -> String? {
        switch family?.design {
        case .named(let name): name
        case .monospaced: monospaced
        case .system: system
        case nil: nil
        }
    }

    /// The space between the letters as a share of a font `size` points tall - what a toolkit spacing letters in
    /// ems takes; nothing for a size that is none.
    public func letterSpacing(inEmsOf size: Double) -> Double {
        size > 0 && size.isFinite ? letterSpacing / size : 0
    }

    /// Takes `other`'s font, its scaling and its color - what `TextMembers.look` reads - keeping this look's own
    /// spacing, lines and decorations.
    public mutating func adopt(fontAndColorOf other: TextLook) {
        (role, size, weight, attributes, attributesGiven, family, color, scales) = (
            other.role, other.size, other.weight, other.attributes, other.attributesGiven, other.family, other.color,
            other.scales
        )
    }

    /// This look where it says something, `other` where it says nothing: a run of words over its label's look.
    public func over(_ other: TextLook) -> TextLook {
        var look = self
        look.role = role ?? other.role
        look.size = size ?? other.size
        look.weight = weight ?? other.weight
        look.attributes = attributes.isEmpty && !attributesGiven ? other.attributes : attributes
        look.attributesGiven = attributesGiven || other.attributesGiven
        look.family = family ?? other.family
        look.color = color ?? other.color
        look.background = background ?? other.background
        look.letterSpacing = letterSpacingGiven || letterSpacing != 0 ? letterSpacing : other.letterSpacing
        look.letterSpacingGiven = letterSpacingGiven || other.letterSpacingGiven
        look.lineHeight = lineHeight ?? other.lineHeight
        look.decorations = decorationsGiven || !decorations.isEmpty ? decorations : other.decorations
        look.decorationsGiven = decorationsGiven || other.decorationsGiven
        look.scales = scales && other.scales
        return look
    }
}

/// One run of a text's words: the words in their case, and their own look.
@_spi(Host) public struct TextRun: Equatable, Sendable {
    /// The words.
    public let text: String

    /// Their look, which the label's look stands behind.
    public let look: TextLook

    /// `text` looking as `look` says.
    public init(text: String, look: TextLook) {
        self.text = text
        self.look = look
    }
}

extension MountedElement {
    /// The look this element's own values give its words: its font, its color, the space between its letters, its
    /// lines' height and its decorations - each nil or empty where it says nothing.
    public var textLook: TextLook {
        var look = TextLook()
        look.role = value(.textRole)?.enumeration.flatMap(TextRole.init(rawValue:))
        look.size = number(.fontSize)
        look.weight = value(.fontWeight)?.enumeration.flatMap(FontWeight.init(rawValue:))
        look.attributes = value(.fontAttributes)?.enumeration.map { FontAttributes(rawValue: $0) } ?? []
        look.attributesGiven = value(.fontAttributes) != nil
        look.family = value(.fontFamily).flatMap(FontFamily.init(memberValue:))
        look.color = value(.textColor)
        look.letterSpacing = number(.letterSpacing) ?? 0
        look.letterSpacingGiven = value(.letterSpacing) != nil
        look.lineHeight = number(.lineHeight)
        look.decorations = value(.textDecorations)?.enumeration.map { TextDecorations(rawValue: $0) } ?? []
        look.decorationsGiven = value(.textDecorations) != nil
        look.scales = value(.isFontAutoScalingEnabled)?.bool != false
        return look
    }

    /// A text's spans as runs of its words, each in its case - its own, else the label's - and its look; nil
    /// where the label holds no spans.
    public var textRuns: [TextRun]? {
        guard let spans = children.first(where: { $0.type == .textSpans }) else { return nil }
        let labelCase = value(.textCase)
        return spans.children.filter { $0.type == .textSpan }.map { span in
            var look = span.textLook
            look.background = HostMaterial(span.value(.background)).painted
            let textCase = (span.value(.textCase) ?? labelCase)?.enumeration.flatMap(TextCase.init(rawValue:))
            return TextRun(text: (textCase ?? .none).applied(to: span.string(.text) ?? ""), look: look)
        }
    }
}
