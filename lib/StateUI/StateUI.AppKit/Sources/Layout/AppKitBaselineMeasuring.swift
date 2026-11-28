// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view that answers where its first line of words rests, laid out `width` wide - a label, a stack - rather than
/// AppKit's own reading of a control.
/// Design: docs/design/host/layout.md#a-first-baseline
@MainActor
protocol AppKitBaselineMeasuring: AnyObject {
    func firstBaseline(width: CGFloat?) -> CGFloat?
}
#endif
