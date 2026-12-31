// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension NSSize {
    /// The layout arithmetic's size as a native one.
    init(_ size: Size) {
        self.init(width: size.width, height: size.height)
    }
}
#endif
