// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// What the Android driver reads of a control's own - a text view's lines, gravity, spacing and hint, a field's
/// selection and kind of input, a view's padding and clipping, a scroller's bars, a picture's scale, a tint - by
/// `TestRead`, in the units Android keeps and back in StateUI's.
/// Design: docs/design/platforms/android/conformance.md#what-the-driver-reads
extension AndroidDriver {
    static func controlHolds(_ property: PropertyKey, _ view: AndroidView) -> MemberValue? {
        // A field's outline as the box it draws in place of the theme's underline holds it: none while it draws none.
        if let field = view as? AndroidTextInputView, [BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape].contains(property) {
            let drawn = field.drawnOutline
            switch property {
            case BorderElementContract.stroke.token: return drawn?.stroke.flatMap { HostBrush($0).firstColor }.flatMap(Color.init(memberValue:))
                .map { Brush.solidColor($0).memberValue }
            case BorderElementContract.lineWidth.token: return (drawn?.width ?? 0).memberValue
            default:
                switch drawn?.shape {
                case .rounded(let radii)?: return BoxShape.roundedRectangle(radii.first ?? 0).memberValue
                case .capsule?: return BoxShape.capsule.memberValue
                case .ellipse?: return BoxShape.ellipse.memberValue
                default: return BoxShape.rectangle.memberValue
                }
            }
        }
        let reference = view.reference
        let read = { (what: String) in Self.read(reference, what) }
        let number = { (what: String) in read(what).flatMap(Double.init) }
        switch property {
        case .maximumLines: return number("maxLines").map { Int($0).memberValue }
        case .lineBreak:
            switch read("ellipsize") {
            case "START": return LineBreak.headTruncation.memberValue
            case "MIDDLE": return LineBreak.middleTruncation.memberValue
            case "END": return LineBreak.tailTruncation.memberValue
            case nil: return nil
            default: return (read("scrollsAcross") == "1" ? LineBreak.noWrap : .wordWrap).memberValue
            }
        case .horizontalTextAlignment:
            // Gravity's horizontal bits: center 1, start or left 3, end or right 5.
            guard let gravity = number("gravity").map(Int.init) else { return nil }
            return (gravity & 7 == 1 ? TextAlignment.center : gravity & 7 == 5 ? .end : .start).memberValue
        case .verticalTextAlignment:
            // Gravity's vertical bits: center 0x10, top 0x30, bottom 0x50.
            guard let gravity = number("gravity").map(Int.init) else { return nil }
            return (gravity & 0x70 == 0x10 ? TextAlignment.center : gravity & 0x70 == 0x50 ? .end : .start).memberValue
        case .letterSpacing:
            // Pixels, from ems of the size: back in points, to the tenth.
            return number("letterSpacing").map { ($0 / view.density * 10).rounded() / 10 }?.memberValue
        case .lineHeight: return number("lineHeight")?.memberValue
        case .textDecorations:
            guard let flags = number("paintFlags").map(Int.init) else { return nil }
            var decorations: TextDecorations = []
            if flags & 8 != 0 { decorations.insert(.underline) }
            if flags & 16 != 0 { decorations.insert(.strikethrough) }
            return decorations.memberValue
        case .placeholder where view is AndroidTextInputView: return read("hint")?.memberValue
        case .placeholderColor where view is AndroidTextInputView:
            return number("hintColor").map { color(UInt32(bitPattern: Int32(truncatingIfNeeded: Int($0)))).memberValue }
        // Android counts in UTF-16 units; the characters they cover are read back
        // (`InputWordsArithmetic.characterSelection`).
        case .cursorPosition where view is AndroidTextInputView, .selectionLength where view is AndroidTextInputView,
             .selection where view is AndroidTextInputView:
            guard let start = number("selectionStart"), let end = number("selectionEnd"), let words = read("words")
            else { return nil }
            let selection = InputWordsArithmetic.characterSelection(utf16Start: Int(start), length: Int(end - start),
                in: words)
            if property == .selection {
                return TextSelection(start: selection.start, count: selection.length).memberValue
            }
            return (property == .cursorPosition ? selection.start : selection.length).memberValue
        case .isPassword where view is AndroidTextInputView:
            return number("inputType").map { (Int($0) & 0x80 != 0).memberValue }
        case .inputPurpose where view is AndroidTextInputView:
            let filled: [String: InputPurpose] = [
                "username": .username, "newPassword": .newPassword, "smsOTPCode": .oneTimeCode,
            ]
            if let hint = read("autofillHints")?.split(separator: ",").lazy.compactMap({ filled[String($0)] }).first {
                return hint.memberValue
            }
            return number("inputType").map { purpose(of: Int($0)).memberValue }
        case .isTextPredictionEnabled where view is AndroidTextInputView:
            return number("inputType").map { (Int($0) & 0x80000 == 0).memberValue }
        case .padding where !(view is AndroidLayoutView):
            // Whole pixels on Android: a fraction of a point off, back to the whole points the tree gives.
            let sides = read("padding")?.split(separator: ",").compactMap { Double($0) } ?? []
            guard sides.count == 4 else { return nil }
            let points = sides.map { ($0 / view.density).rounded() }
            let rightToLeft = (view as? AndroidTextualView)?.direction == .rightToLeft
            return Insets(
                start: points[rightToLeft ? 2 : 0], top: points[1], end: points[rightToLeft ? 0 : 2], bottom: points[3]
            ).memberValue
        case .clipsContent where view is AndroidLayoutView: return (read("clipToOutline") == "1").memberValue
        case .letsInputThrough where view is AndroidLayoutView:
            // Whether a press in the middle of the layout, where it holds nothing, goes through it.
            let (width, height) = (Java.callInt(view.reference, JavaAPI.getWidth), Java.callInt(view.reference, JavaAPI.getHeight))
            return (!Java.callBool(view.reference, Self.landsAt, .float(Float(width) / 2), .float(Float(height) / 2)))
                .memberValue
        case .verticalScrollIndicator, .horizontalScrollIndicator:
            guard let scroller = (view as? AndroidScrollView)?.scrollers.first else { return nil }
            let bar = Self.read(scroller.reference, property == .verticalScrollIndicator ? "verticalBar" : "horizontalBar")
            let bars: [String: ScrollIndicatorVisibility] = ["never": .never, "always": .visible, "default": .automatic]
            return bar.flatMap { bars[$0] }?.memberValue
        case .contentMode where view is AndroidImageView:
            let aspects: [String: ContentMode] = ["FIT_CENTER": .fit, "CENTER_CROP": .fill, "FIT_XY": .stretch, "CENTER": .center]
            return read("scaleType").flatMap { aspects[$0] }?.memberValue
        case .tint:
            return number("tint").map { color(UInt32(bitPattern: Int32(truncatingIfNeeded: Int($0)))).memberValue }
        default: return nil
        }
    }

    /// The purpose an input type was made for: its class, then its variation, then its capitals and suggestions.
    private static func purpose(of type: Int) -> InputPurpose {
        switch (type & 0xF, type & 0xFF0) {
        case (2, _): return .numeric
        case (3, _): return .telephone
        case (_, 0x20): return .email
        case (_, 0x10): return .url
        default:
            if type & 0x4000 != 0 { return .text }
            return type & 0x80000 != 0 ? .plain : .automatic
        }
    }

    /// What `view` holds of `what`, as `TestRead` writes it; nil where it holds nothing of it.
    static func read(_ view: jobject, _ what: String) -> String? {
        Java.frame {
            Java.callStaticObject(testRead, reading, .object(view), .object(Java.string(what))).map { Java.text($0) }
        }
    }

    static let testRead = Java.findClass("stateui/android/test/TestRead")

    /// Whether a touch at a point of a layout lands on it - the layout's own hit test.
    static let landsAt = Java.method(JavaAPI.viewGroupHost, "landsAt", "(FF)Z")
    static let reading = Java.staticMethod(
        testRead, "read", "(Landroid/view/View;Ljava/lang/String;)Ljava/lang/String;")
}
