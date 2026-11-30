// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

/// The tabs a window shows beneath its toolbar for the tabbed view it serves.
@MainActor
struct AppKitWindowTabs {
    let titles: [String]
    let images: [NSImage?]
    let selected: Int
    let select: (Int) -> Void

    /// Whether two show the same tabs. The selection is written on the
    /// standing control.
    func draws(like other: AppKitWindowTabs) -> Bool {
        titles == other.titles
            && images.count == other.images.count
            && zip(images, other.images).allSatisfy { $0 === $1 }
    }
}

/// Where a window's tabs stand, and what they are.
@MainActor
struct AppKitTabsPlacement {
    let tabs: AppKitWindowTabs

    /// The sidebar view whose detail the tabbed view stands in, if any: the tabs
    /// stand across that column; with none, beneath the title bar.
    weak var split: AppKitSidebarView?
}

/// A window's tabs as a Mac draws them beneath its toolbar: one row - across
/// the sidebar view detail the tabbed view stands in, where it stands in one,
/// as that column's own accessory; otherwise the title bar's bottom
/// accessory, which AppKit lays beside a full-height sidebar. A native
/// select-one segmented control whose tabs share the width equally, each
/// tab's glyph beside its title and the selected tab a pill - a capsule on
/// macOS 26 and later, the platform's own shape there. The row is as tall as
/// its tabs, and where the system has a soft scroll edge the page shows
/// beneath it.
@MainActor
final class AppKitTabsView: NSView {
    /// The room between the tabs and the row's edges across a sidebar view
    /// column, which AppKit pads itself.
    static let columnInsets = NSEdgeInsets()

    /// The same beneath the title bar, where the row keeps its own margins.
    static let titleBarInsets = NSEdgeInsets(top: 0, left: 8, bottom: 6, right: 8)

    /// The margins of the place the row stands in.
    var insets = AppKitTabsView.columnInsets {
        didSet {
            frame.size.height = rowHeight
            invalidateIntrinsicContentSize()
            needsLayout = true
        }
    }

    private let control = NSSegmentedControl()
    private var tabs: AppKitWindowTabs?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        control.trackingMode = .selectOne
        control.segmentDistribution = .fillEqually
        control.borderShape = .capsule
        control.target = self
        control.action = #selector(chose(_:))
        addSubview(control)
        frame.size.height = rowHeight
        autoresizingMask = [.width]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitTabsView is created in code")
    }

    /// Shows exactly these tabs. The segments are written when they draw
    /// differently; the selection is written on the standing control.
    func apply(_ next: AppKitWindowTabs) {
        let drawsAlike = tabs.map { next.draws(like: $0) } ?? false
        tabs = next

        if !drawsAlike {
            control.segmentCount = next.titles.count
            for index in next.titles.indices {
                control.setLabel(next.titles[index], forSegment: index)
                control.setImage(next.images[index].map { $0.glyph(tinted: true) }, forSegment: index)
            }
        }

        control.selectedSegment = next.selected

        // As tall as its tabs, which it knows only once it has them.
        if frame.height != rowHeight {
            frame.size.height = rowHeight
            invalidateIntrinsicContentSize()
        }
        needsLayout = true
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: rowHeight)
    }

    override func layout() {
        super.layout()
        control.frame = NSRect(
            x: insets.left,
            y: insets.bottom,
            width: max(0, bounds.width - insets.left - insets.right),
            height: control.fittingSize.height)
    }

    private var rowHeight: CGFloat {
        insets.top + control.fittingSize.height + insets.bottom
    }

    /// The user selected a tab.
    @objc private func chose(_ sender: NSSegmentedControl) {
        tabs?.select(sender.selectedSegment)
    }

    var controlForTesting: NSSegmentedControl { control }

    func chooseForTesting(_ index: Int) {
        control.selectedSegment = index
        chose(control)
    }
}
#endif
