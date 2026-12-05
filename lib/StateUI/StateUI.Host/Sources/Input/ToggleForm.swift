// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The control a toggle is made as, the same on every host: a switch or a check box - never the automatic form,
/// which is one of the two on each host.
/// Design: docs/design/views/controls.md#a-toggles-form
@_spi(Host) public enum ToggleForm: Sendable, CaseIterable {
    /// A switch that slides.
    case `switch`

    /// A box that is ticked.
    case checkbox

    /// The form a toggle made from `patch` takes: the one its kind says, or `platform` - the host's own for an
    /// on/off setting - where it says the automatic one, or none.
    public init(made patch: HostPatch?, platform: ToggleForm) {
        switch patch?.properties[ToggleContract.kind.token]?.enumeration.flatMap(ToggleKind.init(rawValue:)) {
        case .switch?: self = .switch
        case .checkbox?: self = .checkbox
        case .automatic?, nil: self = platform
        }
    }

    /// The kind a toggle of this form is: what a driver reads of it.
    public var kind: ToggleKind {
        switch self {
        case .switch: .switch
        case .checkbox: .checkbox
        }
    }
}
