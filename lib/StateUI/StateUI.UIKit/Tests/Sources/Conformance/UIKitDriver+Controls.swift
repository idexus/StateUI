// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// What the UIKit driver reads of a control's own: a text's lines, a field's and an editor's, a button's
/// configuration, a layout's box and a shape's paint on their layers, a picture's mode - each from UIKit itself.
/// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-reads
extension UIKitDriver {
    static func controlHolds(_ property: PropertyKey, _ view: UIView) throws -> MemberValue? {
        view.layoutIfNeeded()
        if let shape = view as? UIKitShapeView { return try shapeHolds(property, shape) }
        if let layout = view as? UIKitLayoutView, let held = boxHolds(property, layout) { return held }
        if let button = view as? UIKitButtonView { return buttonHolds(property, button) }
        if let button = view as? UIKitToggleButtonView, let configuration = button.configuration {
            return faceHolds(property, configuration)
        }
        switch (property, view) {
        case (.maximumLines, let label as UILabel): return label.numberOfLines.memberValue
        case (.lineBreak, let label as UILabel):
            return lineBreak(label.lineBreakMode).memberValue
        case (.horizontalTextAlignment, let label as UILabel): return alignment(label.textAlignment, in: label).memberValue
        case (.horizontalTextAlignment, let field as UITextField):
            return alignment(field.textAlignment, in: field).memberValue
        case (.horizontalTextAlignment, let editor as UITextView):
            return alignment(editor.textAlignment, in: editor).memberValue
        case (.placeholderColor, let field as UITextField):
            guard let placeholder = field.attributedPlaceholder, placeholder.length > 0 else { return nil }
            return (placeholder.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor)
                .map { color($0).memberValue }
        case (.placeholderColor, let editor as UIKitTextEditorView):
            return editor.subviews.lazy.compactMap { $0 as? UILabel }.first?.textColor.map { color($0).memberValue }
        case (.inputPurpose, let field as UITextField):
            return purpose(field.keyboardType, spelling: field.spellCheckingType, content: field.textContentType)
                .memberValue
        case (.inputPurpose, let editor as UITextView):
            return purpose(editor.keyboardType, spelling: editor.spellCheckingType, content: editor.textContentType)
                .memberValue
        case (.contentMode, let image as UIImageView):
            let aspects: [UIView.ContentMode: StateUI.ContentMode] = [
                .scaleAspectFit: .fit, .scaleAspectFill: .fill, .scaleToFill: .stretch, .center: .center,
            ]
            return aspects[image.contentMode]?.memberValue
        default: return nil
        }
    }

    /// A layout's box: what clips it, the color its fill layer paints and the outline its stroke layer draws.
    private static func boxHolds(_ property: PropertyKey, _ layout: UIKitLayoutView) -> MemberValue? {
        let layers = layout.layer.sublayers ?? []
        let outline = layers.first { $0.zPosition == -1 } as? CAShapeLayer
        switch property {
        case .clipsContent: return (layout.clipsToBounds || layout.layer.mask != nil).memberValue
        case .background:
            if let shown = layout.box.backdropView?.shown { return material(shown).memberValue }
            let fill = layers.first { $0.zPosition == -2 && !($0 is CAGradientLayer) }
            return fill?.backgroundColor.map { Material.color(color(UIColor(cgColor: $0))).memberValue }
        case BorderElementContract.stroke.token: return outline?.strokeColor.map { Brush.solidColor(color(UIColor(cgColor: $0))).memberValue }
        case BorderElementContract.lineWidth.token: return Double(outline?.lineWidth ?? 0).memberValue
        default: return nil
        }
    }

    /// The material a layout's effect view was given: UIKit reads no blur's style back.
    private static func material(_ shown: HostMaterial) -> Material {
        let tint = shown.paint.flatMap(Color.init(memberValue:))
        guard let glass = shown.glass else {
            let blur = Blur(shown.blur ?? .regular)
            return .blur(tint.map(blur.tint) ?? blur)
        }
        var given: Glass = glass.isClear ? .clear : .regular
        if let tint { given = given.tint(tint) }
        return .glass(given.isInteractive(glass.isInteractive))
    }

    /// A shape's paint: the color over its fill and its outline, and how its outline's mask draws the line.
    private static func shapeHolds(_ property: PropertyKey, _ shape: UIKitShapeView) throws -> MemberValue? {
        let painted = shape.layer.sublayers ?? []
        let fill = painted.first { ($0.mask as? CAShapeLayer)?.fillColor != nil }
        let stroke = painted.first { ($0.mask as? CAShapeLayer)?.strokeColor != nil }
        let line = stroke?.mask as? CAShapeLayer
        let outlines: Set<PropertyKey> = [
            ShapeContract.lineWidth.token, .dash, .dashPhase, .lineCap, .lineJoin, .miterLimit,
        ]
        if line == nil, outlines.contains(property) { throw DriverCannot("read the line of a shape drawing no outline") }
        let width = Double(line?.lineWidth ?? 0)
        switch property {
        case .fill:
            if let shown = shape.backdropForTesting?.shown { return material(shown).memberValue }
            return fill?.backgroundColor.map { Material.color(color(UIColor(cgColor: $0))).memberValue }
        case ShapeContract.stroke.token: return stroke?.backgroundColor.map { Brush.solidColor(color(UIColor(cgColor: $0))).memberValue }
        case ShapeContract.lineWidth.token: return width.memberValue
        case .dash:
            // Lengths in points on UIKit: back in the outline's widths.
            let lengths = line?.lineDashPattern?.map(\.doubleValue) ?? []
            return lengths.map { width > 0 ? $0 / width : 0 }.memberValue
        case .dashPhase: return (width > 0 ? Double(line?.lineDashPhase ?? 0) / width : 0).memberValue
        case .lineCap:
            let caps: [CAShapeLayerLineCap: LineCap] = [.butt: .flat, .round: .round, .square: .square]
            return line.flatMap { caps[$0.lineCap] }?.memberValue
        case .lineJoin:
            let joins: [CAShapeLayerLineJoin: LineJoin] = [.miter: .miter, .round: .round, .bevel: .bevel]
            return line.flatMap { joins[$0.lineJoin] }?.memberValue
        case .miterLimit: return line.map { Double($0.miterLimit).memberValue }
        default: return nil
        }
    }

    /// A button's box, its icon's place and room, and how its caption breaks, as its configuration holds them.
    private static func buttonHolds(_ property: PropertyKey, _ button: UIKitButtonView) -> MemberValue? {
        guard let configuration = button.configuration else { return nil }
        if let held = faceHolds(property, configuration) { return held }
        switch property {
        case .icon:
            // No picture shown is a reading too: a button holding content, or one given none, shows nothing.
            guard let image = configuration.image else { return MemberValue.nothing }
            return image.accessibilityIdentifier.map { .string($0) }
        case .lineBreak: return lineBreak(configuration.titleLineBreakMode).memberValue
        case .showsMenuArrow: return button.showsMenuMark.memberValue
        case .shows: return TextAndIconReading.said(text: button.showsWordsForTesting, icon: configuration.image != nil)
        case ButtonContract.role.token:
            let roles: [UIButton.Role: ButtonRole] = [.primary: .primary, .cancel: .cancel, .destructive: .destructive]
            return roles[button.role].map(\.memberValue) ?? MemberValue.nothing
        default: return nil
        }
    }

    /// A button's box and its picture's place, room and size, as its configuration holds them - a `Button`'s and a
    /// toggle's button alike.
    private static func faceHolds(_ property: PropertyKey, _ configuration: UIButton.Configuration) -> MemberValue? {
        let box = configuration.background
        switch property {
        case .background: return box.backgroundColor.map { Material.color(color($0)).memberValue }
        case BorderElementContract.stroke.token: return box.strokeColor.map { Brush.solidColor(color($0)).memberValue }
        case BorderElementContract.lineWidth.token: return Double(box.strokeWidth).memberValue
        case .shape:
            if box.customView is UIKitOvalFace { return BoxShape.ellipse.memberValue }
            if configuration.cornerStyle == .capsule { return BoxShape.capsule.memberValue }
            let radius = Double(box.cornerRadius)
            return (radius > 0 ? BoxShape.roundedRectangle(radius) : .rectangle).memberValue
        case .iconSide:
            let positions: [(NSDirectionalRectEdge, IconSide)] = [
                (.leading, .start), (.top, .top), (.trailing, .end), (.bottom, .bottom),
            ]
            return positions.first { $0.0 == configuration.imagePlacement }?.1.memberValue
        case .iconSpacing: return Double(configuration.imagePadding).memberValue
        case .iconSize: return configuration.image.map { Double(max($0.size.width, $0.size.height)).memberValue }
        default: return nil
        }
    }

    /// StateUI's break for UIKit's.
    private static func lineBreak(_ mode: NSLineBreakMode) -> LineBreak {
        switch mode {
        case .byClipping: .noWrap
        case .byCharWrapping: .characterWrap
        case .byTruncatingHead: .headTruncation
        case .byTruncatingTail: .tailTruncation
        case .byTruncatingMiddle: .middleTruncation
        default: .wordWrap
        }
    }

    /// Where the words stand across the view, as UIKit aligns them, read in the view's own direction.
    private static func alignment(_ native: NSTextAlignment, in view: UIView) -> TextAlignment {
        let leftToRight = view.effectiveUserInterfaceLayoutDirection == .leftToRight
        return switch native {
        case .center: .center
        case .right: leftToRight ? .end : .start
        case .left: leftToRight ? .start : .end
        default: .start
        }
    }

    /// What a field's words are for, as iOS was told: what it fills them in from where it fills them in, else what
    /// the keyboard the field raises says.
    private static func purpose(
        _ keyboard: UIKeyboardType, spelling: UITextSpellCheckingType, content: UITextContentType?
    ) -> InputPurpose {
        let filled: [UITextContentType: InputPurpose] = [
            .username: .username, .newPassword: .newPassword, .oneTimeCode: .oneTimeCode,
        ]
        if let content, let purpose = filled[content] { return purpose }
        return switch keyboard {
        case .emailAddress: .email
        case .URL: .url
        case .phonePad: .telephone
        case .decimalPad: .numeric
        default: spelling == .no ? .plain : .automatic
        }
    }
}
