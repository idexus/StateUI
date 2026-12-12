// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A sidebar view's native split: the window's sidebar button folds the sidebar away or opens it in AppKit's own
/// animation, and the split says where the sidebar is going as it sets out, and when the animation rests.
/// Design: docs/design/host/motion.md#a-sidebar-sliding
@MainActor
final class AppKitSidebarSplit: NSSplitViewController {
    /// What the split does as the sidebar sets out - opening where `true`, folding away where `false` - and, told
    /// nil, as AppKit's animation rests.
    var folding: ((Bool?) -> Void)?

    override func toggleSidebar(_ sender: Any?) {
        folding?(splitViewItems.first?.isCollapsed ?? false)
        NSAnimationContext.runAnimationGroup { _ in
            super.toggleSidebar(sender)
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated { self?.folding?(nil) }
        }
    }
}
#endif
