// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// AppKit's presentation of a sidebar view: the sidebar page in a native
/// sidebar, the detail page beside it.
///
/// The sidebar view spans the whole window, under the title bar and toolbar, so
/// the sidebar runs the window's full height as a Mac sidebar does; each pane
/// keeps its page out of the part the title bar covers. The window's toolbar
/// carries the system sidebar toggle and a separator that tracks the divider.
/// Whether the sidebar shows is StateUI's binding. The host's one adaptation
/// is that a window wide enough for both panes opens with it shown; after
/// that, the user and the application decide.
@MainActor
final class AppKitSidebarView: AppKitPanelView {
    var onPresentationChanged: ((Bool) -> Void)?

    /// What the window does as the shown sidebar takes another width: its bar's part over it fits itself again.
    var onSidebarResized: (() -> Void)?

    /// The shown sidebar's width as last laid out.
    private var sidebarWidth: CGFloat = 0

    /// The native sidebar view controller the window's toolbar toggles.
    let splitController = AppKitSidebarSplit()

    /// The width at which a window opens with both panes shown.
    private static let sidebarRoom: Double = 720

    /// How far macOS's floating sidebar stands from the window's edges: the room the platform leaves around a
    /// floating panel, which the host states as it starts.
    /// Design: docs/design/platforms/appkit/views.md#the-room-around-a-floating-panel
    static let floatingInset: Double = 8

    private let sidebarController = NSViewController()
    private let detailController = NSViewController()
    private let sidebarSurface = AppKitPaneView()
    private let detailSurface = AppKitPaneView()
    private lazy var sidebarItem = NSSplitViewItem(
        sidebarWithViewController: sidebarController)
    private lazy var detailItem = NSSplitViewItem(
        viewController: detailController)
    private var lastEffectivePresentation = false
    private var adaptation = SidebarAdaptation()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        sidebarController.view = sidebarSurface
        detailController.view = detailSurface
        // A sidebar's toolbar wears macOS's own soft edge; the detail's none, which the pane draws.
        sidebarSurface.macOSDrawsItsEdge = true
        sidebarItem.canCollapse = true
        sidebarItem.allowsFullHeightLayout = true
        sidebarItem.minimumThickness = 260
        sidebarItem.maximumThickness = 340
        // A pane takes the width the split gives it: its content's natural width is no floor under the divider.
        // Design: docs/design/platforms/appkit/views.md#a-sidebars-material
        for pane in [sidebarSurface, detailSurface] {
            pane.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        }
        splitController.addSplitViewItem(sidebarItem)
        splitController.addSplitViewItem(detailItem)
        splitController.folding = { [weak self] opens in self?.fold(opens) }
        detailSurface.laysOut = { [weak self] width in self?.paneLaysOut(width) }
        splitController.splitView.isVertical = true
        splitController.splitView.dividerStyle = .thin
        splitController.splitView.translatesAutoresizingMaskIntoConstraints = true
        splitController.splitView.autoresizingMask = [.width, .height]
        splitController.view.translatesAutoresizingMaskIntoConstraints = true
        addSubview(splitController.view)

        ProgramWrite.perform {
            sidebarItem.isCollapsed = true
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sidebarViewResized(_:)),
            name: NSSplitView.didResizeSubviewsNotification,
            object: splitController.splitView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSidebarView is created in code")
    }

    override var isFlipped: Bool { true }

    /// Shows a row across the top of the detail - the tabs of a tabbed view
    /// standing in it - as the detail item's own accessory, or takes it away.
    func setDetailRow(_ row: NSView?) {
        let standing = detailItem.topAlignedAccessoryViewControllers.first?.view
        guard standing !== row else { return }

        if !detailItem.topAlignedAccessoryViewControllers.isEmpty {
            detailItem.removeTopAlignedAccessoryViewController(at: 0)
        }
        if let row {
            let accessory = NSSplitViewItemAccessoryViewController()
            accessory.view = row
            // The row stands over the page rather than on a band of its own:
            // a soft edge lets the page show beneath the tabs.
            accessory.preferredScrollEdgeEffectStyle = .soft
            detailItem.addTopAlignedAccessoryViewController(accessory)
        }

        // The row changes the detail's safe area, which lays nothing out: once
        // AppKit has placed the row, the detail lays its page out again in it.
        splitController.splitView.layoutSubtreeIfNeeded()
        detailSurface.needsLayout = true
    }

    /// Paints the part of the detail the window's bars cover with the brush
    /// written for them, or leaves it to the system's material.
    func setDetailBarBrush(_ brush: AppKitBrush) {
        detailSurface.barBrush = brush
    }

    /// Stands the sidebar on the material its sidebar view says for it beside the detail; nil for the system's
    /// sidebar.
    /// Design: docs/design/host/pages.md#a-sidebars-material
    func setSidebarGround(_ background: MemberValue?) {
        sidebarSurface.showGround(background)
    }

    var sidebarGroundForTesting: AppKitBox { sidebarSurface.ground }
    var sidebarLayerColorForTesting: CGColor? { sidebarSurface.layer?.backgroundColor }

    var detailBarBrushForTesting: AppKitBrush { detailSurface.barBrush }
    var detailSurfaceForTesting: AppKitPaneView { detailSurface }
    var sidebarBarBrushForTesting: AppKitBrush { sidebarSurface.barBrush }

    var detailRowForTesting: NSView? {
        detailItem.topAlignedAccessoryViewControllers.first?.view
    }

    var detailRowAccessoryForTesting: NSSplitViewItemAccessoryViewController? {
        detailItem.topAlignedAccessoryViewControllers.first
    }

    /// The columns' arrangements, whose visible pages say which edges each pane's content runs under.
    func setColumns(sidebar: MountedElement?, detail: MountedElement?) {
        sidebarSurface.column = sidebar
        detailSurface.column = detail
    }

    /// A column's page changed - pushed, popped, its edges said anew: each pane lays its column again.
    func columnsChanged() {
        sidebarSurface.showBottomView()
        detailSurface.showBottomView()
    }

    func setItems(_ items: [AppKitLayoutChild]) {
        let sidebar = items.first
        let detail = items.count > 1 ? items[1] : nil

        // THE PANES IT HAS: a patch on its way to a page applies this view
        // again, and that asks nothing of it.
        guard !AppKitLayoutChild.sameArrangement(sidebarSurface.item, sidebar)
            || !AppKitLayoutChild.sameArrangement(detailSurface.item, detail)
        else { return }

        sidebarSurface.setItem(sidebar)
        detailSurface.setItem(detail)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    /// Applies Swift's value without echoing it back as a user's change.
    func apply(presented: Bool) {
        setSidebarPresented(presented, reporting: false)
    }

    override var intrinsicContentSize: NSSize {
        let sidebar = sidebarSurface.intrinsicContentSize
        let detail = detailSurface.intrinsicContentSize
        let divider = splitController.splitView.dividerThickness
        return NSSize(
            width: max(detail.width, sidebar.width + divider + detail.width),
            height: max(sidebar.height, detail.height))
    }

    override func layout() {
        super.layout()
        splitController.view.frame = bounds
        adaptToFirstRoom()
        splitController.view.layoutSubtreeIfNeeded()

        // A detached NSSplitViewController has no parent view controller to
        // constrain its sidebar view. AppKit otherwise keeps the panes at their
        // fitting height, allowing a tall document to escape above this host
        // surface. The native sidebar view owns pane layout within these bounds.
        splitController.splitView.frame = splitController.view.bounds
        splitController.splitView.needsLayout = true
        splitController.splitView.layoutSubtreeIfNeeded()
        if !folds {
            detailRoom.stood(
                Double(detailSurface.bounds.width), in: Double(splitController.splitView.bounds.width),
                shown: !sidebarItem.isCollapsed)
        }
    }

    /// The host's one adaptation: a window wide enough for both panes opens
    /// with its sidebar shown, and reports it to the binding.
    private func adaptToFirstRoom() {
        guard adaptation.room(Double(bounds.width), breakpoint: Self.sidebarRoom, shown: isEffectivelyPresented)
        else { return }

        setSidebarPresented(true, reporting: true)
    }

    private func setSidebarPresented(_ presented: Bool, reporting: Bool) {
        let previous = !sidebarItem.isCollapsed
        guard previous != presented else {
            lastEffectivePresentation = presented
            return
        }

        ProgramWrite.perform {
            sidebarItem.isCollapsed = !presented
        }
        lastEffectivePresentation = presented

        if reporting {
            onPresentationChanged?(presented)
        }
    }

    @objc private func sidebarViewResized(_ notification: Notification) {
        guard !ProgramWrite.isWriting else { return }
        let width = splitController.splitView.subviews.first?.frame.width ?? 0
        if !sidebarItem.isCollapsed, width != sidebarWidth {
            sidebarWidth = width
            onSidebarResized?()
        }
        let presented = !sidebarItem.isCollapsed
        guard presented != lastEffectivePresentation else { return }

        lastEffectivePresentation = presented
        onPresentationChanged?(presented)
    }

    /// As the window's button sets the sidebar out, binds the texts of the detail's visible page while every box
    /// follows the divider live: their boxes grow from the ones they stand in to the ones they will rest in - the
    /// page's content laid out once in the width it will have, the pane's as it rests: the whole split's or the width
    /// it last stood at beside the sidebar - their words laid out there from the start; as AppKit's animation rests,
    /// told nil, lets them go. Design: docs/design/host/motion.md#a-sidebar-sliding
    private func fold(_ opens: Bool?) {
        guard let column = detailSurface.column, let content = column.visiblePage?.arrangedChildren.first,
              let element = content.native as? AppKitElement,
              let layouts = element.host?.runtime.travelingLayouts else { return }
        folds = opens != nil
        guard let opens else {
            folding = nil
            return layouts.letWordsGo()
        }
        let split = splitController.splitView
        let besideColumn = opens ? Double(sidebarWidth + split.dividerThickness) : 0
        let pane = detailRoom.width(in: Double(split.bounds.width), shown: opens, column: besideColumn)
        let room = element.placedFrame
        let standing = Double(detailSurface.bounds.width)
        folding = (from: standing, to: pane, layouts: layouts)
        layouts.bindWords(under: column) {
            element.travels(to: Rect(x: 0, y: 0, width: room.width + pane - standing, height: room.height))
            detailSurface.layoutSubtreeIfNeeded()
            element.travels(to: nil)
        }
    }

    /// The detail's pane's width as the fold set out and as it rests, while the window's button folds the sidebar.
    private var folding: (from: Double, to: Double, layouts: TravelingLayouts)?

    /// Says how far the fold has come as the pane is laid out `width` wide on its way.
    private func paneLaysOut(_ width: Double) {
        guard let folding else { return }
        let span = folding.to - folding.from
        folding.layouts.roomProgress = abs(span) < 0.5 ? 1 : (width - folding.from) / span
    }

    /// Where the detail's pane rests, shown or folded, in the split as it stands.
    private var detailRoom = DetailRoom()

    /// Whether the window's button folds the sidebar or opens it now.
    private var folds = false

    var isEffectivelyPresented: Bool { !sidebarItem.isCollapsed }
    var isEffectivelyPresentedForTesting: Bool { isEffectivelyPresented }
    var foldsForTesting: Bool { folds }

    /// Whether the sidebar's pane lies over the detail's: their frames in the sidebar view meet.
    var sidebarOverlaysForTesting: Bool {
        let split = splitController.splitView
        return sidebarSurface.convert(sidebarSurface.bounds, to: split)
            .intersects(detailSurface.convert(detailSurface.bounds, to: split))
    }
    var sidebarWidthForTesting: CGFloat {
        splitController.splitView.subviews.first?.frame.width ?? 0
    }

    /// What the user's sidebar toggle leaves behind, without its animation.
    func toggleForTesting() {
        sidebarItem.isCollapsed.toggle()
    }
}

#endif
