// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A WinUI `TextBlock`: its words, how they break and stand, and the space between the letters and the lines.
/// Design: docs/design/platforms/winui/controls.md#words
@MainActor
class WinUITextualView: WinUIView {
    override var takesDirection: Bool { true }

    /// The font's size, the space between the letters and the height of a line - what the spacing is measured
    /// against, and what it is.
    private(set) var look = TextLook()

    /// How the words break; wrapped unless the element says otherwise.
    private(set) var breaks = LineBreak.wordWrap

    /// The size WinUI draws body text at, in DIPs.
    static let platformFontSize = 14.0

    /// How much taller than its size a line of Segoe UI stands.
    static let lineHeightOfFont = 4.0 / 3.0

    init() {
        super.init { _ in stateui_winui_text_make() }
    }

    /// The words' natural size, as WinUI last measured them at no width; nil once anything they stand in changed.
    private var natural: Size?

    /// A line that never wraps keeps its natural size; wrapped words take the room offered, and keep their natural
    /// size - the layout's own measure at no width - in a room at least that wide, WinUI not asked again there
    /// (`MeasurementCache.holds`).
    /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
    override func measure(width: Double?, height: Double?) -> Size {
        if breaks.truncates { return measureCutShort(width: width, height: height) }
        guard breaks.wraps, let width else {
            let size = super.measure(width: nil, height: height)
            natural = size
            return size
        }
        if let natural, MeasurementCache.holds(natural, in: width) {
            // WinUI stands the words at no less than its last measure asked: last measured at a width, they are
            // measured at none again, in a measure - never at their own width, which WinUI may break a pixel short.
            if lastMeasuredWidth != .infinity, !WinUIView.inArrangement {
                return super.measure(width: nil, height: height)
            }
            return natural
        }
        return super.measure(width: width, height: height)
    }

    /// The size of a line cut short with an ellipsis: its natural one in any room, WinUI asked once more in a narrower
    /// one, where it ends the line - and nothing inside an arrangement.
    /// Design: docs/design/platforms/winui/layout.md#a-line-cut-short
    private func measureCutShort(width: Double?, height: Double?) -> Size {
        let whole = natural ?? super.measure(width: nil, height: height)
        natural = whole
        guard !WinUIView.inArrangement else { return whole }
        let narrower = width.flatMap { MeasurementCache.holds(whole, in: $0) ? nil : $0 }
        _ = super.measure(width: narrower, height: height)
        return whole
    }

    override func invalidateMeasure() {
        forgetNaturalSize()
        super.invalidateMeasure()
    }

    /// Forgets the words' natural size: what they are, or how they stand, changed.
    func forgetNaturalSize() {
        natural = nil
    }

    /// The words shown.
    func setText(_ text: String) {
        forgetNaturalSize()
        stateui_winui_text_set_text(handle, text)
    }

    /// The words the element shows now, read back from WinUI.
    var text: String {
        WinUIView.words(of: handle)
    }

    /// The font a look gives, remembering its size for the spacing measured against it.
    func setTextFont(_ look: TextLook) {
        forgetNaturalSize()
        self.look.size = setFont(look).flatMap { $0 > 0 ? $0 : nil }
        writeSpacing()
    }

    /// How the words break - wrapped, on one line, or cut short - and the most lines; nil for any
    /// (`LineBreak.lines`): wrapped words held to some lines end the last with an ellipsis.
    func setLines(breaking: LineBreak, maximum: Int?) {
        forgetNaturalSize()
        let changed = breaks != breaking
        breaks = breaking
        stateui_winui_text_set_lines(
            handle, breaking.wraps, Int32(breaking.lines(maximum: maximum) ?? 0),
            breaking.truncates || breaking.endsWithEllipsis(maximum: maximum))
        if changed { measureAgain() }
    }

    /// Where the words stand across the label.
    func setAlignment(horizontal: TextAlignment) {
        stateui_winui_text_set_alignment(handle, horizontal.rawValue)
    }

    /// The space between the letters, in DIPs.
    func setLetterSpacing(_ points: Double) {
        forgetNaturalSize()
        look.letterSpacing = points
        writeSpacing()
    }

    /// The height of a line, as a multiple of the font's own; nil for the font's.
    func setLineHeight(_ multiple: Double?) {
        forgetNaturalSize()
        look.lineHeight = multiple.flatMap { $0 > 0 ? $0 : nil }
        writeSpacing()
    }

    /// A line under the words, or through them.
    func setDecorations(_ decorations: TextDecorations?) {
        forgetNaturalSize()
        stateui_winui_text_set_decorations(
            handle, decorations?.contains(.underline) == true, decorations?.contains(.strikethrough) == true)
    }

    /// `ems` in the thousandths WinUI spaces letters by: none where its 32 bits cannot hold them.
    static func thousandths(ofAnEm ems: Double) -> Int32 {
        GeometryArithmetic.pixels(ems, density: 1000) ?? 0
    }

    /// WinUI spaces letters in thousandths of an em and lines in DIPs: both measured against the font's size.
    private func writeSpacing() {
        let size = look.size ?? Self.platformFontSize
        let thousandths = Self.thousandths(ofAnEm: look.letterSpacing(inEmsOf: size))
        let line = look.lineHeight.map { $0 * size * Self.lineHeightOfFont } ?? 0
        stateui_winui_text_set_spacing(handle, thousandths, line)
    }
}

extension WinUIView {
    /// The words a text block or a button's caption shows now, read back from WinUI.
    static func words(of handle: StateUIObjectRef) -> String {
        let length = Int(stateui_winui_text(handle, nil, 0))
        var bytes = [CChar](repeating: 0, count: length + 1)
        _ = stateui_winui_text(handle, &bytes, Int32(bytes.count))
        return String(decoding: bytes.prefix(length).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
