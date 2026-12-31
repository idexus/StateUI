// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The widget: made, and given the element's properties.
extension GTKElement {
    func makeView() -> GTKView? {
        if type == .itemsView, let host {
            return GTKItemsView(holders: ItemHolders(element, in: host.runtime), reducesMotion: { [weak host] in
                host?.runtime.reducesMotion() ?? false
            })
        }
        if element.isDrawnByParent(in: GTKRegistrations.registry) || element.isViewless { return nil }
        if let registered = GTKRegistrations.registry.makeView(
            for: type,
            sending: { [weak self] event, values in self?.send(event, values) },
            reporting: { [weak self] property, event, value in self?.report(property, event, value) },
            made: element.made
        ) {
            if let scroll = registered as? GTKScrollView { follow(scroll) }
            return registered
        }

        switch type {
        case .page: return GTKPageView(page: element)
        case .popover: return GTKPopoverView()
        case .overlay:
            let overlay = GTKSingleChildView()
            overlay.passesBeside = true
            return overlay
        case .navigationStack: return GTKNavigationStackView()
        case .sidebarView: return GTKSidebarView()
        case .tabView: return GTKTabView()
        default: return GTKUnsupportedView(type)
        }
    }

    /// Puts the changed properties on the widget - a patch's or a frame's, the program's write either way: its
    /// registration's first, then what every element takes.
    /// Design: docs/design/host/patches.md#program-write
    func applyProperties(changed: Set<PropertyKey>) {
        // An arrangement's background is its pages': each that says none stands on it.
        for page in element.pagesGroundedAnew(by: changed) {
            (page.native as? GTKElement)?.applyProperties(changed: [.background])
        }
        guard let view else {
            if !changed.isDisjoint(with: MountedElement.arrangedProperties) { parent?.invalidateMeasurements() }
            return
        }

        // What GTK paints only at rest - a class a value - takes where a movement lands, never a rule a frame.
        // Design: docs/design/platforms/gtk/motion.md#what-moves
        let type = self.type
        let taken = GTKRegistrations.registry.apply(changed, to: view, presenting: element) {
            GTKTravelingProperties.paintsOnlyAtRest($0, on: type)
        }

        let own = changed.subtracting(taken)
        for property in own {
            switch property {
            case .opacity: view.setOpacity(value(.opacity)?.number ?? 1)
            case .isEnabled: view.setEnabled(element.presented(.isEnabled)?.bool ?? true)
            case .ignoresInput: view.setIgnoresInput(element.ignoresInput)
            case .isVisible:
                view.setShown(isShown || element.measuringOnly)
                view.setMeasuredOnly(element.measuringOnly)
            case .tooltip: view.setTooltip(element.string(.tooltip))
            // GTK blurs nothing behind a widget: a blur's or glass's color stands in, its tint over it.
            case .background:
                let resting = GTKTravelingProperties.presents(.background,
                    on: type) ? nil : element.destination(.background)
                view.setBackground(HostMaterial(resting ?? element.drawnBackground).painted)
            default: break
            }
        }
        if !own.isDisjoint(with: MountedElement.transformProperties) { view.setTransform(element.drawingTransform) }
        if element.changesAccessibility(changed) {
            view.setAccessibility(element.accessibilityDescription)
        }
        if let layers = view as? GTKZStackView {
            if element.type == .zStack || element.type == .safeAreaInset { layers.chainElement = element }
            layers.placements = element.placements
            layers.programSize = element.programSize
            if layers.onLaidOut == nil, element.type == .layout {
                layers.placementInRoom = element.placementInRoom
                layers.onLaidOut = { [weak self] in
                    guard let self, let host else { return }
                    element.viewsSizedAnew(in: host.runtime)
                }
            }
        }

        if !changed.subtracting(element.ownPlacementProperties).isSubset(of: MountedElement.unmeasuredProperties) {
            invalidateMeasurements()
        }
    }

    /// Forgets the sizes kept by this element's layout and every one above it - up to an ItemsView's entry, whose
    /// cell measures it again (`MountedElement.measuredUpward`) - and asks GTK to measure again.
    /// Design: docs/design/host/layout.md#measured-once
    func invalidateMeasurements() {
        let walk = element.measuredUpward()
        for each in walk.layouts {
            // Asked to measure again, a layout is allocated again too, its children arranged anew: one whose own size
            // stays would otherwise lay a child at its former place. Design: docs/design/platforms/gtk/layout.md#measured-again
            (each.gtk.view as? GTKLayoutView)?.invalidateMeasurements()
            each.gtk.frame?.invalidateMeasurements()
            // A button holding content keeps its content's size in a layout of its own, which is no element's view.
            (each.gtk.view as? GTKButtonView)?.contentLayout?.forgetMeasurements()
            (each.gtk.view as? GTKToggleView)?.contentLayout?.forgetMeasurements()
        }
        if let entry = walk.entry { (entry.parent?.gtk.view as? GTKItemsView)?.remeasure(entry) }
        (view ?? parent?.nearestView)?.invalidateMeasure()
    }

    /// Hears the scroller's movement on the display's frames: where it went, and that it came to rest.
    private func follow(_ scroll: GTKScrollView) {
        scroll.onOffsetChanged = { [weak self] old, new in self?.scrolled(from: old, to: new) }
        scroll.onScrollStopped = { [weak self] in self?.send(.scrollStopped, []) }
        scroll.onFramesWanted = { [weak self, weak scroll] in
            if let scroll { self?.host?.runtime.frames.serve(scroll, order: scroll.number) }
        }
    }

    /// The view of this element or the nearest one above it.
    var nearestView: GTKView? {
        view ?? parent?.nearestView
    }
}
