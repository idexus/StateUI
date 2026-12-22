// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An arrangement of pages with its own insets around it: each inset's view in its band, the arrangement's in the room
/// they leave it, its bars and all - so a page pushed or a tab chosen moves none of them.
/// Design: docs/design/host/layout.md#an-arrangements-insets
@MainActor
final class WinUIArrangementFrame: WinUILayoutView {
    private weak var element: MountedElement?
    private let arrangement: WinUILayoutView

    init(around arrangement: WinUILayoutView, of element: MountedElement) {
        (self.arrangement, self.element) = (arrangement, element)
        super.init()
    }

    override func heldViews() -> [WinUIView] {
        [arrangement] + (element?.arrangementInsetsDrawn.compactMap(\.winUI.view) ?? [])
    }

    /// It places each view it holds, so each asks WinUI for no room and tells the frame of a size it came to ask.
    /// Design: docs/design/platforms/winui/layout.md#a-change-told-upward
    override func holdChildren() {
        for view in heldViews() { view.placingLayout = self }
        super.holdChildren()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        let pages = { (width: Double?, height: Double?) in self.arrangement.contentSize(width: width, height: height) }
        return element?.arrangementSize(width: width, height: height, measure: WinUIZStackView.measure, pages: pages)
            ?? pages(width, height)
    }

    override func arrange(in bounds: Rect) {
        let places = element?.arrangementPlaces(
            in: LayoutSpace(whole: bounds, safe: bounds, ground: bounds), measure: WinUIZStackView.measure)
        for (inset, frame) in places?.insets ?? [] { inset.winUI.view?.layout(frame) }
        arrangement.layout(places?.space.whole ?? bounds)
    }
}
