// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// What the UIKit driver reads of every view: its transform as its layer holds it, what VoiceOver meets, a control's
/// font and words' color, and the color behind it - each from UIKit itself.
/// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-reads
extension UIKitDriver {
    /// The view VoiceOver meets for `view`: the control a wrapping view presents - a switch beside its words - else
    /// the view itself.
    static func met(_ view: UIView) -> UIView {
        (view as? UIKitAccessibilityPresenting)?.presentedControl ?? view
    }

    /// Whether VoiceOver meets something inside `view`: an element it offers, or a view shown in it that is one or
    /// holds one.
    static func meetsInside(_ view: UIView) -> Bool {
        if view.accessibilityElementCount() > 0, view.accessibilityElementCount() != NSNotFound { return true }
        return view.subviews.contains { sub in
            !sub.isHidden && !sub.accessibilityElementsHidden && (sub.isAccessibilityElement || meetsInside(sub))
        }
    }

    static func viewHolds(_ property: PropertyKey, _ view: UIView, _ native: UIKitElement?) throws -> MemberValue? {
        switch property {
        case .translationX, .translationY, .rotation, .rotationX, .rotationY, .scale, .scaleX, .scaleY, .pivotX,
             .pivotY:
            guard let drawn = native?.drawing?.heldTransformForTesting else {
                throw DriverCannot("read a transform: the view's layer holds another")
            }
            return transform(property, drawn)
        case .accessibilityLabel: return met(view).accessibilityLabel.memberValue
        case .accessibilityHint: return met(view).accessibilityHint.memberValue
        case .accessibilityRole:
            let traits = met(view).accessibilityTraits
            // A kind said stands alone among the traits saying a kind.
            let kinds = AccessibilityRole.allCases.filter { traits.contains(UIKitElement.accessibilityTrait($0)) }
            return kinds.count == 1 ? kinds[0].memberValue : nil
        case .accessibilityValue: return met(view).accessibilityValue.memberValue
        case .accessibilityIdentifier: return met(view).accessibilityIdentifier.memberValue
        case .accessibilityPresence:
            let alike = !(native?.element.holdsShownElements ?? false)
            // A control met by its parts - a date's picker, a stepper, a row of choices - is met through them. A button met
            // through its words alone is not.
            let metInside = alike && met(view).isMetByItsParts && !met(view).accessibilityElementsHidden
                && Self.meetsInside(met(view))
            guard !met(view).isAccessibilityElement, !metInside else { return AccessibilityPresence.element.memberValue }
            guard met(view).accessibilityElementsHidden else { return AccessibilityPresence.hidden.memberValue }
            // Holding nothing of the tree's, a view hidden alone hides its own parts too: the two read alike, as said.
            let alone = alike && native?.element.accessibilityDescription.presence == .hidden
            return (alone ? AccessibilityPresence.hidden : .hiddenWithContents).memberValue
        case .accessibilityHeading:
            throw DriverCannot("read a heading's level", because: "UIKit marks a heading, not its level")
        case .keyboardShortcut:
            // The key command the window offers that reaches this element.
            guard let native, let root = UIKitDriver.windowRoot(of: native.element) else { return nil }
            let window = native.element.enclosing(type: .window) ?? native.element
            return root.keyCommands?.compactMap { UIKitShortcuts.shortcut(of: $0) }
                .first { KeyboardShortcuts.target(of: $0, under: window) === native.element }?.memberValue
        case .fontSize, .fontWeight, .fontAttributes, .fontFamily, .textColor, .letterSpacing, .lineHeight,
             .textDecorations:
            return try words(property, view)
        case .isFontAutoScalingEnabled:
            return try scales(view) { try words(.fontSize, view)?.number ?? 0 }.memberValue
        case .background:
            if let held = try controlHolds(property, view) { return held }
            return view.backgroundColor.map { StandIns.material(painted: color($0)).memberValue }
        default:
            return try controlHolds(property, view)
        }
    }

    private static func transform(_ property: PropertyKey, _ drawn: HostDrawingTransform) -> MemberValue? {
        switch property {
        case .translationX: drawn.translationX.memberValue
        case .translationY: drawn.translationY.memberValue
        case .rotation: drawn.rotation.memberValue
        case .rotationX: drawn.rotationX.memberValue
        case .rotationY: drawn.rotationY.memberValue
        case .scale: (drawn.scaleX == drawn.scaleY ? drawn.scaleX : 1).memberValue
        case .scaleX: drawn.scaleX.memberValue
        case .scaleY: drawn.scaleY.memberValue
        case .pivotX: drawn.pivotX.memberValue
        case .pivotY: drawn.pivotY.memberValue
        default: nil
        }
    }

    /// What `font` draws beyond its size, weight and family: its slant, and its digits of one width.
    static func attributes(of font: UIFont) -> FontAttributes {
        var attributes: FontAttributes = []
        if font.fontDescriptor.symbolicTraits.contains(.traitItalic) { attributes.insert(.italic) }
        let features = font.fontDescriptor.object(forKey: .featureSettings) as? [[UIFontDescriptor.FeatureKey: Int]]
        if features?.contains(where: { $0[.type] == kNumberSpacingType && $0[.selector] == kMonospacedNumbersSelector })
            == true { attributes.insert(.monospacedDigits) }
        return attributes
    }

    /// A control's words as UIKit draws them: their font's size, bold and italic, family, and their color.
    private static func words(_ property: PropertyKey, _ shown: UIView) throws -> MemberValue? {
        // A switch's words are its label's.
        let view = (shown as? UIKitSwitchView)?.caption ?? shown
        view.layoutIfNeeded()
        let written = (view as? UILabel)?.attributedText ?? (view as? UIButton)?.titleLabel?.attributedText
            ?? (view as? UITextView)?.attributedText
        let first = written.flatMap { $0.length > 0 ? $0.attributes(at: 0, effectiveRange: nil) : nil }
        let drawn: (font: UIFont?, color: UIColor?) = switch view {
        case let label as UILabel:
            (first?[.font] as? UIFont ?? label.font, first?[.foregroundColor] as? UIColor ?? label.textColor)
        case let field as UITextField: (field.font, field.textColor)
        case let editor as UITextView: (editor.font, editor.textColor)
        case let button as UIButton: (button.titleLabel?.font, button.titleLabel?.textColor)
        default: (nil, nil)
        }
        guard let font = drawn.font else { throw DriverCannot("read the words of a \(type(of: view))") }
        switch property {
        case .fontSize: return Double(font.pointSize).memberValue
        case .fontFamily: return Name(font.familyName).memberValue
        case .fontWeight: return FontWeight(uiKit: font.weight).memberValue
        case .fontAttributes: return attributes(of: font).memberValue
        case .textColor: return drawn.color.map { color($0).memberValue }
        case .letterSpacing:
            guard written != nil else { throw DriverCannot("read the spacing of a \(type(of: view))") }
            return ((first?[.kern] as? Double) ?? 0).memberValue
        case .lineHeight:
            guard written != nil else { throw DriverCannot("read the lines of a \(type(of: view))") }
            let multiple = (first?[.paragraphStyle] as? NSParagraphStyle)?.lineHeightMultiple ?? 0
            return multiple > 0 ? Double(multiple).memberValue : nil
        case .textDecorations:
            guard written != nil else { throw DriverCannot("read the lines of a \(type(of: view))") }
            var decorations: TextDecorations = []
            if first?[.underlineStyle] != nil { decorations.insert(.underline) }
            if first?[.strikethroughStyle] != nil { decorations.insert(.strikethrough) }
            return decorations.memberValue
        default: return nil
        }
    }

    /// Whether words grow with the user's text size: the `size` they stand at under the largest the user can choose,
    /// beside the one they stand at now - the view's own text size given back after.
    static func scales(_ view: UIView, size: () throws -> Double) throws -> Bool {
        let standing = try size()
        view.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        defer {
            view.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
            view.updateTraitsIfNeeded()
            view.layoutIfNeeded()
        }
        view.updateTraitsIfNeeded()
        view.layoutIfNeeded()
        return try size() > standing
    }

    /// A color UIKit holds, in sRGB, as StateUI's.
    static func color(_ native: UIColor) -> Color {
        var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        native.resolvedColor(with: UITraitCollection.current).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func channel(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return Color(red: channel(red), green: channel(green), blue: channel(blue), opacity: Double(channel(alpha)) / 255)
    }
}
