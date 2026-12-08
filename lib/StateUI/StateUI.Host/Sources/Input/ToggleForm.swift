// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The control a toggle is made as, the same on every host: a switch, a check box or a button that stays pressed
/// while it is on - never the automatic form, which is the host's switch or box (a toolbar's button the core writes).
/// Design: docs/design/views/controls.md#a-toggles-form
@_spi(Host) public enum ToggleForm: Sendable, CaseIterable {
    /// A switch that slides.
    case `switch`

    /// A box that is ticked.
    case checkbox

    /// A button that stays pressed while it is on.
    case button

    /// The form a toggle made from `patch` takes: the one its kind says, or `platform` - the host's own for an
    /// on/off setting - where it says the automatic one, or none.
    public init(made patch: HostPatch?, platform: ToggleForm) {
        switch patch?.properties[ToggleContract.kind.token]?.enumeration.flatMap(ToggleKind.init(rawValue:)) {
        case .switch?: self = .switch
        case .checkbox?: self = .checkbox
        case .button?: self = .button
        case .automatic?, nil: self = platform
        }
    }

    /// The kind a toggle of this form is: what a driver reads of it.
    public var kind: ToggleKind {
        switch self {
        case .switch: .switch
        case .checkbox: .checkbox
        case .button: .button
        }
    }
}
