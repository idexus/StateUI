// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Restores a window AppKit kept: its record, read from the text the window wrote, handed to the renderer.
@MainActor
final class AppKitWindowRestorer: NSObject, NSWindowRestoration {
    static let keptWindowKey = "StateUI.RestorationRecord"

    static func restoreWindow(
        withIdentifier identifier: NSUserInterfaceItemIdentifier,
        state: NSCoder,
        completionHandler: @escaping (NSWindow?, (any Error)?) -> Void
    ) {
        guard let text = state.decodeObject(of: NSString.self, forKey: keptWindowKey) as String?,
              let keptWindow = KeptWindow(text),
              keptWindow.identifier == identifier.rawValue,
              let window = AppKitRestorationBroker.shared.restore(keptWindow)
        else {
            completionHandler(nil, nil)
            return
        }

        completionHandler(window, nil)
    }
}
#endif
