// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

enum AppKitVerticalTextAlignment: Int32, Equatable {
    case start = 0
    case center = 1
    case end = 2
}

/// A native read-only text surface with StateUI-owned padding and vertical
/// placement. AppKit still owns glyph shaping, wrapping and drawing.
@MainActor
final class AppKitTextView: AppKitPanelView, AppKitWidthConstrainedMeasuring, AppKitBaselineMeasuring,
    AppKitMeasurementCaching {
    private let textField: NSTextField = AppKitLabel(labelWithString: "")
    let measurements = MeasurementCache(holdsWhenWider: true)

    private(set) var padding = NSEdgeInsets()
    private(set) var horizontalTextAlignment: NSTextAlignment = .left
    private(set) var verticalTextAlignment: AppKitVerticalTextAlignment = .start
    private(set) var maximumNumberOfLines = 0
    private(set) var lineBreakMode: NSLineBreakMode = .byWordWrapping

    var attributedStringValue: NSAttributedString { textField.attributedStringValue }
    var stringValue: String { textField.stringValue }

    /// The language the words are written in, which VoiceOver reads them in; nil for the system's.
    /// Design: docs/design/platforms/appkit/views.md#the-language-of-the-words
    var language: String? {
        didSet {
            guard language != oldValue else { return }
            textField.attributedStringValue = languaged(textField.attributedStringValue)
        }
    }

    /// `text` saying its language over the whole of it, or none.
    private func languaged(_ text: NSAttributedString) -> NSAttributedString {
        let marked = NSMutableAttributedString(attributedString: text)
        let whole = NSRange(location: 0, length: marked.length)
        if let language { marked.addAttribute(.accessibilityLanguage, value: language, range: whole) }
        else { marked.removeAttribute(.accessibilityLanguage, range: whole) }
        return marked
    }

    /// Whether the user can select the words and copy them.
    var isSelectable: Bool {
        get { textField.isSelectable }
        set { textField.isSelectable = newValue }
    }
    var textFrame: NSRect { textField.frame }
    var nativeTextSizeForTesting: NSSize { textField.cell?.cellSize ?? .zero }
    private(set) var nativeMeasurementCountForTesting = 0
    var textForTesting: NSAttributedString { textField.attributedStringValue }

    override var isFlipped: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        textField.isEditable = false
        textField.isSelectable = false
        textField.isBezeled = false
        textField.drawsBackground = false
        textField.maximumNumberOfLines = 0
        addSubview(textField)
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitTextView is created in code")
    }

    func apply(
        attributedText: NSAttributedString,
        padding: NSEdgeInsets,
        horizontalAlignment: NSTextAlignment,
        verticalAlignment: AppKitVerticalTextAlignment,
        breaking: LineBreak,
        maximumNumberOfLines: Int
    ) {
        let lineBreakMode = NSLineBreakMode(breaking)
        let styled = languaged(paragraphStyled(
            attributedText, alignment: horizontalAlignment, breaking: lineBreakMode))
        let unchanged = textField.attributedStringValue.isEqual(to: styled)
            && horizontalTextAlignment == horizontalAlignment
            && verticalTextAlignment == verticalAlignment
            && self.lineBreakMode == lineBreakMode
            && self.maximumNumberOfLines == max(0, maximumNumberOfLines)
            && NSEdgeInsetsEqual(self.padding, padding)
        guard !unchanged else { return }

        textField.attributedStringValue = styled
        textField.alignment = horizontalAlignment
        textField.maximumNumberOfLines = max(0, maximumNumberOfLines)
        textField.lineBreakMode = lineBreakMode
        textField.cell?.wraps = breaking.wraps
        textField.cell?.truncatesLastVisibleLine = breaking.endsWithEllipsis(maximum: maximumNumberOfLines)
        textField.cell?.isScrollable = false

        self.padding = padding
        horizontalTextAlignment = horizontalAlignment
        verticalTextAlignment = verticalAlignment
        self.lineBreakMode = lineBreakMode
        self.maximumNumberOfLines = max(0, maximumNumberOfLines)
        invalidateMeasurements()
    }

    /// `text` carrying the paragraph rules this label draws by.
    ///
    /// A cell draws an attributed string by the style inside that string, so a
    /// text field's own `alignment` moves nothing once the words arrive
    /// attributed. `.left` becomes `.natural`, leaving words written right to
    /// left starting at their own edge.
    private func paragraphStyled(
        _ text: NSAttributedString,
        alignment: NSTextAlignment,
        breaking lineBreakMode: NSLineBreakMode
    ) -> NSAttributedString {
        let styled = NSMutableAttributedString(attributedString: text)
        let whole = NSRange(location: 0, length: styled.length)
        var runs: [(range: NSRange, paragraph: NSParagraphStyle?)] = []
        styled.enumerateAttribute(.paragraphStyle, in: whole) { value, range, _ in
            runs.append((range, value as? NSParagraphStyle))
        }

        for run in runs {
            let paragraph = run.paragraph?.mutableCopy() as? NSMutableParagraphStyle
                ?? NSMutableParagraphStyle()
            paragraph.alignment = alignment == .left ? .natural : alignment
            paragraph.lineBreakMode = lineBreakMode
            styled.addAttribute(.paragraphStyle, value: paragraph, range: run.range)
        }

        return styled
    }

    override var intrinsicContentSize: NSSize {
        fittingContentSize(width: nil)
    }

    func fittingContentSize(width: CGFloat?) -> NSSize {
        measurements.size(offering: width) { measuredContentSize(width: width) }
    }

    /// Asks the native cell for the text's size inside `width`.
    private func measuredContentSize(width: CGFloat?) -> NSSize {
        let horizontalInsets = padding.left + padding.right
        let verticalInsets = padding.top + padding.bottom
        let contentWidth = width.map { max(0, $0 - horizontalInsets) }
        let bounds = NSRect(
            x: 0,
            y: 0,
            width: contentWidth ?? .greatestFiniteMagnitude,
            height: .greatestFiniteMagnitude)
        nativeMeasurementCountForTesting += 1
        let measured = wordsSize(in: bounds)
        let naturalWidth = ceil(measured.width) + horizontalInsets
        return NSSize(
            width: width.map { min(max(0, $0), naturalWidth) } ?? naturalWidth,
            height: ceil(measured.height) + verticalInsets)
    }

    /// The words' size in `bounds` as the native cell says it: of several paragraphs, their sizes one under another.
    /// Design: docs/design/platforms/appkit/views.md#a-long-text
    private func wordsSize(in bounds: NSRect) -> NSSize {
        guard let cell = textField.cell else { return .zero }
        let text = attributedStringValue
        let words = text.string as NSString
        guard maximumNumberOfLines == 0, words.rangeOfCharacter(from: .newlines).location != NSNotFound,
              let one = cell.copy() as? NSCell
        else { return cell.cellSize(forBounds: bounds) }

        var size = NSSize.zero
        var (start, end, contentsEnd) = (0, 0, 0)
        repeat {
            start = end
            words.getParagraphStart(nil, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: start, length: 0))
            // An empty line stands as tall as its break's font.
            one.attributedStringValue = contentsEnd > start
                ? text.attributedSubstring(from: NSRange(location: start, length: contentsEnd - start))
                : NSAttributedString(string: " ", attributes: text.attributes(at: min(start, text.length - 1), effectiveRange: nil))
            let paragraph = one.cellSize(forBounds: bounds)
            size = NSSize(width: max(size.width, paragraph.width), height: size.height + paragraph.height)
        } while end > contentsEnd
        return size
    }

    /// Its label's first baseline, below the padding.
    func firstBaseline(width: CGFloat?) -> CGFloat? {
        padding.top + textField.firstBaselineOffsetFromTop
    }

    /// The frame its words stand in while its box travels, in its own coordinates - laid out at that frame's size,
    /// cut to the box; nil standing. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: NSRect? {
        didSet {
            guard wordsFrame != oldValue else { return }
            clipsToBounds = wordsFrame != nil
            needsLayout = true
        }
    }

    override func layout() {
        super.layout()
        let box = wordsFrame ?? bounds
        let content = NSRect(
            x: box.minX + padding.left,
            y: box.minY + padding.top,
            width: max(0, box.width - padding.left - padding.right),
            height: max(0, box.height - padding.top - padding.bottom))
        let measured = fittingContentSize(width: box.width)
        let naturalHeight = max(0, measured.height - padding.top - padding.bottom)
        let height = min(content.height, naturalHeight)
        let y: CGFloat = switch verticalTextAlignment {
        case .start: content.minY
        case .center: content.midY - height / 2
        case .end: content.maxY - height
        }
        textField.frame = NSRect(x: content.minX, y: y, width: content.width, height: height)
    }

}

/// The label a Text draws in. One that wraps and shows every line draws from a layout of its words it keeps - laid
/// out again only when its words or its width change - and draws only the lines a strip shows: AppKit draws a view
/// strip by strip as a scroller uncovers it, and a label of its own lays the whole text out again for each strip.
/// Design: docs/design/platforms/appkit/views.md#a-long-text
@MainActor
final class AppKitLabel: NSTextField {
    private let words = NSTextStorage()
    private let lines = NSLayoutManager()
    private let room = NSTextContainer()

    /// The words and the width the kept layout stands for; nil before the first.
    private var laidOut: (text: NSAttributedString, width: CGFloat)?
    private(set) var layoutsForTesting = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        lines.addTextContainer(room)
        words.addLayoutManager(lines)
        // A label's cell sets its lines in this far from each side.
        room.lineFragmentPadding = 2
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitLabel is made in code")
    }

    /// Whether the label draws from its kept layout: it wraps, and shows every line; a truncated one draws as its
    /// cell does.
    private var drawsKeptLayout: Bool {
        maximumNumberOfLines == 0 && cell?.wraps == true
            && (lineBreakMode == .byWordWrapping || lineBreakMode == .byCharWrapping)
    }

    /// The whole of the view under a transform, which AppKit leaves out of what it takes for visible.
    override var visibleRect: NSRect { drawnRect(visible: super.visibleRect) }

    override func draw(_ dirtyRect: NSRect) {
        guard drawsKeptLayout else { return super.draw(dirtyRect) }
        keepLayout()
        let shown = lines.glyphRange(forBoundingRect: dirtyRect, in: room)
        lines.drawBackground(forGlyphRange: shown, at: .zero)
        lines.drawGlyphs(forGlyphRange: shown, at: .zero)
    }

    /// Lays the words out for the label's width where they or the width changed since.
    private func keepLayout() {
        let text = attributedStringValue
        if let laidOut, laidOut.width == bounds.width, laidOut.text.isEqual(to: text) { return }
        laidOut = (text, bounds.width)
        room.size = NSSize(width: bounds.width, height: .greatestFiniteMagnitude)
        let colored = NSMutableAttributedString(attributedString: text)
        let whole = NSRange(location: 0, length: colored.length)
        colored.enumerateAttribute(.foregroundColor, in: whole) { value, range, _ in
            if value == nil { colored.addAttribute(.foregroundColor, value: textColor ?? .labelColor, range: range) }
        }
        words.setAttributedString(colored)
        layoutsForTesting += 1
    }
}
#endif
