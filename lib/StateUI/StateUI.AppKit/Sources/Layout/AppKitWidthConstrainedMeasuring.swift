// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Native StateUI containers measure their descendants against the width the
/// parent actually offers. AppKit's unconstrained `fittingSize` cannot carry
/// that proposal through frame-based containers, so wrapped native text would
/// otherwise grow only after its ancestors had already chosen their heights.
@MainActor
protocol AppKitWidthConstrainedMeasuring: AnyObject {
    func fittingContentSize(width: CGFloat?) -> NSSize
    func fittingContentSize(width: CGFloat?, height: CGFloat?) -> NSSize
}

extension AppKitWidthConstrainedMeasuring {
    func fittingContentSize(width: CGFloat?, height: CGFloat?) -> NSSize {
        fittingContentSize(width: width)
    }
}
#endif
