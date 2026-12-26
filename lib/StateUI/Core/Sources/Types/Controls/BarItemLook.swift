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
    /// The platform's own: on the Web, `.plain`.
    case automatic = 0

    /// Each item on a round glass of its own, a group of them sharing one.
    case glass = 1

    /// No background at rest, one under the pointer.
    case plain = 2

    /// A flat rounded rectangle behind each item, a group of them sharing one.
    case rounded = 3
}

extension BarItemLook: HostRepresentable {}

extension BarItemLook: StateChoice {}
