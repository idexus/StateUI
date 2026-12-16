// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A Text: a `TextBlock` - its words, or runs of them each in its own color, size, weight, family, letter spacing
/// and background - standing in a `Border`, which draws what the label is drawn over and stands the words across its
/// height.
/// Design: docs/design/platforms/winui/controls.md#runs-of-words
@MainActor
final class WinUITextView: WinUITextualView {
    /// The label's own words, and the runs shown in their place; nil while it shows its own.
    private var ownText = ""
    private var runs: [TextRun]?

    override func setText(_ text: String) {
        ownText = text
        if runs == nil { super.setText(text) }
    }

    override var takesWordsFrame: Bool { true }

    /// What the label is drawn over: a color, a gradient, or nothing.
    override func setBackground(_ value: MemberValue?) {
        let brush = WinUIBrush(value)
        paint(.background, followsSize: brush.followsSize) { [weak self] size in
            guard let handle = self?.handle else { return }
            brush.withRelayBrush(over: size) { stateui_winui_text_set_background(handle, $0) }
        }
    }

    /// Whether the user can select the words and copy them.
    func setSelectable(_ selectable: Bool) {
        stateui_winui_text_set_selectable(handle, selectable)
    }

    /// Where the words stand down the label's height.
    func setVerticalAlignment(_ alignment: VerticalTextAlignment) {
        stateui_winui_text_set_vertical(handle, alignment.rawValue)
    }

    /// Runs of words shown in place of the label's own (`MountedElement.textRuns`), each in its own look over the
    /// label's; nil shows its own words again.
    func setRuns(_ runs: [TextRun]?) {
        // Shown without runs before, the label's own words stand already.
        guard runs != nil || self.runs != nil else { return }
        forgetNaturalSize()
        self.runs = runs
        guard let runs else { return super.setText(ownText) }

        WinUIStrings.withCStrings(runs.map(\.text)) { texts in
            WinUIStrings.withCStrings(runs.map { WinUIView.familyName($0.look) ?? "" }) { families in
                let words = runs.indices.map { index in
                    let look = runs[index].look
                    let color = look.color?.argb
                    let background = look.background?.argb
                    // The space between the letters in ems of the run's own size, its label's where it says none.
                    let shown = look.over(self.look)
                    let (size, weight) = look.standing(
                        roleSize: look.role?.winUISize, roleWeight: look.role?.winUIWeight)
                    let shownSize = shown.standing(roleSize: shown.role?.winUISize, roleWeight: nil).size
                    let spacing = shown.letterSpacing(inEmsOf: shownSize ?? Self.platformFontSize)
                    return StateUIWordsRun(
                        text: texts[index], color: color ?? 0, background: background ?? 0, size: size ?? 0,
                        hasColor: color != nil, hasBackground: background != nil,
                        weight: Int32(weight?.number ?? 0), italic: look.attributes.contains(.italic),
                        tabularDigits: look.attributes.contains(.monospacedDigits),
                        underline: look.decorations.contains(.underline),
                        strikethrough: look.decorations.contains(.strikethrough), family: families[index],
                        spacing: Self.thousandths(ofAnEm: spacing))
                }
                stateui_winui_text_set_runs(handle, words, Int32(words.count))
            }
        }
    }
}
