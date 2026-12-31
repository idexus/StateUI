// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Where the element stands, said to the tree that reads it by the host layer's rule.
/// Design: docs/design/platforms/gtk/layout.md#where-a-view-stands
extension GTKElement: ViewFrameReporter {
    /// Whether the tree reads where this element stands, and it has a view to stand.
    var readsFrame: Bool {
        view != nil && element.readsOwnFrame
    }

    /// Follows where the view stands while the tree reads it, and lets go once it reads it no more: as a patch
    /// is in, and as a reading of its frame by key begins or ends.
    func viewFrameReadersChanged() {
        host?.runtime.frames.follow(self, of: element, reads: readsFrame)
    }

    /// Where the view stands now, as a frame report says it; nil while it stands nowhere yet.
    func frameNumbers() -> [Double]? {
        element.frameInSplit(view?.frameReport(
            corner: windowCorner, safeArea: element.safeAreaCorner { $0.gtk.view?.cornerAsDrawn }))
    }

    /// Says where the element stands, where that changed (`MountedElement.reportFrame`); nothing while it stands
    /// nowhere yet - a sidebar view, where its sidebar stands too.
    func reportFrame() {
        guard let host, let numbers = frameNumbers() else { return }
        element.reportFrame(numbers, in: host.runtime)
        if let split = view as? GTKSidebarView { element.reportSidebarOverlays(split.isCollapsed, in: host.runtime) }
    }
}

extension GTKElement {
    /// Where GTK draws the view's top left corner in its window, its transforms and those above it in.
    var cornerAsDrawn: Point? { view?.cornerAsDrawn }

    /// Where the top left corner of the view's laid-out rectangle stands in its window, no transform in it.
    /// Design: docs/design/host/runtime.md#a-corner-in-the-window
    var windowCorner: Point? {
        element.cornerInWindow(
            place: { ($0.native as? GTKElement)?.view.map { Point(x: $0.placedFrame.x, y: $0.placedFrame.y) } },
            scrolled: { (($0.native as? GTKElement)?.view as? GTKScrollView)?.offset ?? .zero })
    }
}

extension GTKScrollView: FramedScroller {}
