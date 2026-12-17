// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIApple

/// A WebView on AppKit: the web view Apple's hosts share, its page left out of a screen reader's way and brought
/// back as its element says.
/// Design: docs/design/platforms/apple/web.md#a-web-view
@MainActor
final class AppKitWebView: WebKitView, AppKitHidingContents {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
}
#endif
