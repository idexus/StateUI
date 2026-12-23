// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// Children placed: the layout item each child gives its parent.
extension GTKElement {
    /// The view lays out, and its control writes, in the element's direction.
    func directionChanged() {
        view?.setDirection(element.layoutDirection == .rightToLeft ? GTK_TEXT_DIR_RTL : GTK_TEXT_DIR_LTR)
    }

    var travelingLayout: GTKTravelingLayout? {
        (view as? GTKSplitView)?.panes ?? view as? GTKTravelingLayout
    }

    var travelingPlaces: TravelingPlaces? { travelingLayout?.places }

    func orderChildren() {
        travelingLayout?.orderChildren()
    }

    func layOutAgain() {
        if let view = frame ?? view { gtk_widget_queue_allocate(view.widget) }
    }

    func showBarEdges(_ edges: [RoomSide: BarEdge]) {
        // Tabs share one frame: a page out of sight writes no edge of the page the frame shows.
        guard let page = view as? GTKPageView, let bars = page.bars, bars.chrome.page === page else { return }
        bars.show(edges)
    }

    func showGround(_ ground: InsetGround?) {
        (view as? GTKZStackView)?.insetGround = ground.map(GTKInsetGround.init)
    }

    /// Hands a layout its children's items, in order - a page's slots furnish its header bar and stand in none of
    /// its room - and a label the runs of its spans.
    func arrangeChildren() {
        if frame != nil { _ = standingView }
        if let items = view as? GTKItemsView { return items.childrenChanged() }
        if let label = view as? GTKTextView {
            return arrangeRuns(of: label)
        }
        if let holder = (view as? GTKButtonView)?.contentLayout ?? (view as? GTKToggleView)?.contentLayout {
            holder.direction = element.layoutDirection
            _ = holder.setItems(element.controlContent.flatMap(\.gtk.layoutItem).map { [$0] } ?? [])
            return
        }
        // A toolbar standing in content shows its own groups, by a bar's rules.
        if let toolbar = view as? GTKToolbarView { return toolbar.show(GTKBottomToolbarActions(element.toolbarActions)) }
        let arranged = element.arrangedChildren.map(\.gtk)
        (view as? GTKNavigationStackView)?.titles = arranged.map { $0.element.visiblePage?.value(PageElementContract.title.token)?.string ?? "" }
        (view as? GTKSidebarView)?.framedPanes = arranged.map { Self.framedTypes.contains($0.type) }
        let layout = view as? GTKLayoutView
        layout?.direction = element.layoutDirection
        if let split = view as? GTKSplitView {
            split.split = element.splitPresentation
        }
        if let divider = view as? GTKSplitDividerView {
            divider.owner = element
            divider.runtime = host?.runtime
        }
        if keepsExits {
            travelingLayout?.keep(leavingViews(), presented: element.presentedMounts { $0.gtk.layoutItem?.mount }.mounts)
        }
        layout?.setItems(arranged.compactMap(\.layoutItem))
    }

    /// The views of the children kept as they leave, by their mounts, each made deaf to the pointer and taken out
    /// of what assistive technology meets as it is found leaving.
    /// Design: docs/design/platforms/gtk/layout.md#a-view-kept-as-it-leaves
    private func leavingViews() -> [(mount: UInt64, view: GTKView)] {
        element.presentedChildren.filter { $0.lifecycle == .exiting }.compactMap { child in
            guard let view = child.gtk.view else { return nil }
            view.setIgnoresInput(child.ignoresInput)
            if let viewport = (self.view as? GTKSplitView)?.panes.viewports[child.mount]?.viewport {
                viewport.setIgnoresInput(true)
                viewport.setAccessibility(child.accessibilityDescription, reseating: false)
            }
            view.setAccessibility(child.accessibilityDescription, reseating: false)
            return (child.mount, view)
        }
    }

    /// A stack, a grid and a ZStack keep a child that left: its view stands until the tree releases it.
    /// Design: docs/design/platforms/gtk/layout.md#a-view-kept-as-it-leaves
    var keepsExits: Bool {
        travelingLayout != nil
    }

    /// A text's spans as runs of its words (`MountedElement.textRuns`); without spans, its own words, once the runs
    /// are gone.
    private func arrangeRuns(of label: GTKTextView) {
        guard let runs = element.textRuns else {
            if hasRuns {
                hasRuns = false
                label.setRuns(nil)
            }
            return
        }
        hasRuns = true
        label.setRuns(runs)
    }

    /// The element's own size and first baseline in the room offered, as its layout item measures them: what a
    /// layout's program asks of a child.
    func measured(width: Double?, height: Double?) -> HostChildSize {
        guard let item = layoutItem else { return HostChildSize(size: .zero, firstBaseline: nil) }
        return HostChildSize(size: item.size(offered: width, height: height), firstBaseline: item.firstBaseline(offered: width))
    }

    /// What this element gives the layout it stands in: its view, or the first view of an element drawn by its parent.
    var layoutItem: GTKLayoutChild? {
        guard let view = standingView else { return element.arrangedChildren.lazy.compactMap(\.gtk.layoutItem).first }

        var item = GTKLayoutChild(view: view, values: element.layoutValues, isShown: isShown)
        item.mount = element.mount
        item.layouts = host?.runtime.travelingLayouts
        if entersMoving {
            item.enter = { [weak self] entry in self?.enter(entry) }
        }
        return item
    }

    /// Whether the view is shown: as the tree says, or while it fades out.
    var isShown: Bool {
        element.standsShown
    }

    /// The element whose layout places this one: the nearest above it with a view (`MountedElement.layoutParent`).
    var layoutParent: GTKElement? {
        element.layoutParent?.native as? GTKElement
    }
}
