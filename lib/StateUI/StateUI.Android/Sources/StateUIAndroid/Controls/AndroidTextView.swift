// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A Text: a `TextView` - its words, or runs of them each in its own color, size and weight.
/// Design: docs/design/platforms/android/controls.md#a-texts-words
@MainActor
final class AndroidTextView: AndroidTextualView {
    /// A `TextView` in the theme's primary words color, which its own text appearance leaves secondary.
    /// Design: docs/design/platforms/android/controls.md#a-texts-words
    init() {
        super.init { _ in
            let label = Java.new(JavaAPI.textView, JavaAPI.newTextView, .object(AndroidRuntime.context))
            Java.frame {
                let words = Java.callStaticObject(JavaAPI.views, JavaAPI.primaryWords, .object(AndroidRuntime.context))
                Java.call(label.reference, JavaAPI.setTextColors, .object(words))
            }
            return label
        }
    }

    /// The words as runs, each part of a look that differs from the label's in one Java span over all the neighbors
    /// sharing it.
    /// Design: docs/design/platforms/android/controls.md#a-listings-spans
    func setRuns(_ runs: [TextRun]) {
        let points = (scaled: Self.pixels(perPoint: true), fixed: Self.pixels(perPoint: false))
        let labelPoints = Double(Java.callFloat(reference, JavaAPI.getTextSize)) / (scales ? points.scaled : points.fixed)
        let parts = runs.map { run in
            (length: Int32(run.text.utf16.count),
             spans: AndroidRunSpan.spans(of: run.look, labelScales: scales, points: points.scaled, labelPoints: labelPoints))
        }
        Java.frame {
            let words = Java.new(
                JavaAPI.spannableString, JavaAPI.newSpannableString, .object(Java.string(runs.map(\.text).joined())))
            for (span, range) in AndroidRunSpan.shared(parts) {
                guard let made = span.make() else { continue }
                Java.call(
                    words.reference, JavaAPI.setSpan,
                    .object(made.reference), .int(range.lowerBound), .int(range.upperBound), .int(Self.exclusive))
            }
            withExtendedLifetime(words) { Java.call(reference, JavaAPI.setText, .object(words.reference)) }
        }
        setLetterSpacing(letterSpacing)
    }

    /// Where the words stand in the label's room, across and down.
    func setAlignment(horizontal: TextAlignment, vertical: VerticalTextAlignment) {
        Java.call(
            reference, JavaAPI.setGravity,
            .int(AndroidViewConstants.gravity(across: horizontal) | AndroidViewConstants.gravity(down: vertical)))
    }

    /// The height of a line, as a multiple of the font's own; nil for the font's.
    func setLineHeight(_ multiple: Double?) {
        Java.call(reference, JavaAPI.setLineSpacing, .float(0), .float(Float(multiple.flatMap { $0 > 0 ? $0 : nil } ?? 1)))
    }

    /// Whether the user can select the words and copy them.
    var isSelectable: Bool {
        get { Java.callBool(reference, JavaAPI.isTextSelectable) }
        set { Java.call(reference, JavaAPI.setTextIsSelectable, .bool(newValue)) }
    }

    /// A line under the words, or through them.
    func setDecorations(_ decorations: TextDecorations?) {
        var flags = Java.callInt(reference, JavaAPI.getPaintFlags) & ~(Self.underline | Self.strikethrough)
        if decorations?.contains(.underline) == true { flags |= Self.underline }
        if decorations?.contains(.strikethrough) == true { flags |= Self.strikethrough }
        Java.call(reference, JavaAPI.setPaintFlags, .int(flags))
    }

    /// `Spanned.SPAN_EXCLUSIVE_EXCLUSIVE`, and `Paint`'s underline and strike-through flags.
    private static let exclusive: Int32 = 33
    private static let underline: Int32 = 8
    private static let strikethrough: Int32 = 16
}
