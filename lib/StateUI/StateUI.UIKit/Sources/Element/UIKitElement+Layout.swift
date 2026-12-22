// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a layout holds: its children's views, each as the item the host layer's arithmetic places; and a label, the
/// runs of its spans.
extension UIKitElement {
    /// The view lays out, and its control writes, in the element's direction.
    func directionChanged() {
        view?.semanticContentAttribute = element.layoutDirection == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
        (view as? any UIKitTextWordsView)?.directionTurned()
    }

    func orderChildren() {
        (view as? UIKitLayoutView)?.standChildren()
    }

    /// A page is laid out by its controller, a popover by the room it is presented in.
    func layOutAgain() {
        let room = element.type == .popover ? view?.superview : nil
        (container?.view ?? controller?.view ?? room ?? view)?.setNeedsLayout()
    }

    func arrangeChildren() {
        if let items = view as? UIKitItemsView { return items.childrenChanged() }
        if let label = view as? any UIKitTextWordsView { return label.setRuns(element.textRuns) }
        if let button = view as? UIKitButtonView {
            return button.setContent(element.controlContent?.uiKit.layoutItem, direction: element.layoutDirection)
        }
        if let toggle = view as? any UIKitToggling {
            return toggle.setContent(element.controlContent?.uiKit.layoutItem, direction: element.layoutDirection)
        }
        // A toolbar standing in content shows its own groups, by a bar's rules.
        if let bar = view as? UIKitToolbarView {
            var toolbar = Self.toolbar(element.toolbarActions)
            toolbar.showsAgain = { [weak self] in self?.arrangeChildren() }
            return bar.show(toolbar)
        }
        guard let layout = view as? UIKitLayoutView else { return }
        if let split = layout as? UIKitSplitView, let presentation = element.splitPresentation { split.connect(presentation) }
        if let handle = layout as? UIKitSplitDivider {
            handle.element = element
            handle.runtime = host?.runtime
        }
        layout.direction = element.layoutDirection
        layout.laidOut = { [weak host] in host?.runtime.frames.laidOut() }
        if keepsExits {
            layout.keep(leavingViews(), presented: element.presentedMounts { $0.uiKit.layoutItem?.mount }.mounts)
        }
        layout.setItems(element.arrangedChildren.compactMap { $0.uiKit.layoutItem })
    }

    /// The views of the children kept as they leave, by their mounts, each made deaf to input and taken out of what
    /// assistive technology meets as it is found leaving.
    /// Design: docs/design/platforms/uikit/layout.md#a-view-kept-as-it-leaves
    private func leavingViews() -> [(mount: UInt64, view: UIView)] {
        element.presentedChildren.filter { $0.lifecycle == .exiting }.compactMap { child in
            guard let view = child.uiKit.view else { return nil }
            view.isUserInteractionEnabled = !child.ignoresInput
            child.uiKit.applyAccessibility()
            return (child.mount, view)
        }
    }

    /// A stack, a grid and a ZStack keep a child that left: its view stands until the tree releases it.
    /// Design: docs/design/platforms/uikit/layout.md#a-view-kept-as-it-leaves
    var keepsExits: Bool {
        view is UIKitStackView || view is UIKitGridView || view is UIKitZStackView || view is UIKitSplitView
    }

    /// The element's own size and first baseline in the room offered, as its layout item measures them: what a
    /// layout's program asks of a child.
    func measured(width: Double?, height: Double?) -> HostChildSize {
        guard let item = layoutItem else { return HostChildSize(size: .zero, firstBaseline: nil) }
        return HostChildSize(size: item.size(offered: width, height: height), firstBaseline: item.firstBaseline(offered: width))
    }

    /// What this element gives the layout it stands in: its view, or the first view of an element drawn by its
    /// parent.
    var layoutItem: UIKitLayoutChild? {
        guard let view else { return element.arrangedChildren.lazy.compactMap(\.uiKit.layoutItem).first }

        var item = UIKitLayoutChild(view: view, values: element.layoutValues, isShown: element.standsShown)
        item.mount = element.mount
        item.placed = self
        item.drawing = drawing
        item.layouts = host?.runtime.travelingLayouts
        if entersMoving {
            item.enter = { [weak self] entry in self?.enter(entry) }
        }
        return item
    }
}
#endif
