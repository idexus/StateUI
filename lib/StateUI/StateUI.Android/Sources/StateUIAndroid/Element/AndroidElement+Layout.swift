// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Children placed: the layout item each child gives its parent.
extension AndroidElement {
    /// The view lays out, and its control writes, in the element's direction: View's LAYOUT_DIRECTION_LTR or _RTL.
    func directionChanged() {
        guard let view else { return }
        Java.call(view.reference, JavaAPI.setLayoutDirection, .int(element.layoutDirection == .rightToLeft ? 1 : 0))
        (view as? AndroidLayoutView)?.direction = element.layoutDirection
        (view as? AndroidTextualView)?.direction = element.layoutDirection
    }

    var travelingLayout: AndroidTravelingLayout? {
        (view as? AndroidSplitView)?.panes ?? view as? AndroidTravelingLayout
    }

    var travelingPlaces: TravelingPlaces? { travelingLayout?.places }

    func orderChildren() {
        travelingLayout?.orderChildren()
    }

    /// Asked to lay out while its parent lays out, its parent's place measures and lays it out in the pass under way,
    /// the same frame too, and the ask stops at that parent; asked outside a pass, it asks for one.
    func layOutAgain() {
        view?.requestLayout()
    }

    func showBarEdges(_ edges: [RoomSide: BarEdge]) {
        (view as? AndroidPageView)?.show(edges)
    }

    func showGround(_ ground: InsetGround?) {
        (view as? AndroidZStackView)?.showGround(ground)
    }

    /// Hands a layout its children's items, in order, and a label the runs of its spans.
    func arrangeChildren() {
        if frame != nil { _ = standingView }
        if let items = view as? AndroidItemsView { return items.childrenChanged() }
        if let label = view as? AndroidTextView {
            return arrangeRuns(of: label)
        }
        // A toolbar standing in content shows its own groups, by a bar's rules.
        if let bar = view as? AndroidBarView, bar.standsInContent { return showToolbar(on: bar) }
        if let holder = (view as? any AndroidContentFace)?.contentHolder {
            holder.direction = element.layoutDirection
            _ = holder.setItems(element.controlContent.flatMap { $0.android.layoutItem }.map { [$0] } ?? [])
            return
        }
        let layout = view as? AndroidLayoutView
        layout?.direction = element.layoutDirection
        if let split = view as? AndroidSidebarView {
            // A stack brings a bar of its own; a page and tabs stand under the column's.
            split.framesDetail = element.arrangedChildren.dropFirst().first.map { $0.type == .page || $0.type == .tabView } ?? false
        }
        if let split = view as? AndroidSplitView {
            split.split = element.splitPresentation
        }
        if let divider = view as? AndroidSplitDividerView {
            divider.owner = element
            divider.runtime = host?.runtime
        }
        if keepsExits {
            travelingLayout?.keep(leavingViews(), presented: element.presentedMounts { $0.android.layoutItem?.mount }.mounts)
        }
        layout?.setItems(element.arrangedChildren.compactMap { $0.android.layoutItem })
    }

    /// The views of the children kept as they leave, by their mounts, each made deaf to touches and taken out of
    /// what assistive technology meets as it is found leaving.
    /// Design: docs/design/platforms/android/layout.md#a-view-kept-as-it-leaves
    private func leavingViews() -> [(mount: UInt64, view: AndroidView)] {
        element.presentedChildren.filter { $0.lifecycle == .exiting }.compactMap { child in
            guard let view = child.android.view else { return nil }
            view.setIgnoresInput(child.ignoresInput)
            if let viewport = (self.view as? AndroidSplitView)?.panes.viewports[child.mount]?.viewport {
                viewport.setIgnoresInput(true)
                viewport.setAccessibility(child.accessibilityDescription) { _ in false }
            }
            view.setAccessibility(child.accessibilityDescription) { _ in false }
            return (child.mount, view)
        }
    }

    /// A stack, a grid and a ZStack keep a child that left: its view stands until the tree releases it.
    /// Design: docs/design/platforms/android/layout.md#a-view-kept-as-it-leaves
    var keepsExits: Bool {
        travelingLayout != nil
    }

    /// A text's spans as runs of its words, as the host layer reads them; without spans, its own words, once they
    /// are gone.
    private func arrangeRuns(of label: AndroidTextView) {
        guard let runs = element.textRuns else {
            if hasRuns {
                hasRuns = false
                let textCase = value(.textCase)?.enumeration.flatMap(TextCase.init(rawValue:)) ?? .none
                label.setText(textCase.applied(to: value(.text)?.string ?? ""))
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
    var layoutItem: AndroidLayoutChild? {
        guard let view = standingView else { return element.arrangedChildren.lazy.compactMap(\.android.layoutItem).first }

        var item = AndroidLayoutChild(view: view, values: element.layoutValues, isShown: isShown)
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
    var layoutParent: AndroidElement? {
        element.layoutParent?.native as? AndroidElement
    }
}
