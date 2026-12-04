// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A SearchField: WinUI's `AutoSuggestBox` with its search glyph, whose query submits - a `PasswordBox` while its
/// words are hidden (`FieldControl`). The box types in the text box its template holds, which takes what the box says
/// of it: whether it is read only, the case typing takes, the words typed across it and how typing is checked,
/// predicted and keyed; the placeholder's color stands in the box's theme resources.
/// Design: docs/design/platforms/winui/controls.md#a-password
@MainActor
final class WinUISearchFieldView: WinUITextInputView {
    /// Whether the search stands as a `PasswordBox`, its words hidden.
    private(set) var isPassword = false

    private var readOnly = false
    private var alignment = TextAlignment.start
    private var traits = InputTraits(spellChecked: true, predicted: true, purpose: nil)

    override func measure(width: Double?, height: Double?) -> Size {
        measuredOnOneLine(width: width, height: height)
    }

    init() {
        super.init { number in stateui_winui_search_make(number) }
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

    /// The placeholder's color; nil for the theme's. A password box colors it as a field's does.
    func setPlaceholderColor(_ color: MemberValue?) {
        guard !isPassword else { return setLook(alignment: .start, placeholderColor: color) }
        let argb = color?.argb
        stateui_winui_search_set_placeholder_color(handle, argb ?? 0, argb != nil)
    }

    /// Stands a `PasswordBox`, or the search box again, in the search's place, holding its words: the box's own
    /// styling waits while the password box stands, and is written on the box again as it comes back.
    func setPassword(_ password: Bool) {
        guard password != isPassword else { return }

        let words = text
        isPassword = password
        let made: StateUIObjectRef = switch FieldControl.standing(for: SearchFieldContract.nodeType, hidden: password) {
        case .secure: stateui_winui_password_make(number)
        case .plain, .search: stateui_winui_search_make(number)
        }
        replaceNative(with: made)
        ProgramWrite.perform { setText(words) }
    }

    private func styleTheBox() {
        guard !isPassword else { return }
        stateui_winui_search_set_box(
            handle, readOnly, textCase.rawValue, alignment.rawValue, traits.checksSpelling, traits.predicts,
            WinUIInputScope(traits).rawValue)
    }
}
