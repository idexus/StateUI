// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page's bar at its foot (`.toolbar(.bottom)`): over the foot of the page's room, on what stands under the room - a
/// phone's home indicator - its height told to the page as it changes, so the page stands clear of it
/// (`standInTheSafeArea`), and on the edge of the rows passing under it.
/// Design: docs/design/host/layout.md#a-bar-at-the-foot
@MainActor
final class WebFootBar {
    /// What stands over the page's foot.
    private let foot = WebDOMView(tag: "div")

    /// The bar's items.
    let toolbar = WebBottomToolbar()

    /// How tall the bar lays out, in CSS pixels; nought while it holds nothing.
    private(set) var height = 0.0

    /// What the page does as the bar's height changes.
    private let changed: @MainActor () -> Void

    /// A bar over `page`'s foot, telling `changed` as its height changes.
    init(in page: WebDOMView, changed: @escaping @MainActor () -> Void) {
        self.changed = changed
        foot.attribute("class", "stateui-foot-bar")
        page.style("position", "relative")
        WebRelay.insert(foot.node, into: page.node, at: Int(Int32.max))
        WebRelay.insert(toolbar.node, into: foot.node, at: 0)
        toolbar.followSize { [weak self] in self?.measure() }
    }

    /// Shows `actions`, their items standing as `look` says and their groups `groupSpacing` apart.
    func show(_ actions: ChromeActions, look: BarItemLook, groupSpacing: Double?) {
        // Dressed first: what fits is judged with the room between the groups standing.
        toolbar.wear(look, groupSpacing: groupSpacing)
        toolbar.show(actions)
        foot.attribute("hidden", toolbar.holdsItems ? nil : "")
        measure()
    }

    /// Shows the edge of what passes under the bar; none for nil.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func show(_ edge: BarEdge?) {
        foot.style("--stateui-page", WebCSS.color(edge?.hue))
        foot.attribute("data-under", edge == nil ? nil : "")
        foot.attribute("data-edge", edge?.linedHard == true ? "hard" : nil)
    }

    /// Lets go of the bar's own views as its page leaves.
    func release() {
        toolbar.release()
        foot.release()
    }

    /// Reads the bar's height again, and tells the page where it changed.
    private func measure() {
        let measured = toolbar.holdsItems ? WebRelay.size(of: toolbar.node).height : 0
        guard measured != height else { return }
        height = measured
        changed()
    }
}

extension BarEdge {
    /// Whether the page's stylesheet draws a line along the bar: the hard edge's, the bar holding it.
    var linedHard: Bool { look == .hard && holdsLine }
}
