// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A Picker: WinUI's `ComboBox`, its options, the one selected and its list, which the user opens and closes - or, as
/// its kind says, a `SelectorBar` of segments, `RadioButtons` or a `SelectorBar` floating by itself, the relay telling each
/// apart.
/// Design: docs/design/platforms/winui/controls.md#a-picker
@MainActor
final class WinUIPickerView: WinUIView {
    override var takesDirection: Bool { true }

    /// What the picker does as the user selects, opens its list and closes it.
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    /// Whose the list's opening and closing are.
    private var showing = PickerOpening()

    /// The option selected last, as the program wrote it or the user made it: WinUI's `RadioButtons` applies the
    /// program's a turn after the write, once its buttons stand, and tells it as a change - the program's own.
    /// Design: docs/design/platforms/winui/controls.md#a-pickers-segments-and-radio-buttons
    private var standing: Int?

    init(kind: PickerKind = .menu) {
        super.init { number in stateui_winui_picker_make(number, kind.rawValue) }
    }

    /// The options, the one selected - written only where `writeSelection` or the options changed, so the user's
    /// selection is never argued with - and what the picker says while none is.
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let options = write.options {
            let sides = options.map { $0.side().rawValue }
            WinUIStrings.withChoices(options) { words, says, icons, count in
                stateui_winui_picker_set_options(handle, words, says, icons, sides, count)
            }
        }
        if write.writesSelection { standing = write.selectedIndex ?? -1 }
        stateui_winui_picker_set(handle, Int32(clamping: write.selectedIndex ?? -1), write.writesSelection, title)
    }

    /// Where the options stand across the picker.
    func setAlignment(_ alignment: TextAlignment) {
        stateui_winui_picker_set_alignment(handle, alignment.rawValue)
    }

    /// Opens or closes the list; neither is the user's, so neither is reported.
    func setOpen(_ open: Bool) {
        if showing.programAsks(open: open, shown: isOpen) { stateui_winui_picker_set_open(handle, open) }
    }

    /// Whether the list shows.
    var isOpen: Bool { stateui_winui_picker_is_open(handle) }

    /// The option WinUI shows selected; -1 for none.
    var selectedIndex: Int { Int(stateui_winui_picker_selected(handle)) }

    override func chose(_ index: Int) {
        guard index != standing else { return }
        standing = index
        onSelectionChanged?(index)
    }

    /// The list opened or closed: the user's, reported; the program's, not.
    override func presented(_ open: Bool) {
        guard showing.heard(open: open) else { return }
        if open { onOpened?() } else { onClosed?() }
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
        onOpened = nil
        onClosed = nil
        stateui_winui_choices_let_go(handle)
    }
}
