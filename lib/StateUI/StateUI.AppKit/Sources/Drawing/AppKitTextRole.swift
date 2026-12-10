// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The native font words are drawn in, as they look (`TextLook`): their style's font from AppKit's type ramp, else
/// `fallback`; the size and weight the tree gives over the style's; the family where one is named, italic where the
/// slant says so, and digits of one width where the attributes say so. The host composes it from an element's values and a registration from the members it reads -
/// one composition, either way.
/// Design: docs/design/platforms/appkit/views.md#a-text-role
@MainActor
func appKitFont(_ look: TextLook, fallback: NSFont) -> NSFont {
    let styled = look.role.map { NSFont.preferredFont(forTextStyle: $0.appKit) }
    let (size, weight) = look.standing(
        roleSize: styled.map { Double($0.pointSize) }, roleWeight: styled.map { FontWeight(appKit: $0.weight) })
    let points = size.map { CGFloat($0) } ?? fallback.pointSize
    let thickness = weight?.appKit ?? fallback.weight
    var font: NSFont = switch look.family?.design {
    case .named(let family):
        NSFont(descriptor: NSFontDescriptor(fontAttributes: [
            .family: family, .traits: [NSFontDescriptor.TraitKey.weight: thickness],
        ]), size: points) ?? NSFont.systemFont(ofSize: points, weight: thickness)
    case .monospaced: NSFont.monospacedSystemFont(ofSize: points, weight: thickness)
    case .system, nil: NSFont.systemFont(ofSize: points, weight: thickness)
    }
    if look.attributes.contains(.italic) { font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) }
    if look.attributes.contains(.monospacedDigits) { font = font.withMonospacedDigits }
    return font
}

extension NSFont {
    /// This font with every digit as wide as the others.
    var withMonospacedDigits: NSFont {
        NSFont(descriptor: fontDescriptor.addingAttributes([.featureSettings: [[
            NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
            .selectorIdentifier: kMonospacedNumbersSelector,
        ]]]), size: pointSize) ?? self
    }
}

extension TextRole {
    /// AppKit's step of its type ramp for the style.
    var appKit: NSFont.TextStyle {
        switch self {
        case .display: .largeTitle
        case .title: .title1
        case .subtitle: .title2
        case .headline: .headline
        case .body: .body
        case .caption: .caption1
        }
    }
}

extension FontWeight {
    /// AppKit's weight for it.
    var appKit: NSFont.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
    }

    /// The weight nearest AppKit's `weight`.
    init(appKit weight: NSFont.Weight) {
        let steps = FontWeight.allCases.map { abs($0.appKit.rawValue - weight.rawValue) }
        self = FontWeight.allCases[steps.firstIndex(of: steps.min() ?? 0) ?? 0]
    }
}

extension NSFont {
    /// How heavy the font's strokes are, as its descriptor says; regular where it says nothing.
    var weight: NSFont.Weight {
        let traits = fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any]
        return NSFont.Weight((traits?[.weight] as? CGFloat) ?? 0)
    }
}

/// Words' attributes from how the host layer says they look (`TextLook`), drawn in `font`: their color, else
/// `fallbackColor`, what stands behind them, the space between the letters, the lines' height and decorations.
/// Design: docs/design/host/tree.md#runs-of-words
@MainActor
func appKitAttributes(_ look: TextLook, font: NSFont, fallbackColor: NSColor) -> [NSAttributedString.Key: Any] {
    var attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: look.color.flatMap(nsColor) ?? fallbackColor,
        .kern: look.letterSpacing,
    ]
    if let background = look.background.flatMap(nsColor) { attributes[.backgroundColor] = background }
    if look.decorations.contains(.underline) { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
    if look.decorations.contains(.strikethrough) {
        attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
    }
    if let lineHeight = look.lineHeight, lineHeight.isFinite, lineHeight > 0 {
        let paragraph = NSMutableParagraphStyle()
        let height = font.boundingRectForFont.height * lineHeight
        paragraph.minimumLineHeight = height
        paragraph.maximumLineHeight = height
        attributes[.paragraphStyle] = paragraph
    }
    return attributes
}

extension NSTextAlignment {
    /// Where text sits across its element, as AppKit draws it: a line's start and end as `direction` reads them
    /// (`TextAlignment.side(in:)`).
    init(_ alignment: TextAlignment?, in direction: NSUserInterfaceLayoutDirection) {
        self.init((alignment ?? .start).side(in: direction == .rightToLeft ? .rightToLeft : .leftToRight))
    }

    /// Text standing at `edge` of its room.
    init(_ side: TextSide) {
        self = switch side {
        case .left: .left
        case .center: .center
        case .right: .right
        }
    }
}

#endif
