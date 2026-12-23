// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// An `android.widget.TextView` or a subclass: the words, their size, weight and color.
@MainActor
class AndroidTextualView: AndroidView {
    private var made: (size: Float, colors: JavaObject)?

    /// The platform's gap between a picture and the words, read before the first is written over it.
    private var platformGap: Int32?

    /// The gap between a picture and the words, in pixels: `written`, in points, else the platform's own again.
    func iconGap(_ written: Double?) -> Int32 {
        let own = platformGap ?? Java.callInt(reference, JavaAPI.getCompoundDrawablePadding)
        platformGap = own
        return written.map(pixels) ?? own
    }

    /// The slant, as last set.
    private(set) var fontAttributes: FontAttributes?

    /// The weight, as last set; nil for the platform's.
    private(set) var fontWeight: FontWeight?

    /// The family the words are drawn in; nil for the platform's.
    private(set) var fontFamily: String?

    /// Whether the words' size follows the user's font scale.
    private(set) var scales = true

    /// The room around the words the tree describes; nil where the view keeps its own.
    private var padding: Insets?
    private var madePadding: (left: Int32, top: Int32, right: Int32, bottom: Int32)?

    /// The words shown.
    func setText(_ text: String) {
        let string = Java.string(text)
        Java.call(reference, JavaAPI.setText, .object(string))
        Java.release(local: string)
    }

    /// The language the words are written in, which Android sets them by - their breaks, their hyphens, the typeface
    /// a script falls back to; nil for the system's.
    private(set) var language: LanguageTag?

    /// Sets the words by the rules of `language`; nil, the system's.
    func setLanguage(_ language: LanguageTag?) {
        guard language != self.language else { return }
        self.language = language
        let tag = language.flatMap { Java.string($0.identifier) }
        let locale = language == nil
            ? Java.callStaticObject(JavaAPI.locale, JavaAPI.defaultLocale)
            : Java.callStaticObject(JavaAPI.locale, JavaAPI.localeForLanguageTag, .object(tag))
        if let locale { Java.call(reference, JavaAPI.setTextLocale, .object(locale)) }
        Java.release(local: locale)
        Java.release(local: tag)
    }

    /// The words the view shows now, read back.
    var text: String {
        guard let sequence = Java.callObject(reference, JavaAPI.getText) else { return "" }

        let string = Java.callObject(sequence, JavaAPI.toString)
        defer {
            Java.release(local: string)
            Java.release(local: sequence)
        }
        return Java.text(string)
    }

    /// How the words look (`TextMembers.look`): their style's size and weight on the platform's type scale, under
    /// the size and weight they give, their slant, family and color, each the platform's own where the look says
    /// nothing.
    func setLook(_ look: TextLook) {
        scales = look.scales
        let (size, weight) = look.standing(roleSize: look.role?.androidSize, roleWeight: look.role?.androidWeight)
        setFontSize(size)
        fontWeight = weight
        fontAttributes = look.attributes
        fontFamily = AndroidTypeRamp.familyName(look)
        applyTypeface()
        setTextColor(look.color)
    }

    /// The size of the words in points - Android's scaled pixels where they follow the user's font scale, its
    /// density-independent ones where not; nil puts back the platform's, said in the same unit. The space between
    /// the letters is worked out again for it.
    func setFontSize(_ size: Double?) {
        // The platform's own size is read before the first size written over it.
        let made = madeWith
        let points = size ?? Double(made.size) / Self.pixels(perPoint: true)
        let unit = scales ? AndroidViewConstants.scaledPixels : AndroidViewConstants.independentPixels
        Java.call(reference, JavaAPI.setTextSize, .int(unit), .float(Float(points)))
        setLetterSpacing(letterSpacing)
    }

    /// The pixels of one point of text: Android's scaled pixel where the user's font scale applies to it, its
    /// density-independent pixel where not.
    static func pixels(perPoint scaled: Bool) -> Double {
        Java.frame {
            let resources = Java.callObject(AndroidRuntime.context, JavaAPI.getResources)!
            let metrics = Java.callObject(resources, JavaAPI.getDisplayMetrics)!
            let unit = scaled ? AndroidViewConstants.scaledPixels : AndroidViewConstants.independentPixels
            return Double(Java.callStaticFloat(JavaAPI.typedValue, JavaAPI.applyDimension, .int(unit), .float(1), .object(metrics)))
        }
    }

    /// The space between the letters, in points.
    private(set) var letterSpacing = 0.0

    /// The space between the letters in points, which Android counts in ems of the text's own size.
    func setLetterSpacing(_ points: Double) {
        letterSpacing = points
        var look = TextLook()
        look.letterSpacing = points
        let size = Double(Java.callFloat(reference, JavaAPI.getTextSize)) / density
        Java.call(reference, JavaAPI.setLetterSpacing, .float(Float(look.letterSpacing(inEmsOf: size))))
    }

    /// Draws the words in the family, weight, slant and digits last set again - after anything that put back the
    /// platform's typeface.
    func applyTypeface() {
        let italic = fontAttributes?.contains(.italic) == true
        let face = AndroidTypeRamp.local(family: fontFamily, weight: fontWeight, italic: italic)
        // A weighted face carries its slant; the platform's takes it from the style bits.
        let style = fontWeight == nil && italic ? AndroidTypeRamp.italicStyle : 0
        Java.call(reference, JavaAPI.setTypeface, .object(face), .int(style))
        Java.release(local: face)
        let features = AndroidTypeRamp.features(fontAttributes)
        Java.call(reference, JavaAPI.setFontFeatureSettings, .object(features))
        Java.release(local: features)
    }

    /// How the words break, and how many lines show: a line cut or truncated is one line, and only a
    /// truncated one says so; wrapped words held to some lines end the last with an ellipsis.
    func setLines(breaking: LineBreak, maximum: Int?) {
        let lines = breaking.lines(maximum: maximum).map { Int32(clamping: $0) } ?? Int32.max
        Java.call(reference, JavaAPI.setMaxLines, .int(lines))
        Java.call(reference, JavaAPI.setHorizontallyScrolling, .bool(breaking == .noWrap))

        let truncation: String? = switch breaking {
        case .headTruncation: "START"
        case .middleTruncation: "MIDDLE"
        case .tailTruncation: "END"
        default: breaking.endsWithEllipsis(maximum: maximum) ? "END" : nil
        }
        let at = truncation.map { Java.staticObject(JavaAPI.truncateAt, $0, "Landroid/text/TextUtils$TruncateAt;") }
        withExtendedLifetime(at) { Java.call(reference, JavaAPI.setEllipsize, .object(at?.reference)) }
    }

    /// The words' color; nil puts back the platform's (`plainWordColors`).
    func setTextColor(_ color: MemberValue?) {
        // The platform's colors are read before the first written over them - a role's included.
        _ = madeWith
        writtenTextColor = color
        if let argb = color.flatMap(Self.argb) {
            let colors = Java.callStaticObject(
                JavaAPI.views, JavaAPI.textColors, .object(AndroidRuntime.context), .int(argb))
            Java.call(reference, JavaAPI.setTextColors, .object(colors))
            Java.release(local: colors)
        } else {
            let plain = plainWordColors
            withExtendedLifetime(plain) { Java.call(reference, JavaAPI.setTextColors, .object(plain.reference)) }
        }
    }

    /// The color the tree wrote for the words; nil for none.
    private(set) var writtenTextColor: MemberValue?

    /// The words' colors where none is written: the platform's, as the view was made.
    var plainWordColors: JavaObject { madeWith.colors }

    /// The direction the view lays out in, which says which side its padding's start stands at.
    var direction = LayoutDirection.leftToRight {
        didSet { if direction != oldValue, padding != nil { applyPadding() } }
    }

    /// The room around the words, in points; nil puts back the platform's.
    func setPadding(_ insets: Insets?) {
        padding = insets
        applyPadding()
    }

    /// The pixels kept on the right beyond the padding: a button's room for its menu's arrow.
    var rightRoom: Int32 = 0 {
        didSet { if rightRoom != oldValue { applyPadding() } }
    }

    /// The padding's right side in pixels, without the room kept beyond it: the tree's, else the platform's.
    var paddingRight: Int32 {
        padding.map { pixels($0.sides(in: direction).right) } ?? platformPadding.right
    }

    /// A new background brings its own padding; the tree's is put back over it.
    /// Design: docs/design/platforms/android/controls.md#the-background-a-view-is-made-with
    override func showBackground(_ drawable: JavaObject?) {
        super.showBackground(drawable)
        if padding != nil || rightRoom != 0 { applyPadding() }
    }

    private func applyPadding() {
        let platform = platformPadding
        let sides = padding.map { $0.sides(in: direction) }
            .map { (pixels($0.left), pixels($0.top), pixels($0.right), pixels($0.bottom)) } ?? platform
        let reach = framedReach
        appliedReach = reach
        func plus(_ side: Int32, _ more: Int32) -> Int32 { Int32(exactly: Int64(side) + Int64(more)) ?? 0 }
        Java.call(
            reference, JavaAPI.setPadding, .int(plus(sides.0, reach.left)), .int(plus(sides.1, reach.top)),
            .int(plus(plus(sides.2, rightRoom), reach.right)), .int(plus(sides.3, reach.bottom)))
    }

    override var takesWordsFrame: Bool { true }

    /// What the words' frame adds to its padding on each side, in pixels: negative where it reaches past the box.
    /// Design: docs/design/host/motion.md#words-on-the-way
    var framedReach: (left: Int32, top: Int32, right: Int32, bottom: Int32) {
        guard let wordsFrame, let box = placedSize else { return (0, 0, 0, 0) }
        let (left, top) = (pixels(wordsFrame.x), pixels(wordsFrame.y))
        // Words as large as the box they are bound for take the pixels that box will be laid out at.
        let bound = destination.flatMap { place in
            abs(place.width - wordsFrame.width) < 0.5 && abs(place.height - wordsFrame.height) < 0.5
                ? AndroidPixels.frame(place, density: density) : nil
        }
        let width = bound.map { $0.right - $0.left } ?? pixels(wordsFrame.width)
        let height = bound.map { $0.bottom - $0.top } ?? pixels(wordsFrame.height)
        return (left, top, box.width - left - width, box.height - top - height)
    }

    /// Where its place travels, as it set out; nil standing.
    private var destination: Rect?

    override func travels(to destination: Rect?) {
        self.destination = destination
    }

    /// The words laid out for their frame's size, standing in it, cut to the box while it travels: laid out again
    /// where it stands, as its padding changed.
    override func frameWords() {
        applyPadding()
        guard let box = placedSize else { return }
        Java.frame {
            guard wordsFrame != nil else { return Java.call(reference, JavaAPI.setClipBounds, .object(nil)) }
            let bounds = Java.new(JavaAPI.graphicsRect, JavaAPI.newGraphicsRect, .int(0), .int(0), .int(box.width), .int(box.height))
            withExtendedLifetime(bounds) { Java.call(reference, JavaAPI.setClipBounds, .object(bounds.reference)) }
        }
        layout(placedFrame)
    }

    /// The reach its padding holds now: a box placed anew is measured before its frame follows it.
    private(set) var appliedReach: (left: Int32, top: Int32, right: Int32, bottom: Int32) = (0, 0, 0, 0)

    /// Measured as it stands with no words' frame: the padding the frame added taken back.
    override func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        let reach = appliedReach
        let (across, down) = (Int64(reach.left) + Int64(reach.right), Int64(reach.top) + Int64(reach.bottom))
        guard across != 0 || down != 0 else { return super.measure(width: width, height: height) }
        func widened(_ spec: Int32, by more: Int64) -> Int32 {
            let mode = spec & AndroidViewConstants.modes
            guard mode != AndroidViewConstants.unspecified else { return spec }
            return AndroidViewConstants.spec(mode, AndroidPixels.size(Double(Int64(AndroidViewConstants.size(spec)) + more)))
        }
        let measured = super.measure(width: widened(width, by: across), height: widened(height, by: down))
        return (AndroidPixels.size(Double(Int64(measured.width) - across)), AndroidPixels.size(Double(Int64(measured.height) - down)))
    }

    /// The padding the view was made with, the platform's, read before the first change.
    private var platformPadding: (left: Int32, top: Int32, right: Int32, bottom: Int32) {
        if let madePadding { return madePadding }
        let read = (
            Java.callInt(reference, JavaAPI.getPaddingLeft), Java.callInt(reference, JavaAPI.getPaddingTop),
            Java.callInt(reference, JavaAPI.getPaddingRight), Java.callInt(reference, JavaAPI.getPaddingBottom))
        madePadding = read
        return read
    }

    /// The size and colors the view was made with, read before the first change.
    private var madeWith: (size: Float, colors: JavaObject) {
        if let kept = made { return kept }

        let kept = (
            size: Java.callFloat(reference, JavaAPI.getTextSize),
            colors: JavaObject(Java.callObject(reference, JavaAPI.getTextColors)!))
        made = kept
        return kept
    }
}
