// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A view of the host's that answers its children to assistive technology through `AppKitHiddenContents`, so that
/// contents left out are met again once brought back. Its class overrides `accessibilityChildren()` with
/// `AppKitHiddenContents.children(of:)`.
/// Design: docs/design/platforms/appkit/views.md#contents-left-out-of-a-readers-way
@MainActor
protocol AppKitHidingContents: NSView {}

/// The views whose element leaves what they hold out of assistive technology's way, held weakly.
@MainActor
enum AppKitHiddenContents {
    private static let views = NSHashTable<NSView>.weakObjects()

    /// Leaves out, or brings back, what `view` holds.
    static func set(_ view: NSView, hidden: Bool) {
        guard hidden != views.contains(view) else { return }
        if hidden { views.add(view) } else { views.remove(view) }
        NSAccessibility.post(element: view, notification: .layoutChanged)
    }

    /// The children assistive technology meets under `view`: none while it leaves them out, else its own.
    static func children(of view: NSView, _ own: () -> [Any]?) -> [Any]? {
        views.contains(view) ? [] : own()
    }
}
#endif
