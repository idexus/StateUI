// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a toolbar button and a menu entry that act share: `onClicked`, what
/// choosing one does, from `ClickElement`, and how the platform marks one that destroys something.
/// An application writes them as a `Button`, its action in its initializer and its role a button's:
///
///     Button("Delete") { delete() }
///         .role(.destructive)
public protocol ActionElement: AutomationElement, ClickElement {}

extension ActionElement {
    /// What choosing it does beyond its words, a button's role: `.destructive` is drawn as an action that destroys
    /// something. It marks the command alone: a confirmation is still the handler's to put up. A window's roles, `.primary` and
    /// `.cancel`, are a button's on a page: here they are left out, and said.
    public func role(_ role: ButtonRole) -> Modified {
        switch role {
        case .normal: return setValue(ActionElementContract.role, .normal)
        case .destructive: return setValue(ActionElementContract.role, .destructive)
        case .primary, .cancel:
            complain(ActionElementContract.aWindowsRole, code: .unsupportedContext)
            return modified { _ in }
        }
    }
}

extension ActionElementContract {
    /// What is said of a command given a role a window's button alone has.
    static let aWindowsRole = "A command in a menu or on a bar is .normal or .destructive: .primary and .cancel are a role of "
        + "a button on a page, and were left out"
}
