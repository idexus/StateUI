// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A toolbar standing in content, the same on every host: what it shows, by the rules a page's bar is shown by.
/// Design: docs/design/host/pages.md#a-toolbar-standing-in-content
extension MountedElement {
    /// What this toolbar shows: its own groups, each at its position in reading order, the ones behind the overflow
    /// its sections - nothing for any other element.
    public var toolbarActions: ChromeActions {
        guard type == .toolbar else { return ChromeActions() }
        let groups = children.filter { $0.type == .toolbarGroup }.map {
            ChromeActions.Declared($0, depth: 0, declarersPane: .detail)
        }
        return ChromeActions(groups, pane: nil, sidebarShown: true, holdsSearch: true)
    }

    /// Whether this is a toolbar holding nothing to show. It then stands not shown, as a page's foot holding none
    /// stands nowhere: the one rule that shows any view hides it, so its layout gives it neither room nor spacing -
    /// and nothing of a host's own writes its view's showing from what its bar holds.
    public var holdsNothingToShow: Bool {
        type == .toolbar && toolbarActions.holdsNothing
    }

    /// A render changed what this toolbar holds: it shows its bar again, is shown or hidden as it now holds
    /// anything (`standsShown`), and the layout placing it places its children and measures again - what stood
    /// beside a toolbar emptied closes up, as beside any view hidden.
    public func showAgainWhatItHolds() {
        native?.arrangeChildren()
        native?.presentFrame([.isVisible])
        native?.invalidateMeasurements()
        layoutParent?.native?.arrangeChildren()
    }
}
