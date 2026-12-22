// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// Which bar this grid lays out, where it contributes a local safe area.
    var insetEdge: ToolbarEdge? {
        guard type == .grid else { return nil }
        return value(GridContract.safeAreaInset.token).flatMap(ToolbarEdge.init(memberValue:))
    }

    var insetContent: MountedElement? {
        children.first { writingOrder[$0.id] == 0 }
    }

    /// The local header's grid whose content this element stands for - its parent's, or one reached up through the
    /// views wrapping it as their content - with that content; nil for none.
    var localInset: (grid: MountedElement, content: MountedElement)? {
        var (child, each) = (self, parent)
        while let element = each {
            if element.insetEdge != nil { return element.insetContent === child ? (element, child) : nil }
            guard element.wrapsContent, element.wrappedContent === child else { return nil }
            (child, each) = (element, element.parent)
        }
        return nil
    }

    /// A bar follows its frame so the native scroller receives the height at which its contents were laid out.
    var measuresInsetBar: Bool {
        guard let parent, parent.insetEdge != nil else { return false }
        return parent.writingOrder[id] == 1
    }

    /// The nested content reaches under the automatic row only where it explicitly ignores that edge.
    func placeInLocalSafeArea(_ values: inout LayoutValues) {
        guard let parent, let edge = parent.insetEdge, parent.writingOrder[id] == 0,
              contentIgnoresSafeArea.contains(edge == .top ? .top : .bottom) else { return }
        values.row = 0
        values.rowSpan = 2
    }

    /// Hands the local header's measured depth to the scroller in the content alone.
    func applyLocalSafeArea() {
        let edge = insetEdge
        let child = insetContent
        var scroller: MountedElement?
        if let edge, child?.contentIgnoresSafeArea.contains(edge == .top ? .top : .bottom) == true {
            scroller = child?.pageScroller
        }
        if insetScroller !== scroller {
            insetScroller?.native.insetScroller?.keepLocal(.none, by: mount)
            insetScroller = scroller
        }
        guard let edge, let scroller else {
            reportInsetEdge(
                covered: edge.map { child?.contentIgnoresSafeArea.contains($0 == .top ? .top : .bottom) == true } ?? false)
            return
        }
        let depth = insetBarHeight
        let clearance = Clearance(top: edge == .top ? depth : 0, left: 0,
                                  bottom: edge == .bottom ? depth : 0, right: 0)
        let follow = { @MainActor [weak self, weak scroller] in
            guard let self, let scroller else { return }
            reportInsetEdge(covered: edge.covers(contentRunsUnder: true, scroller: scroller.native.insetScroller?.standing))
        }
        scroller.native.insetScroller?.keepLocal(clearance, by: mount, follow: follow)
        follow()
    }

    private func reportInsetEdge(covered: Bool) {
        guard lifecycle == .active, covered != insetCovered,
              let sink = handler(GridContract.insetCoveredChanged.token) else { return }
        insetCovered = covered
        tree?.raise(sink, [.bool(covered)])
    }
}
