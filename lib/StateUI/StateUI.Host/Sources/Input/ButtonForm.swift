// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The control a button is made as, the same on every host: the platform's button, or its link - a button opening a
/// menu by its click or its arrow being the platform's menu button, whatever kind it says.
/// Design: docs/design/views/controls.md#a-buttons-form
@_spi(Host) @MainActor public enum ButtonForm {
    /// The form a button made from `patch` takes: its kind where its menu makes no other control of it.
    public static func made(_ patch: HostPatch?) -> ButtonKind {
        let said = patch?.properties[ButtonContract.kind.token]?.enumeration.flatMap(ButtonKind.init(rawValue:))
        return form(said, opening: ButtonMenu.opening(made: patch))
    }

    /// The form `button` stands in.
    public static func of(_ button: MountedElement) -> ButtonKind {
        guard button.type == .button else { return .button }
        let said = button.value(ButtonContract.kind.token)?.enumeration.flatMap(ButtonKind.init(rawValue:))
        return form(said, opening: ButtonMenu.opening(of: button))
    }

    /// The form a button saying `kind` and opening its menu as `opening` says takes: a link where it says so and
    /// its click is its own, holding no menu or one a long press opens.
    public static func form(_ kind: ButtonKind?, opening: MenuOpening) -> ButtonKind {
        kind == .link && (opening == .none || opening == .longPress) ? .link : .button
    }

    /// Whether a button made from `patch` holds an address - by value, or from a state: what a host that makes
    /// another element for a button holding one asks as it makes it.
    public static func holdsAddress(made patch: HostPatch?) -> Bool {
        guard let patch, patch.type == .button else { return false }
        let address = ButtonContract.address.token
        if patch.properties[address] != nil { return true }
        guard case .replace(let attachments, _)? = patch.driven else { return false }
        return attachments[address] != nil
    }

    /// The address `button` opens as it is chosen: what it holds where that names its scheme (`HostAddress`); nil
    /// for a button holding none, or one opening nothing - an empty address among them.
    public static func address(of button: MountedElement) -> String? {
        guard button.type == .button else { return nil }
        return button.string(ButtonContract.address.token).flatMap { HostAddress.namesItsScheme($0) ? $0 : nil }
    }
}
