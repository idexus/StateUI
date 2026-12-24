// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Children placed: the layout item each child gives its parent.
extension AppKitElement {
    /// The view lays out, and its control writes, in the element's direction; a text's and a button's padding stand
    /// by it.
    func directionChanged() {
        view?.userInterfaceLayoutDirection = element.layoutDirection == .rightToLeft ? .rightToLeft : .leftToRight
        if let button = view as? NSButton, value(.padding) != nil {
            (button.cell as? AppKitButtonCell)?.padding = nativeInsets(.padding)
        }
        if view is AppKitTextView { arrangeChildren() }
    }

    func invalidateMeasurements() {
        view?.invalidateMeasurements()
    }

    func orderChildren() {
        (view as? AppKitTravelingLayout)?.orderChildren()
    }

    /// A page is laid out by what holds it: its window, a sidebar view's pane.
    func layOutAgain() {
        view?.needsLayout = true
        guard type == .page || element.isArrangement else { return }
        view?.window?.contentView?.needsLayout = true
        var holder = view?.superview
        while let each = holder {
            (each as? AppKitPaneView)?.needsLayout = true
            holder = each.superview
        }
    }

    /// The page's room draws its bars' edges.
    func showBarEdges(_ edges: [RoomSide: BarEdge]) {
        var holder = view?.superview
        while let each = holder {
            if let room = each as? AppKitBarredRoom { return room.showBarEdges(of: element) }
            holder = each.superview
        }
    }

    func showGround(_ ground: InsetGround?) {
        (view as? AppKitZStackView)?.showGround(ground)
    }

    func arrangeChildren() {
        guard let view else { return }
        if let items = view as? AppKitItemsView { return items.childrenChanged() }
        let items = element.arrangedChildren.map(\.appKit).compactMap(\.layoutItem)
        let presented = presentedViews()
        (view as? AppKitDirectedLayout)?.direction = element.layoutDirection

        if let label = view as? AppKitTextView {
            label.apply(
                attributedText: attributedLabelText(),
                padding: nativeInsets(.padding),
                horizontalAlignment: NSTextAlignment(
                    enumeration(.horizontalTextAlignment).flatMap(TextAlignment.init(rawValue:)),
                    in: label.userInterfaceLayoutDirection),
                verticalAlignment: AppKitVerticalTextAlignment(
                    rawValue: enumeration(.verticalTextAlignment) ?? 0) ?? .start,
                breaking: lineBreak,
                maximumNumberOfLines: maximumLines())
            label.isSelectable = value(.isSelectable)?.bool == true
            return
        }

        if let split = view as? AppKitSplitView, let presentation = element.splitPresentation {
            split.setItems(items, presenting: presented, split: presentation)
            return
        }
        if let handle = view as? AppKitSplitDivider {
            handle.element = element
            handle.runtime = host?.runtime
        }
        if let stack = view as? AppKitStackView {
            stack.setItems(items, presenting: presented)
            return
        }
        if let button = view as? AppKitButtonView {
            button.setContent(element.controlContent?.appKit.layoutItem)
            return
        }
        if let toggle = view as? any AppKitToggling {
            toggle.setContent(element.controlContent?.appKit.layoutItem)
            return
        }
        // A toolbar standing in content shows its own groups, by a bar's rules; what it asks of its layout follows.
        if let strip = view as? AppKitBottomToolbar {
            strip.show(element.toolbarActions)
            strip.invalidateIntrinsicContentSize()
            return
        }

        if let split = view as? AppKitSidebarView {
            split.setItems(items)
            split.setColumns(sidebar: element.arrangedChildren.first, detail: element.arrangedChildren.dropFirst().first)
            return
        }

        if let navigation = view as? AppKitNavigationStackView {
            navigation.setItems(items)
            return
        }

        if let tabs = view as? AppKitTabView {
            arrangeTabs(tabs)
            return
        }

        if let page = view as? AppKitSingleChildView {
            page.setItem(items.first)
            return
        }

        if let grid = view as? AppKitGridView {
            grid.setItems(items, presenting: presented)
            return
        }

        if let layers = view as? AppKitZStackView {
            layers.setItems(items, presenting: presented)
            return
        }

        if let scroll = view as? AppKitScrollView {
            scroll.setItems(items)
        }
    }

    /// The views that stand in this element's: its arranged children's, and those of children kept as they leave,
    /// each made deaf to input and out of what assistive technology meets as it is found leaving - the layout told
    /// the mounts of those.
    /// Design: docs/design/platforms/appkit/views.md#a-view-kept-as-it-leaves
    private func presentedViews() -> [NSView] {
        var kept: [ObjectIdentifier: UInt64] = [:]
        let views = element.presentedChildren.flatMap { child -> [NSView] in
            let views = child.appKit.presentableViews
            if child.lifecycle == .exiting {
                child.appKit.applyVisibility()
                for view in views {
                    child.appKit.applyAccessibility(to: view)
                    kept[ObjectIdentifier(view)] = child.mount
                }
            }
            return views
        }
        (view as? AppKitTravelingLayout)?.keptMounts = kept
        return views
    }

    /// The element's own size and first baseline in the room offered, as its layout item measures them: what a
    /// layout's program asks of a child.
    func measured(width: Double?, height: Double?) -> HostChildSize {
        guard let item = layoutItem else { return HostChildSize(size: .zero, firstBaseline: nil) }
        return HostChildSize(size: item.size(offered: width, height: height), firstBaseline: item.firstBaseline(offered: width))
    }

    var layoutItem: AppKitLayoutChild? {
        guard let view = presentableViews.first else { return nil }
        var item = AppKitLayoutChild(view: view)
        item.values = element.layoutValues
        item.isShown = presentableNode?.element.standsShown ?? true
        item.drawing = presentableDrawing
        item.mount = mount
        item.placed = presentableNode
        item.layouts = host?.runtime.travelingLayouts
        if entersMoving {
            item.enter = { [weak self] entry in self?.enter(entry) }
        }
        return item
    }

    /// The element whose view `presentableViews` puts first.
    var presentableNode: AppKitElement? {
        if view != nil { return self }
        return element.arrangedChildren.lazy.compactMap(\.appKit.presentableNode).first
    }

    /// The drawing of the view `presentableViews` puts first.
    var presentableDrawing: AppKitViewDrawing? {
        if view != nil { return drawing }
        return element.arrangedChildren.lazy.compactMap(\.appKit.presentableDrawing).first
    }

    var presentableViews: [NSView] {
        if let view { return [view] }
        return element.arrangedChildren.flatMap(\.appKit.presentableViews)
    }

    /// The first native view authored into one structural child slot.
    func firstView(in slot: NodeType) -> NSView? {
        self.slot(slot)?.presentableViews.first
    }

    func slot(_ type: NodeType) -> AppKitElement? {
        children.first { $0.type == type }
    }
}
#endif
