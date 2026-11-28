// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension Size {
    /// A native size as the layout arithmetic's.
    init(_ size: NSSize) {
        self.init(width: Double(size.width), height: Double(size.height))
    }
}
#endif
