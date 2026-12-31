// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Children placed: the layout item each child gives its parent.
extension WinUIElement {
    /// The view lays out, and its control writes, in the element's direction.
    func directionChanged() {
        view?.setDirection(element.layoutDirection)
    }

    var travelingLayout: WinUITravelingLayout? {
        (view as? WinUISplitView)?.panes ?? view as? WinUITravelingLayout
    }

    var travelingPlaces: TravelingPlaces? { travelingLayout?.places }

    func orderChildren() {
        travelingLayout?.orderChildren()
    }

    func layOutAgain() {
        (frame ?? view as? WinUILayoutView)?.invalidateArrange()
    }

    func showBarEdges(_ edges: [RoomSide: BarEdge]) {
        (view as? WinUIPageView)?.show(edges)
    }

    func showGround(_ ground: InsetGround?) {
        (view as? WinUIZStackView)?.showGround(ground)
    }

    /// Hands a layout its children's items, in order - a page's slots furnish it and stand in none of its room - and
    /// a label the runs of its spans.
    func arrangeChildren() {
        if frame != nil { _ = standingView }
        if let items = view as? WinUIItemsView { return items.childrenChanged() }
        if let label = view as? WinUITextView {
            return arrangeRuns(of: label)
        }
        if let holder = (view as? WinUIButtonView)?.contentLayout ?? (view as? WinUIToggleView)?.contentLayout {
            holder.direction = element.layoutDirection
            _ = holder.setItems(element.controlContent.flatMap(\.winUI.layoutItem).map { [$0] } ?? [])
            return
        }
        // A toolbar standing in content shows its own groups, by a bar's rules.
        if let toolbar = view as? WinUIToolbarView { return toolbar.show(element.toolbarActions) }
        let arranged = element.arrangedChildren.map(\.winUI)
        let layout = view as? WinUILayoutView
        layout?.direction = element.layoutDirection
        if let split = view as? WinUISplitView {
            split.split = element.splitPresentation
        }
        if let divider = view as? WinUISplitDividerView {
            divider.owner = element
            divider.runtime = host?.runtime
        }
        if keepsExits {
            travelingLayout?.keep(leavingViews(), presented: element.presentedMounts { $0.winUI.layoutItem?.mount }.mounts)
        }
        layout?.setItems(arranged.compactMap(\.layoutItem))
    }

    /// The views of the children kept as they leave, by their mounts, each made deaf to the pointer and taken out
    /// of what assistive technology meets as it is found leaving.
    /// Design: docs/design/platforms/winui/layout.md#a-view-kept-as-it-leaves
    private func leavingViews() -> [(mount: UInt64, view: WinUIView)] {
        element.presentedChildren.filter { $0.lifecycle == .exiting }.compactMap { child in
            guard let view = child.winUI.view else { return nil }
            view.setIgnoresInput(child.ignoresInput)
            if let viewport = (self.view as? WinUISplitView)?.panes.viewports[child.mount]?.viewport {
                viewport.setIgnoresInput(true)
                viewport.setAccessibility(child.accessibilityDescription)
            }
            view.setAccessibility(child.accessibilityDescription)
            return (child.mount, view)
        }
    }

    /// A stack, a grid and a ZStack keep a child that left: its view stands until the tree releases it.
    /// Design: docs/design/platforms/winui/layout.md#a-view-kept-as-it-leaves
    var keepsExits: Bool {
        travelingLayout != nil
    }

    /// A text's spans as runs of its words (`MountedElement.textRuns`); without spans, its own words, once the runs
    /// are gone.
    private func arrangeRuns(of label: WinUITextView) {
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
    var layoutItem: WinUILayoutChild? {
        guard let view = standingView else { return element.arrangedChildren.lazy.compactMap(\.winUI.layoutItem).first }

        var item = WinUILayoutChild(view: view, values: element.layoutValues, isShown: isShown)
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
    var layoutParent: WinUIElement? {
        element.layoutParent?.native as? WinUIElement
    }
}
