// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// What a surface laid over the page - a sheet, the sidebar sliding over the detail - stands on where the
    /// application says nothing of it: its window's background, which a host lays over its platform's own surface;
    /// empty for that surface alone.
    /// Design: docs/design/host/pages.md#a-pages-ground
    @MainActor public var overlaidGround: HostMaterial {
        HostMaterial(enclosing(type: .window)?.value(.background))
    }

    /// The color the grounds of this page's edges take their hue from (`InsetGround.tint`): what it stands on - its
    /// own background, its arrangement's, else its window's - its color, or its blur's tint; nil where it says nothing.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    @MainActor public var pageHue: MemberValue? {
        let ground = HostMaterial(pageBackground ?? enclosing(type: .window)?.value(.background))
        return ground.paint ?? ground.painted
    }

    /// What this page says it stands on: its own background, else the nearest an arrangement on its path declares for
    /// its pages - on past a sheet to the view presenting it; nil where none says one, and for a sidebar's page, which
    /// stands on its sidebar's material.
    /// Design: docs/design/host/pages.md#a-pages-ground
    @MainActor public var pageBackground: MemberValue? {
        if let own = value(.background) { return own }
        var (child, each) = (self, parent)
        while let element = each, element.type != .window {
            if element.type == .sidebarView, element.children.first === child { return nil }
            if element.isArrangement, let ground = element.value(.background) { return ground }
            (child, each) = (element, element.parent)
        }
        return nil
    }

    /// What shows beside this arrangement's pages, under the insets around it: what its pages stand on where they say
    /// nothing - its own background, else the nearest around it, else its window's; empty in a sidebar, whose material
    /// shows there, and where none says one.
    /// Design: docs/design/host/pages.md#a-pages-ground
    @MainActor public var insetsGround: HostMaterial {
        var (child, each) = (self, parent)
        while let element = each, value(.background) == nil {
            if element.type == .sidebarView, element.children.first === child { return HostMaterial(nil) }
            (child, each) = (element, element.parent)
        }
        return HostMaterial(pageBackground ?? enclosing(type: .window)?.value(.background))
    }

    /// What a host draws behind this element: a page's background (`pageBackground`), none for an arrangement - its
    /// background is its pages' - and any other element's own.
    /// Design: docs/design/host/pages.md#a-pages-ground
    @MainActor public var drawnBackground: MemberValue? {
        if isArrangement { return nil }
        return type == .page ? pageBackground : value(.background)
    }

    /// The pages a host draws the background of again as `changed` moves on this element: an arrangement's, whose
    /// background those that say none stand on; none for any other element.
    /// Design: docs/design/host/pages.md#a-pages-ground
    ///
    /// `arrangement` is told of each arrangement on the way, itself among them: the insets around it stand on that ground
    /// too, whether or not it holds a page.
    @MainActor public func pagesGroundedAnew(
        by changed: Set<PropertyKey>, passing arrangement: (MountedElement) -> Void = { _ in }
    ) -> [MountedElement] {
        isArrangement && changed.contains(.background) ? pages(passing: arrangement) : []
    }

    /// Whether this element arranges pages: a stack, tabs, a sidebar view.
    @MainActor public var isArrangement: Bool {
        type != .page && NodeType.pageTypes.contains(type)
    }

    /// The arrangement holding this element nearest: a page's stack, tabs or sidebar view; nil for a page in none.
    @MainActor public var holdingArrangement: MountedElement? {
        var each = parent
        while let holder = each, !holder.isArrangement { each = holder.type == .sheet ? nil : holder.parent }
        return each
    }

    /// The sidebar views in this element's tree, its sheets' among them: what a host grounds again as its window's
    /// background changes, as their sidebars over the detail stand on it.
    /// Design: docs/design/host/pages.md#a-sidebars-material
    @MainActor public var sidebarViews: [MountedElement] {
        (type == .sidebarView ? [self] : []) + children.flatMap(\.sidebarViews)
    }
}
