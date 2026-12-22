// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// The search on a head standing it as a box of its own - the window's title bar, a sheet's head - or as the magnifier it
/// always collapses into, a command among the head's until it is opened (`BarSearchFold`).
/// Design: docs/design/platforms/winui/pages.md#the-bars-search
@MainActor
final class WinUIHeadSearch: SearchHolding {
    /// The head it stands on, and what stands a box there, none for nil.
    private unowned let head: WinUIView
    private let put: (StateUIObjectRef?) -> Void

    /// Has the head show itself again, as the search opens or folds.
    var showsAgain: () -> Void = {}

    /// The search the head holds, and the box standing on it; nil for none. Held until the head is shown again: one let go
    /// before would leave its box standing.
    private var search: WinUISearchFieldView?
    private var standing: WinUISearchFieldView?

    private var collapses = false
    private var fold = BarSearchFold()

    init(on head: WinUIView, put: @escaping (StateUIObjectRef?) -> Void) {
        (self.head, self.put) = (head, put)
    }

    /// Takes `next` as the head's search, always collapsing where it `collapses`; none for nil.
    func take(_ next: WinUISearchFieldView?, collapses: Bool) {
        self.collapses = collapses
        guard next !== search else { return }
        search?.leaves(self)
        search?.leavesItsBar()
        next?.stands(on: self)
        search = next
        fold = BarSearchFold()
        next?.standsOnABar { [weak self] letsKeyboardGo in
            guard let self, self.collapses, let search else { return }
            if letsKeyboardGo || !stateui_winui_focused(search.handle) { fold.letKeyboardGo(holding: search.text) }
            showsAgain()
        }
    }

    /// Whether it stands as its magnifier.
    var isFolded: Bool {
        guard collapses, let search else { return false }
        return fold.standing(room: 0, least: 0, holdingWords: !search.text.isEmpty, collapses: true) == .folded
    }

    /// Stands its box on the head, unless it is folded.
    func stand() {
        let next = isFolded ? nil : search
        if next !== standing { put(next?.handle) }
        standing = next
    }

    /// The magnifier it folds into, a command of the head's as any.
    var magnifier: WinUIToolbarAction {
        .search(isEnabled: search?.takesInput != false) { [weak self] in
            guard let self, let search else { return }
            fold.open()
            showsAgain()
            // A box just stood is in no window until WinUI lays the head out, and refuses the keyboard till then.
            stateui_winui_update_layout(head.handle)
            _ = stateui_winui_focus(search.handle, true)
        }
    }

    /// Lets its field go as another bar takes the search, holding none.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        search?.leavesItsBar()
        if standing != nil { put(nil) }
        (search, standing, fold) = (nil, nil, BarSearchFold())
    }

    /// The head left: its search is another bar's to take.
    func release() {
        search?.leaves(self)
        search?.leavesItsBar()
        (search, standing) = (nil, nil)
    }
}
