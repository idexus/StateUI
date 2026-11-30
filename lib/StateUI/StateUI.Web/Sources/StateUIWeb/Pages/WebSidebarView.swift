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
        if presented != isPresented {
            self.moves = moves
            attribute("data-moves", moves ? "" : nil)
        }
        isPresented = presented
        attribute("data-sidebar", presented ? "shown" : "hidden")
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
        sidebar.release()
        detail.release()
        scrim.release()
        super.release()
    }
}
