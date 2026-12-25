// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Where the element stands, said to the tree that reads it by the host layer's rule.
/// Design: docs/design/platforms/winui/layout.md#where-a-view-stands
extension WinUIElement: ViewFrameReporter {
    /// Whether the tree reads where this element stands, and it has a view to stand.
    var readsFrame: Bool {
        view != nil && element.readsOwnFrame
    }

    /// Follows where the view stands while the tree reads it, and lets go once it reads it no more: as a patch
    /// is in, and as a reading of its frame by key begins or ends.
    func viewFrameReadersChanged() {
        host?.runtime.frames.follow(self, of: element, reads: readsFrame)
    }

    /// Says where the element stands, where that changed (`MountedElement.reportFrame`) - once a layout placed it;
    /// a sidebar view, where its sidebar stands too.
    func reportFrame() {
        guard let host, let view, let report = frameNumbers() else { return }
        element.reportFrame(report, in: host.runtime)
        if let split = view as? WinUISidebarView { element.reportSidebarOverlays(split.overlays, in: host.runtime) }
    }

    /// Where the view stands now, as a frame report says it; nil before a layout placed it.
    func frameNumbers() -> [Double]? {
        guard let host, let view, view.isLaidOut else { return nil }
        let safeArea = element.safeAreaCorner { $0.winUI.view?.origin } ?? host.safeAreaOrigin(of: element)
        return element.frameInSplit(view.frameReport(corner: windowCorner ?? view.origin, safeArea: safeArea))
    }
}

extension WinUIElement {
    /// Where WinUI draws the view's top left corner in its window, its transforms and those above it in.
    var cornerAsDrawn: Point? { view?.origin }

    /// Where the top left corner of the view's laid-out rectangle stands in its window, no transform in it.
    /// Design: docs/design/host/runtime.md#a-corner-in-the-window
    var windowCorner: Point? {
        element.cornerInWindow(
            place: { ($0.native as? WinUIElement)?.view.map { Point(x: $0.placedFrame.x, y: $0.placedFrame.y) } },
            scrolled: { (($0.native as? WinUIElement)?.view as? WinUIScrollView)?.offset ?? .zero })
    }
}

extension WinUIScrollView: FramedScroller {}
