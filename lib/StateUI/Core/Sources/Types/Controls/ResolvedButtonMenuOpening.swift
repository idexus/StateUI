// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// How a button's menu opens, which a toolkit makes a control of its own of: no menu; the button's click; an arrow
/// of its own beside the button's click; a long press, the click the button's own.
/// Design: docs/design/views/controls.md#a-buttons-menu
@_spi(Host) public enum ResolvedButtonMenuOpening: Int32, Sendable, Equatable, CaseIterable {
    /// A button holding no menu.
    case none = 0
    /// A split button: its click its own, an arrow of its own opening the menu.
    case arrow = 1
    /// The button's click is its own; a long press opens the menu.
    case longPress = 2
    /// The button's click opens its menu - what a `Menu` is.
    case click = 3

    /// How the menu of a button holding one or not opens, as `written` says - an arrow of its own when unsaid.
    public init(holdsMenu: Bool, written: MemberValue?) {
        guard holdsMenu else {
            self = .none
            return
        }
        self = written.flatMap(Self.init(memberValue:)).flatMap { $0 == .none ? nil : $0 } ?? .arrow
    }
}

extension ResolvedButtonMenuOpening: HostRepresentable {}
