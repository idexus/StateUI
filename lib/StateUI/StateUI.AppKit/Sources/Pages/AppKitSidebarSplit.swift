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

    /// Folds the sidebar away or opens it by AppKit's animator, as the system's button does, in a group of its own
    /// whose end it hears either way: the system's own toggle in such a group ends nothing it is told of.
    override func toggleSidebar(_ sender: Any?) {
        guard let sidebar = splitViewItems.first else { return super.toggleSidebar(sender) }
        let opens = sidebar.isCollapsed
        folding?(opens)
        NSAnimationContext.runAnimationGroup { _ in
            sidebar.animator().isCollapsed = !opens
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated { self?.folding?(nil) }
        }
    }
}
#endif
