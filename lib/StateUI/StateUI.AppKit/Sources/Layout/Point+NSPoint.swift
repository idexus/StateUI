// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension Point {
    /// A native point as StateUI's.
    init(_ point: NSPoint) {
        self.init(x: Double(point.x), y: Double(point.y))
    }
}
#endif
