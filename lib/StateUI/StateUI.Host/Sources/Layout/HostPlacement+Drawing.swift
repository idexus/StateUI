// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostPlacement {
    /// How opaque the run draws its child, 0 to 1.
    public var drawnOpacity: Double {
        min(max(opacity, 0), 1)
    }

    /// How opaque the shade over its child is drawn - a card's second layer - 0 to 1.
    public var drawnShade: Double {
        min(max(shade, 0), 1)
    }
}
