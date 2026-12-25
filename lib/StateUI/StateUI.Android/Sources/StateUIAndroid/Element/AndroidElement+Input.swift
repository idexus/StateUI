// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What the user does to the element's view, reported to the core.
extension AndroidElement {
    /// An event the view raised, with what it carries, to the handler the tree listens with.
    func send(_ event: EventKey, _ values: [MemberValue]) {
        guard let host else { return }
        element.send(event, values, in: host.runtime)
    }

    /// A menu's entry or a bar's item chosen (`MountedElement.chosen`).
    func choose() {
        guard let host else { return }
        element.chosen(in: host.runtime)
    }

    /// A row of a picker's group chosen (`MountedElement.chosen(_:in:)`).
    func choose(_ row: MenuOption) {
        guard let host else { return }
        element.chosen(row, in: host.runtime)
    }

    /// A value the user changed in the view, by the host layer's rule (`reportUserChange`).
    func report(_ property: PropertyKey, _ event: EventKey?, _ value: MemberValue) {
        guard let host else { return }
        element.reportUserChange(property, event, value, in: host.runtime)
    }

    /// The user pulled the view to refresh it, by the host layer's rule (`reportRefreshRequested`): whether its spinner
    /// stays.
    func pulled() -> Bool {
        guard let host else { return false }
        return element.reportRefreshRequested(in: host.runtime)
    }

    /// The user moved a scroller from `old` to `new`, as the display's frame saw it.
    func scrolled(from old: Point, to new: Point) {
        guard let host else { return }
        element.reportScrolled(from: old, to: new, in: host.runtime)
    }

    /// Whether the tree reads where this element stands (`MountedElement.readsOwnFrame`), where it shows a view.
    var readsFrame: Bool {
        view != nil && element.readsOwnFrame
    }

    /// Follows where the view stands while the tree reads it, and lets go once it reads it no more: as a patch
    /// is in, and as a reading of its frame by key begins or ends.
    func viewFrameReadersChanged() {
        host?.runtime.frames.follow(self, of: element, reads: readsFrame)
    }
}

extension AndroidElement {
    /// Where Android draws the view's top left corner in its window, its transforms and those above it in.
    var cornerAsDrawn: Point? { view?.cornerInWindow }

    /// Where the top left corner of the view's laid-out rectangle stands in its window, no transform in it.
    /// Design: docs/design/host/runtime.md#a-corner-in-the-window
    var windowCorner: Point? {
        element.cornerInWindow(
            place: { ($0.native as? AndroidElement)?.view.map { Point(x: $0.standingFrame.x, y: $0.standingFrame.y) } },
            scrolled: { (($0.native as? AndroidElement)?.view as? AndroidScrollView)?.standingOffset ?? .zero })
    }
}

extension AndroidElement: ViewFrameReporter {
    /// Says where the element stands, where that changed (`MountedElement.reportFrame`): its place in its parent as
    /// Android holds it, its corner in the window, and that corner from the page's - under its stack's bar - or the
    /// window's content where no page holds it; nothing before a layout placed it - a sidebar view, where its sidebar
    /// stands too.
    /// Design: docs/design/platforms/android/layout.md#where-a-view-stands
    func reportFrame() {
        guard let host, let view, readsFrame, let numbers = frameNumbers() else { return }
        element.reportFrame(numbers, in: host.runtime)
        if let split = view as? AndroidSidebarView { element.reportSidebarOverlays(split.overlays, in: host.runtime) }
    }

    /// Where the view stands now, as a frame report says it; nil before a layout placed it.
    func frameNumbers() -> [Double]? {
        guard let host, let view, view.isLaidOut else { return nil }
        let safeArea = element.safeAreaCorner { $0.android.view?.cornerInWindow }
        return element.frameInSplit(MountedElement.frameNumbers(
            place: view.standingFrame, corner: windowCorner ?? view.cornerInWindow,
            content: safeArea ?? host.safeAreaOrigin))
    }
}
