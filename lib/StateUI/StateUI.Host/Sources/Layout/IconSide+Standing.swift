// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension IconSide {
    /// The side of the words a picture stands on, never `.automatic`: `said`, or `natural` where the element leaves it to the
    /// place showing it.
    /// Design: docs/design/host/layout.md#a-buttons-picture-and-words
    @_spi(Host) public static func standing(_ said: IconSide?, natural: IconSide = .start) -> IconSide {
        guard let said, said != .automatic else { return natural }
        return said
    }

    /// Whether the picture stands before or after the words, in a line with them.
    @_spi(Host) public var isBeside: Bool {
        switch self {
        case .automatic, .start, .end: true
        case .top, .bottom: false
        }
    }

    /// Whether the picture comes before the words, in a line or over them.
    @_spi(Host) public var isFirst: Bool {
        switch self {
        case .automatic, .start, .top: true
        case .end, .bottom: false
        }
    }
}
