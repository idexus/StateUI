// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// How the items of a bar stand - its buttons, toggles and menus, and its search field. The Web's bars take every look; a
/// `Toolbar` among views on an iPhone and an iPad takes plain items and the system's shared glass.
///
///     SidebarView {
///         MenuPage()
///     } detail: {
///         DetailPage()
///     }
///     .showsSidebar($showsMenu)
///     .barItemLook(.rounded)
public enum BarItemLook: Int32, Sendable, CaseIterable {
    /// The platform's own. On the Web the bar at the top is plain; the one at a page's foot, and a toolbar in content, plain
    /// on a desktop and on glass on a touch screen.
    case automatic = 0

    /// Each item on a round glass of its own, a group of them sharing one.
    case glass = 1

    /// No background at rest, one under the pointer and behind a setting that is on.
    case plain = 2

    /// A flat rounded rectangle behind each item, a group of them sharing one.
    case rounded = 3
}

extension BarItemLook: HostRepresentable {}

extension BarItemLook: StateChoice {}
