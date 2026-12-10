// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The room a toolbar standing in content asks of the layout holding it, the same on every host.
/// Design: docs/design/host/pages.md#a-toolbar-standing-in-content
@_spi(Host) public enum ToolbarRoom {
    /// The size a toolbar asks: the width it is offered - what its items ask, `natural`, where none is - by its
    /// bar's own height. One holding nothing is asked nothing: it stands not shown (`holdsNothingToShow`).
    public static func size(offered width: Double?, natural: Size) -> Size {
        Size(width: width ?? natural.width, height: natural.height)
    }
}
