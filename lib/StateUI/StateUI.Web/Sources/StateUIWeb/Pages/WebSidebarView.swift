// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A SidebarView: its sidebar in an `<aside>` beside the detail, or over it as a drawer where the page is narrow; the
/// shade over the detail takes the drawer away. The sidebar moves in and out, but for the first room's decision.
/// Design: docs/design/platforms/web/pages.md#a-sidebar-view
@MainActor
final class WebSidebarView: WebDOMView {
    let sidebar = WebLayoutView(tag: "aside", arrangement: .single)
    let detail = WebLayoutView(arrangement: .single)
    private let scrim = WebDOMView(tag: "div")

    /// Whether the sidebar shows on screen.
    private(set) var isPresented = false

    /// Whether the sidebar's last change moved it: the first room's decision and the tree's first word stand at once.
    private(set) var moves = false

    /// The user showed or hid the sidebar.
    var onPresentationChanged: (Bool) -> Void = { _ in }

    /// The first room it was given decides once whether the sidebar shows.
    private var adaptation = SidebarAdaptation()

    /// The width from which the sidebar stands beside the detail rather than over it - the stylesheet's.
    static let breakpoint = 900.0

    /// Whether the sidebar lies over the detail, as the style sheet stands it for the page.
    var overlays: Bool { WebRelay.standsOver(sidebar.node) }

    init() {
        super.init(tag: "div")
        attribute("class", "stateui-split")
        sidebar.attribute("class", "stateui-sidebar")
        detail.attribute("class", "stateui-detail")
        scrim.attribute("class", "stateui-scrim")
        WebRelay.insert(sidebar.node, into: node, at: 0)
        WebRelay.insert(scrim.node, into: node, at: 1)
        WebRelay.insert(detail.node, into: node, at: 2)
        scrim.listen("click") { [weak self] in self?.userPresents(false) }
        present(false, moves: false)
    }

    /// Shows the sidebar or hides it, as the tree or the user says; `moves` false for a change that stands at once.
    func present(_ presented: Bool, moves: Bool = true) {
        let turns = presented != isPresented
        if turns {
            self.moves = moves
            if moves { bindWords(resting: presented) }
            attribute("data-moves", moves ? "" : nil)
        }
        isPresented = presented
        attribute("data-sidebar", presented ? "shown" : "hidden")
        if turns, sliding != nil { slide?.slide(to: presented) }
    }

    /// The layouts the detail's pages are placed with, the detail's element and whether motion is reduced: as the
    /// sidebar slides beside the detail, the texts in it are bound while every box follows the slide live.
    weak var layouts: TravelingLayouts?
    var detailElement: () -> MountedElement? = { nil }
    var reducesMotion: () -> Bool = { false }

    /// The runtime's frames while the style sheet slides the sidebar; nil before the split is in the tree.
    private var slide: SidebarSlide?

    /// The detail's width as the slide set out and the width it rests at, while the sidebar slides beside it.
    private var sliding: (from: Double, to: Double)?

    /// Follows the style sheet's slide of the sidebar on `sidebarSlides`, the split mounted as `mount`: each frame the
    /// detail's width says how far it has come, and the slide's time is the style sheet's.
    func slide(on sidebarSlides: SidebarSlides, mount: UInt64) {
        guard slide == nil else { return }
        let slide = SidebarSlide(
            slides: sidebarSlides, mount: mount, width: 0,
            following: .eased(.milliseconds(Int(SidebarSlides.milliseconds))))
        slide.stand = { [weak self] _, _ in self?.followSlide() }
        slide.rest = { [weak self] _ in self?.slideRests() }
        self.slide = slide
    }

    /// As the sidebar sets out beside the detail, binds the detail's texts - their boxes growing from the ones they
    /// stand in to the ones they rest in, read with the split standing once where it rests - or, turning amid its
    /// slide, turns them back; over the detail, with motion reduced, nothing.
    /// Design: docs/design/platforms/web/pages.md#a-sidebar-sliding-beside-words
    private func bindWords(resting shown: Bool) {
        guard let layouts, slide != nil, !reducesMotion(), !overlays, let element = detailElement() else { return }
        if let sliding {
            layouts.turnBoundWords()
            self.sliding = (from: sliding.to, to: sliding.from)
            return
        }
        let from = WebRelay.box(of: detail.node).width
        var to = from
        attribute("data-moves", nil)
        layouts.bindWords(under: element) {
            attribute("data-sidebar", shown ? "shown" : "hidden")
            to = WebRelay.box(of: detail.node).width
        }
        // The slide sets out from where the split stands.
        attribute("data-sidebar", shown ? "hidden" : "shown")
        _ = WebRelay.box(of: detail.node)
        guard abs(to - from) >= 0.5 else { return layouts.letWordsGo() }
        sliding = (from: from, to: to)
    }

    /// One frame of the slide: how far it has come by the detail's width.
    private func followSlide() {
        guard let sliding, let layouts else { return }
        let span = sliding.to - sliding.from
        layouts.roomProgress = abs(span) < 0.5 ? 1 : (WebRelay.box(of: detail.node).width - sliding.from) / span
    }

    /// The slide rests: the words let go, the browser laying them out where they stand.
    private func slideRests() {
        guard sliding != nil else { return }
        sliding = nil
        layouts?.letWordsGo()
    }

    /// The user showed or hid the sidebar - the bar's toggle, the shade.
    func userPresents(_ presented: Bool, moves: Bool = true) {
        guard presented != isPresented else { return }
        present(presented, moves: moves)
        onPresentationChanged(presented)
    }

    /// The first room the sidebar view is given: where it is wide, the sidebar shows, as the user's - at once.
    func adapt() {
        // Only the first room decides: after it, a render reads the page's layout for nothing.
        guard !adaptation.decided else { return }
        let width = WebRelay.box(of: node).width
        if adaptation.room(width, breakpoint: Self.breakpoint, shown: isPresented) { userPresents(true, moves: false) }
    }

    /// Stands the sidebar on what the sidebar view says of each place - beside the detail, and over it - as variables
    /// the style sheet reads in each: a color, or a blur's filter under its color; none for the page's own. Over the
    /// detail a color is laid over the page's raised surface.
    /// Design: docs/design/host/pages.md#a-sidebars-material
    func ground(beside: HostMaterial, over: HostMaterial) {
        for (place, material) in [("sidebar", beside), ("sidebar-overlay", over)] {
            let box = WebBox(fill: material.paint, material: material.blur == nil ? nil : material)
            let styles = Dictionary(box.styles(size: .zero), uniquingKeysWith: { first, _ in first })
            let ground = material.isEmpty ? nil : styles["background"] ?? nil
            style("--stateui-\(place)-ground", ground)
            style("--stateui-\(place)-filter", styles["backdrop-filter"] ?? nil)
        }
        let color = over.blur == nil ? WebCSS.fill(over.paint) : nil
        style("--stateui-sidebar-overlay-layer", color.map { "linear-gradient(\($0), \($0)), var(--stateui-raised)" })
    }

    override func release() {
        slideRests()
        sidebar.release()
        detail.release()
        scrim.release()
        super.release()
    }
}
