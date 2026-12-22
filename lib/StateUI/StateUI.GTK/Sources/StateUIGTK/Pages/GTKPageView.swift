// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page: its content in the room its frame's bars leave it (`GTKPageBars`), which it says to its content - what a chain
/// there stands its bands by and its scroller keeps clear - and whose bars show the edges the content's rows make.
/// Design: docs/design/host/layout.md#a-rooms-chain
@MainActor
final class GTKPageView: GTKSingleChildView {
    private weak var page: MountedElement?

    /// The bars framing the page, once a frame shows it.
    weak var bars: GTKPageBars?

    init(page: MountedElement) {
        self.page = page
        super.init()
    }

    /// The edges the page's bars show now.
    var barEdges: [RoomSide: BarEdge] { page?.barEdges ?? [:] }

    override func arrange(in bounds: Rect) {
        page?.standsContent(in: LayoutSpace(whole: bounds, safe: bounds, ground: bounds))
        super.arrange(in: bounds)
        if let page, let scroller = page.pageScroller?.gtk.view as? GTKPageScroller {
            page.keepClear(on: scroller, measure: GTKZStackView.measure)
        }
    }
}
