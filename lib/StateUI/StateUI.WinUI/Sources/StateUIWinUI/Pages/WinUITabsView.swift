// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A row of tabs: WinUI's `SelectorBar`, a tab the user selects handed on by its place.
@MainActor
final class WinUITabsView: WinUIView {
    /// What the row does when the user selects a tab.
    var onSelectionChanged: ((Int) -> Void)?

    /// The tabs shown, and the one selected among them.
    private(set) var tabs: [ShownChoice] = []
    private(set) var selected = -1

    init() {
        super.init { number in stateui_winui_tabs_make(number) }
    }

    /// Shows the tabs, the one at `selected` marked, as the program's write; written only where they differ.
    func show(_ tabs: [ShownChoice], selected: Int) {
        guard tabs != self.tabs || selected != self.selected else { return }

        self.tabs = tabs
        self.selected = selected
        ProgramWrite.perform {
            WinUIStrings.withChoices(tabs) { stateui_winui_tabs_set(handle, $0, $1, $2, $3, Int32(selected)) }
        }
    }

    override func chose(_ index: Int) {
        guard !ProgramWrite.isWriting else { return }
        selected = index
        onSelectionChanged?(index)
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
        stateui_winui_choices_let_go(handle)
    }
}
