// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How a bar's search stands on a bar its host lays out itself, the same on every such host: a field while it fits
/// beside every group, unless it always collapses (`SearchCollapse.always`); else folded into its button before any
/// group leaves for the bar's More - the search never stands behind More - and the groups standing beside the button
/// as `BarFit` stands them. Folded, its button opens the field across the bar until the field lets the keyboard go
/// holding no words; a search holding words stands opened, so no page is narrowed by words nobody sees - and one the
/// user is typing into is opened as its button opens it, so its last letter taken off leaves it standing.
/// Design: docs/design/host/pages.md#a-search-with-no-room
@_spi(Host) public struct BarSearchFold: Equatable, Sendable {
    /// How the search stands.
    public enum Standing: Sendable, Equatable {
        /// A field among the bar's actions.
        case field
        /// Its button, the field out of sight.
        case folded
        /// Folded, its field opened across the bar's end by the user.
        case opened
    }

    /// Whether the user opened the folded search.
    public private(set) var isOpened = false

    /// A search standing as a field.
    public init() {}

    /// How the bar of `groups` stands with its search - holding words or not - where `fits` says whether a standing
    /// fits, the search a field in it or its button: every group beside the field, else every group `BarFit` keeps
    /// beside the button, the title standing at `position`. Room enough for the field forgets that the user opened it;
    /// a search that always `collapses` is never tried as a field. `isEdited` is whether its field has the keyboard.
    public mutating func standing(
        groups: Int, title position: TitlePosition = .automatic, holdingWords: Bool = false, isEdited: Bool,
        collapses: Bool = false, fits: (BarFit.Standing, Bool) -> Bool
    ) -> (bar: BarFit.Standing, search: Standing) {
        let all = BarFit.Standing(groups: groups, title: position == .start ? .between : .centered)
        if !collapses, fits(all, true) {
            isOpened = false
            return (all, .field)
        }
        if isEdited { isOpened = true }
        let bar = BarFit.standing(groups: groups, title: position) { fits($0, false) }
        return (bar, isOpened || holdingWords ? .opened : .folded)
    }

    /// How the search stands on a bar whose items take no menu of their own, `least` the narrowest its field stands in
    /// the `room` the others leave.
    public mutating func standing(
        room: Double, least: Double, holdingWords: Bool = false, isEdited: Bool, collapses: Bool = false
    ) -> Standing {
        standing(groups: 0, holdingWords: holdingWords, isEdited: isEdited, collapses: collapses) { _, asField in
            !asField || room >= least
        }.search
    }

    /// The user pressed the folded search's button.
    public mutating func open() {
        isOpened = true
    }

    /// The field let the keyboard go holding `words`: it folds again where it holds none.
    public mutating func letKeyboardGo(holding words: String) {
        if words.isEmpty { isOpened = false }
    }
}

extension MountedElement {
    /// Whether this bar's search always stands as its magnifier (`SearchField.collapses(_:)`).
    public var alwaysCollapses: Bool {
        value(ToolbarSearchFieldContract.collapses.token).flatMap(SearchCollapse.init(memberValue:)) == .always
    }
}
