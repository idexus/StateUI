// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance

/// What the AppKit driver reads of a control's own: a text's words as its text field lays them out, a field's and
/// an editor's, a box's outline on its layer, a scroller's and a picture's - each from the view AppKit holds.
/// Design: docs/design/platforms/appkit/conformance.md#what-the-driver-reads
extension AppKitDriver {
    static func controlHolds(_ property: PropertyKey, _ view: NSView) throws -> MemberValue? {
        if let label = view as? AppKitTextView, let held = labelHolds(property, label) { return held }
        if let held = fieldHolds(property, view) { return held }
        if let held = try boxHolds(property, view) { return held }
        if let button = view as? AppKitButtonView, let held = buttonHolds(property, button) { return held }
        if let toggle = view as? AppKitToggleButtonView, let held = pictureHolds(property, toggle) { return held }
        switch (property, view) {
        case (.clipsContent, _) where !(view is NSControl): return view.clipsToBounds.memberValue
        case (.scrollEdge, _):
            let bar = sequence(first: view, next: \.superview).lazy.compactMap { $0 as? AppKitBottomView }.first
            return bar?.edge.memberValue
        case (.scrollOffset, let scroll as AppKitScrollView):
            return Point(scroll.offset).memberValue
        case (.scrollOffset, let scroll as NSScrollView):
            let origin = scroll.contentView.bounds.origin
            return Point(x: Double(origin.x), y: Double(origin.y)).memberValue
        case (.verticalScrollIndicator, let scroll as NSScrollView):
            return bar(shown: scroll.hasVerticalScroller, hides: scroll.autohidesScrollers).memberValue
        case (.horizontalScrollIndicator, let scroll as NSScrollView):
            return bar(shown: scroll.hasHorizontalScroller, hides: scroll.autohidesScrollers).memberValue
        case (ImageContract.isAnimating.token, let image as AppKitImageView): return image.animationPlaying.memberValue
        case (.contentMode, let image as AppKitImageView): return aspect(of: image).memberValue
        case (.horizontalTextAlignment, let picker as AppKitPickerView):
            return alignment(picker.presentedControl as? NSControl, in: picker).memberValue
        default: return nil
        }
    }

    /// A text's words as its text field holds and places them.
    private static func labelHolds(_ property: PropertyKey, _ label: AppKitTextView) -> MemberValue? {
        guard let field = label.subviews.lazy.compactMap({ $0 as? NSTextField }).first else { return nil }
        let words = field.attributedStringValue
        let attributes = words.length > 0 ? words.attributes(at: 0, effectiveRange: nil) : [:]
        switch property {
        case .maximumLines: return field.maximumNumberOfLines.memberValue
        case .lineBreak:
            let wraps = field.cell?.wraps ?? true
            let all: [LineBreak] = [.noWrap, .wordWrap, .characterWrap, .headTruncation, .tailTruncation, .middleTruncation]
            return all.first { NSLineBreakMode($0) == field.lineBreakMode && $0.wraps == wraps }?.memberValue
        case .horizontalTextAlignment: return alignment(field, in: label).memberValue
        case .letterSpacing: return Double((attributes[.kern] as? NSNumber)?.doubleValue ?? 0).memberValue
        case .lineHeight:
            guard let font = attributes[.font] as? NSFont,
                  let paragraph = attributes[.paragraphStyle] as? NSParagraphStyle, paragraph.minimumLineHeight > 0
            else { return 1.0.memberValue }
            return Double(paragraph.minimumLineHeight / font.boundingRectForFont.height).memberValue
        case .textDecorations:
            var decorations: TextDecorations = []
            if (attributes[.underlineStyle] as? Int ?? 0) != 0 { decorations.insert(.underline) }
            if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { decorations.insert(.strikethrough) }
            return decorations.memberValue
        case .padding:
            // The words stand their padding in from the label's edges; a label is as tall as its words.
            let frame = field.frame
            let bounds = label.bounds
            let (left, right) = (Double(frame.minX - bounds.minX), Double(bounds.maxX - frame.maxX))
            let rightToLeft = label.userInterfaceLayoutDirection == .rightToLeft
            return Insets(
                start: rightToLeft ? right : left, top: Double(frame.minY - bounds.minY),
                end: rightToLeft ? left : right, bottom: Double(bounds.maxY - frame.maxY)).memberValue
        default: return nil
        }
    }

    /// The purpose macOS fills a field in for, as its content type says; nil for one it fills nothing in for.
    private static func filled(_ content: NSTextContentType?) -> InputPurpose? {
        let filled: [NSTextContentType: InputPurpose] = [
            .username: .username, .newPassword: .newPassword, .oneTimeCode: .oneTimeCode,
        ]
        return content.flatMap { filled[$0] }
    }

    /// The purpose the host's traits were read from: the keys first, then what the traits leave of the words.
    private static func purpose(of traits: InputTraits) -> InputPurpose {
        switch traits.keys {
        case .email: return .email
        case .url: return .url
        case .number: return .numeric
        case .digits: return .oneTimeCode
        case .telephone: return .telephone
        case .words:
            if traits.offersEmoji { return .chat }
            switch traits.capitals {
            case .none: return .plain
            case .sentences: return .text
            case .platform: return .automatic
            }
        }
    }

    /// A field's and an editor's: its placeholder, whether it hides what is typed, how its words stand, and - on an
    /// editor, which keeps them itself - its spelling, its completion and its selection.
    private static func fieldHolds(_ property: PropertyKey, _ view: NSView) -> MemberValue? {
        // A field's outline as its layer draws it: its color, its width, and its corners - none for a rectangle.
        let outlined = (view as? AppKitTextEditorView)?.scrollView.layer ?? (view as? AppKitTextFieldView)?.layer
        if [BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape].contains(property),
           let layer = outlined {
            switch property {
            case BorderElementContract.stroke.token:
                guard layer.borderWidth > 0 else { return nil }
                return layer.borderColor.flatMap(NSColor.init(cgColor:)).map { Brush.solidColor(color($0)).memberValue }
            case BorderElementContract.lineWidth.token: return Double(layer.borderWidth).memberValue
            default:
                let radius = Double(layer.cornerRadius)
                return (radius == 0 ? BoxShape.rectangle : .roundedRectangle(radius)).memberValue
            }
        }
        if let editor = view as? AppKitTextEditorView {
            let text = editor.textView
            let placeholder = editor.subviews.lazy.compactMap { $0 as? NSTextField }.first
            switch property {
            case .placeholder: return placeholder?.stringValue.memberValue
            case .placeholderColor: return placeholder?.textColor.map { color($0).memberValue }
            case .horizontalTextAlignment: return alignment(text.alignment, in: editor.userInterfaceLayoutDirection).memberValue
            case .isSpellCheckEnabled: return text.isContinuousSpellCheckingEnabled.memberValue
            case .isTextPredictionEnabled: return text.isAutomaticTextCompletionEnabled.memberValue
            // AppKit counts in UTF-16 units; the characters they cover are read back.
            case .cursorPosition, .selectionLength, .selection:
                let range = text.selectedRange()
                let selection = InputWordsArithmetic.characterSelection(utf16Start: range.location,
                    length: range.length, in: text.string)
                if property == .selection {
                    return TextSelection(start: selection.start, count: selection.length).memberValue
                }
                return (property == .cursorPosition ? selection.start : selection.length).memberValue
            case .inputPurpose: return (filled(text.contentType) ?? purpose(of: editor.traits)).memberValue
            default: return nil
            }
        }
        if property == .inputPurpose {
            let field = (view as? AppKitTextFieldView)?.textField ?? view as? AppKitSearchFieldView
            if let filled = filled(field?.contentType) { return filled.memberValue }
            let traits = ((view as? AppKitTextFieldView)?.textField as? AppKitWordsField)?.traits
                ?? (view as? AppKitSearchFieldView)?.traits
            return traits.map { purpose(of: $0).memberValue }
        }
        let field: NSTextField? = (view as? AppKitTextFieldView)?.textField ?? view as? AppKitSearchFieldView
        guard let field else { return nil }
        switch property {
        case .placeholder:
            return (field.placeholderAttributedString?.string ?? field.placeholderString)?.memberValue
        case .placeholderColor:
            guard let placeholder = field.placeholderAttributedString, placeholder.length > 0 else { return nil }
            return (placeholder.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor).map { color($0).memberValue }
        case .isPassword: return (field is NSSecureTextField).memberValue
        case .isTextPredictionEnabled: return field.isAutomaticTextCompletionEnabled.memberValue
        case .horizontalTextAlignment: return alignment(field, in: view).memberValue
        default: return nil
        }
    }

    /// A button's icon, how its caption breaks and the room between its letters, as the button holds them.
    private static func buttonHolds(_ property: PropertyKey, _ button: AppKitButtonView) -> MemberValue? {
        switch property {
        case .lineBreak:
            let all: [LineBreak] = [.noWrap, .wordWrap, .characterWrap, .headTruncation, .tailTruncation, .middleTruncation]
            return all.first { NSLineBreakMode($0) == button.cell?.lineBreakMode }?.memberValue
        case .letterSpacing:
            let title = button.attributedTitle
            let kern = title.length > 0 ? title.attribute(.kern, at: 0, effectiveRange: nil) as? NSNumber : nil
            return (kern?.doubleValue ?? 0).memberValue
        default: return pictureHolds(property, button)
        }
    }

    /// Where a button's picture stands - a button's, a toggle's button's - and how large, as the button draws it.
    private static func pictureHolds(_ property: PropertyKey, _ button: NSButton) -> MemberValue? {
        switch property {
        case .iconSide:
            let sides: [NSControl.ImagePosition: IconSide] = [
                .imageAbove: .top, .imageTrailing: .end, .imageBelow: .bottom, .imageLeading: .start,
            ]
            return sides[button.imagePosition]?.memberValue
        case IconPlacementElementContract.iconSize.token:
            // The picture the button draws, as it stands: its side, the larger.
            return button.image.map { Double(max($0.size.width, $0.size.height)).memberValue }
        default: return nil
        }
    }

    /// A button's and a scroller's outline, as its layer draws it.
    private static func boxHolds(_ property: PropertyKey, _ view: NSView) throws -> MemberValue? {
        guard view is AppKitButtonView || view is AppKitToggleButtonView || view is NSScrollView else { return nil }
        let layer = view.layer
        switch property {
        case BorderElementContract.stroke.token:
            guard let outline = layer?.borderColor, (layer?.borderWidth ?? 0) > 0, let color = NSColor(cgColor: outline)
            else { return nil }
            return Brush.solidColor(Self.color(color)).memberValue
        case BorderElementContract.lineWidth.token: return Double(layer?.borderWidth ?? 0).memberValue
        case .shape:
            if layer?.mask != nil { return BoxShape.ellipse.memberValue }
            let radius = Double(layer?.cornerRadius ?? 0)
            if radius == Double(min(view.bounds.width, view.bounds.height)) / 2 {
                throw DriverCannot("read shape of a box shorter than its radius")
            }
            return (radius > 0 ? BoxShape.roundedRectangle(radius) : .rectangle).memberValue
        default: return nil
        }
    }

    /// How a picture fills its room: by the image view's scaling, and covering where the view stands past it.
    private static func aspect(of image: AppKitImageView) -> ContentMode {
        switch image.nativeImageScaling {
        case .scaleProportionallyUpOrDown: .fit
        case .scaleNone: .center
        default: image.renderedImageFrame == image.bounds ? .stretch : .fill
        }
    }

    /// Where a control's words stand across it, as AppKit aligns them, read in the user's direction.
    /// Where `control`'s words stand, in the direction of the element's `view` holding it.
    private static func alignment(_ control: NSControl?, in view: NSView) -> TextAlignment {
        alignment(control?.alignment ?? .natural, in: view.userInterfaceLayoutDirection)
    }

    /// The line's end `native` stands at, as `direction` says it.
    private static func alignment(_ native: NSTextAlignment, in direction: NSUserInterfaceLayoutDirection) -> TextAlignment {
        switch native {
        case .center: .center
        case .right: direction == .rightToLeft ? .start : .end
        case .left: direction == .rightToLeft ? .end : .start
        default: .start
        }
    }

    /// A scroll bar's showing: none, always, or as AppKit decides it - hidden until the user scrolls.
    private static func bar(shown: Bool, hides: Bool) -> ScrollIndicatorVisibility {
        !shown ? .never : hides ? .automatic : .visible
    }
}

#endif
