// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Hands each window AppKit restores to the renderer that stands - the system restores before the application
/// finishes launching, through a class.
/// Design: docs/design/platforms/appkit/runtime.md#restored-windows
@MainActor
final class AppKitRestorationBroker {
    static let shared = AppKitRestorationBroker()
    weak var host: AppKitRuntime?

    private init() {}

    func restore(_ keptWindow: KeptWindow) -> NSWindow? {
        host?.acceptRestoredWindow(keptWindow)
    }
}
#endif
