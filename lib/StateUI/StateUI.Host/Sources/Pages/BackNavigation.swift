// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A way back a window offers the user, the same on every host: a stack's top page going, or the top sheet.
/// Design: docs/design/host/pages.md#the-way-back
@_spi(Host) public enum BackNavigation {
    /// The top page of the stack goes.
    case pop(MountedElement)

    /// These sheets' pages go, the top first: each sheet's state is told it closed.
    case dismissSheets([MountedElement])
}
