// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// The appearance of a bar’s buttons. Web bars offer every style. An inline UIKit toolbar
/// offers plain buttons and native shared glass.
///
///     SidebarView {
///         MenuPage()
///     } detail: {
///         DetailPage()
///     }
///     .showsSidebar($showsMenu)
///     .barButtonStyle(.rounded)
public enum BarButtonStyle: Int32, Sendable, CaseIterable {
    /// The platform's own: on the Web, `.plain`.
    case automatic = 0

    /// Each button on a round glass of its own, a group of them sharing one.
    case glass = 1

    /// No background at rest, one under the pointer.
    case plain = 2

    /// A flat rounded rectangle behind each button, a group of them sharing
    /// one.
    case rounded = 3
}

extension BarButtonStyle: HostRepresentable {}

extension BarButtonStyle: StateChoice {}
