// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI

/// A sidebar view's native split: the window's sidebar button folds the sidebar away or opens it in AppKit's own
/// animation, and the split says where the sidebar is going as it sets out, and when the animation rests.
/// Design: docs/design/host/motion.md#a-sidebar-sliding
@MainActor
final class AppKitSidebarSplit: NSSplitViewController {
    /// What the split does as the sidebar sets out - opening where `true`, folding away where `false` - and, told
    /// nil, as AppKit's animation rests.
    var folding: ((Bool?) -> Void)?

    /// How long the sidebar folds and opens, in milliseconds, and the law it does so by, which the boxes of the detail
    /// beside it travel by too.
    static let foldTime: Int64 = 250
    static let foldMotion = MotionLaw.eased(.milliseconds(foldTime), curve: .sineInOut)

    /// Folds the sidebar away or opens it by AppKit's animator, as the system's button does, in a group of its own
    /// whose end it hears either way: the system's own toggle in such a group ends nothing it is told of.
    override func toggleSidebar(_ sender: Any?) {
        guard let sidebar = splitViewItems.first else { return super.toggleSidebar(sender) }
        let opens = sidebar.isCollapsed
        folding?(opens)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Double(Self.foldTime) / 1_000
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            sidebar.animator().isCollapsed = !opens
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated { self?.folding?(nil) }
        }
    }
}
#endif
