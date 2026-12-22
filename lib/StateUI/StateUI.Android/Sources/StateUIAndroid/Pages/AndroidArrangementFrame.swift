// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An arrangement of pages with its own insets around it: each inset's view in its band, the arrangement's in the room
/// they leave it, its bars and all - so a page pushed or a tab chosen moves none of them.
/// Design: docs/design/host/layout.md#an-arrangements-insets
@MainActor
final class AndroidArrangementFrame: AndroidLayoutView {
    private weak var element: MountedElement?
    private let arrangement: AndroidLayoutView

    init(around arrangement: AndroidLayoutView, of element: MountedElement) {
        (self.arrangement, self.element) = (arrangement, element)
        super.init()
    }

    override func heldViews() -> [AndroidView] {
        [arrangement] + (element?.arrangementInsetsDrawn.compactMap(\.android.view) ?? [])
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        let pages = { (width: Double?, height: Double?) in self.arrangement.contentSize(width: width, height: height) }
        return element?.arrangementSize(width: width, height: height, measure: AndroidZStackView.measure, pages: pages)
            ?? pages(width, height)
    }

    override func arrange(in bounds: Rect) {
        let whole = Rect(x: 0, y: 0, width: bounds.width, height: bounds.height)
        let safe = Rect(
            x: roomInsets.left, y: roomInsets.top, width: max(0, bounds.width - roomInsets.left - roomInsets.right),
            height: max(0, bounds.height - roomInsets.top - roomInsets.bottom))
        let space = LayoutSpace(whole: whole, safe: safe, ground: whole)
        let places = element?.arrangementPlaces(in: space, measure: AndroidZStackView.measure)
        for (inset, frame) in places?.insets ?? [] { inset.android.view?.layout(frame) }
        let room = places?.space ?? space
        arrangement.roomInsets = SafeAreaArithmetic.clearance(room: room.whole, safe: room.safe)
        arrangement.layout(room.whole)
    }
}
