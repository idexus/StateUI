// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A SearchField: WinUI's `AutoSuggestBox` with its search glyph, whose query submits. The box types in the text box
/// its template holds, which takes what the box says of it: whether it is read only, the case typing takes, the words
/// typed across it and how typing is checked, predicted and keyed; the placeholder's color stands in the box's theme
/// resources.
@MainActor
final class WinUISearchFieldView: WinUITextInputView, BarHeldSearch {
    weak var holder: (any SearchHolding)?

    private var readOnly = false
    private var alignment = TextAlignment.start
    private var traits = InputTraits(spellChecked: true, predicted: true, purpose: nil)

    override func measure(width: Double?, height: Double?) -> Size {
        measuredOnOneLine(width: width, height: height)
    }

    /// Told as the bar it stands on may stand it otherwise: it lets the keyboard go - true - or the program writes its
    /// words.
    private var onStandingChanged: ((_ letsKeyboardGo: Bool) -> Void)?

    /// Whether its element says it takes input.
    private(set) var takesInput = true

    init(onBar: Bool = false) {
        super.init { number in stateui_winui_search_make(number, onBar) }
    }

    /// Stands on a bar laying it out itself, which `changed` tells.
    func standsOnABar(_ changed: @escaping (_ letsKeyboardGo: Bool) -> Void) {
        onStandingChanged = changed
    }

    /// Leaves such a bar.
    func leavesItsBar() {
        onStandingChanged = nil
    }

    override func focusChanged(_ focused: Bool) {
        let lets = !focused && heardFocus != false
        super.focusChanged(focused)
        guard lets else { return }
        letsKeyboardGo = true
        defer { letsKeyboardGo = false }
        onStandingChanged?(true)
    }

    /// Whether the user is typing into it: it has the keyboard, and is not letting it go now.
    var isEdited: Bool { !letsKeyboardGo && stateui_winui_focused(handle) }
    private var letsKeyboardGo = false

    override func setText(_ text: String) {
        super.setText(text)
        onStandingChanged?(false)
    }

    override func setEnabled(_ enabled: Bool) {
        super.setEnabled(enabled)
        takesInput = enabled
    }

    override func setCasing(_ textCase: TextCase) {
        self.textCase = textCase
        styleTheBox()
    }

    /// Whether the user can change the words.
    func setReadOnly(_ readOnly: Bool) {
        self.readOnly = readOnly
        styleTheBox()
    }

    /// The words typed across the box; its placeholder stands at the start whatever it says.
    func setAlignment(_ alignment: TextAlignment) {
        self.alignment = alignment
        styleTheBox()
    }

    /// How typing is checked, predicted and keyed.
    func setTraits(_ traits: InputTraits) {
        self.traits = traits
        styleTheBox()
    }

    /// The placeholder's color; nil for the theme's.
    func setPlaceholderColor(_ color: MemberValue?) {
        let argb = color?.argb
        stateui_winui_search_set_placeholder_color(handle, argb ?? 0, argb != nil)
    }

    private func styleTheBox() {
        stateui_winui_search_set_box(
            handle, readOnly, textCase.rawValue, alignment.rawValue, traits.checksSpelling, traits.predicts,
            WinUIInputScope(traits).rawValue)
    }
}
