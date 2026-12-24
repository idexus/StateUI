// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The native view: made, and given the element's properties.
extension AndroidElement {
    func makeView() -> AndroidView? {
        let view = makeOwnView()
        (view as? any AndroidRefreshing)?.onRefreshPulled = { [weak self] in self?.pulled() ?? false }
        return view
    }

    private func makeOwnView() -> AndroidView? {
        if type == .itemsView, let host {
            return AndroidItemsView(holders: ItemHolders(element, in: host.runtime), reducesMotion: { [weak host] in
                host?.runtime.reducesMotion() ?? false
            })
        }
        if element.isDrawnByParent(in: AndroidRegistrations.registry) || element.isViewless { return nil }
        if let registered = AndroidRegistrations.registry.makeView(
            for: type,
            sending: { [weak self] event, values in self?.send(event, values) },
            reporting: { [weak self] property, event, value in self?.report(property, event, value) },
            made: element.made
        ) {
            if let scroll = registered as? AndroidScrollView { follow(scroll) }
            return registered
        }

        switch type {
        case .page:
            return AndroidPageView(page: element)

        case .overlay:
            // An overlay lets a touch beside what it holds through to the page under it.
            let overlay = AndroidSingleChildView()
            overlay.setLetsInputThrough(true)
            return overlay

        case .popover:
            return AndroidPopoverView()

        case .navigationStack:
            return AndroidNavigationStackView(reducesMotion: { [weak host] in host?.runtime.reducesMotion() ?? false })

        case .sidebarView:
            return AndroidSidebarView()

        case .tabView:
            return AndroidTabView()

        default:
            return AndroidUnsupportedView(type)
        }
    }

    /// Puts the changed properties on the view as the program's write: its registration's first,
    /// then what every view takes.
    /// Design: docs/design/host/patches.md#program-write
    func applyProperties(changed: Set<PropertyKey>) {
        // An arrangement's background is its pages': each that says none stands on it.
        for page in element.pagesGroundedAnew(by: changed) { (page.native as? AndroidElement)?.paintBackground() }
        guard let view else {
            if !changed.isDisjoint(with: MountedElement.arrangedProperties) { parent?.invalidateMeasurements() }
            return
        }

        ProgramWrite.perform {
            if let field = view as? AndroidDateFieldView {
                field.shows(element.pickedValue(field.kind == .date ? DatePickerContract.date.token : TimePickerContract.time.token))
            }
            let taken = AndroidRegistrations.registry.apply(changed, to: view, presenting: element)

            let own = changed.subtracting(taken)
            for property in own {
                switch property {
                case .opacity: view.setOpacity(value(.opacity)?.number ?? 1)
                case .isVisible: view.setShown(isShown)
                case .background: paintBackground()
                case .isEnabled: view.setEnabled(element.presented(.isEnabled)?.bool ?? true)
                case .tooltip: view.setTooltip(element.string(.tooltip))
                default: break
                }
            }
            if !own.isDisjoint(with: MountedElement.transformProperties) { view.setTransform(element.drawingTransform) }
            if element.changesAccessibility(changed) {
                view.setAccessibility(element.accessibilityDescription) { [weak self] heard in
                    guard let self, let host else { return false }
                    return element.hear(heard, in: host.runtime)
                }
            }
            if let picture = view as? AndroidImageView, picture.onSized == nil {
                picture.onSized = { [weak self] in self?.invalidateMeasurements() }
            }
            if let layers = view as? AndroidZStackView {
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
        }

        if !changed.subtracting(element.ownPlacementProperties).isSubset(of: MountedElement.unmeasuredProperties) {
            invalidateMeasurements()
        }
    }

    /// Hands the scroller's reports to this element, and its wish for the display's frames to the runtime.
    private func follow(_ scroll: AndroidScrollView) {
        scroll.onOffsetChanged = { [weak self] old, new in self?.scrolled(from: old, to: new) }
        scroll.onScrollStopped = { [weak self] in self?.send(.scrollStopped, []) }
        scroll.onFramesWanted = { [weak self, weak scroll] in
            if let scroll { self?.host?.runtime.frames.serve(scroll, order: scroll.number) }
        }
    }

    /// Forgets the sizes kept by this element's layout and every one above it - up to an ItemsView's entry, whose
    /// cell measures it again (`MountedElement.measuredUpward`) - and asks Android to measure again.
    /// Design: docs/design/host/layout.md#measured-once
    func invalidateMeasurements() {
        let walk = element.measuredUpward()
        for each in walk.layouts {
            (each.android.view as? AndroidLayoutView)?.forgetMeasurements()
            each.android.frame?.forgetMeasurements()
            // A control holding content keeps its content's size in its holder, which is no element's view.
            (each.android.view as? any AndroidContentFace)?.contentHolder?.forgetMeasurements()
        }
        if let entry = walk.entry { (entry.parent?.android.view as? AndroidItemsView)?.remeasure(entry) }
        (view ?? parent?.nearestView)?.requestLayout()
    }

    /// The view of this element or the nearest one above it.
    var nearestView: AndroidView? {
        view ?? parent?.nearestView
    }

    /// Paints the view's background: its own - a page's arrangement's where it says none (`drawnBackground`) - a
    /// blur's or glass's color standing in, its tint over it, as Android blurs nothing behind a view; a page painting
    /// none stands on the color its window is painted in.
    /// Design: docs/design/host/pages.md#a-pages-ground
    func paintBackground() {
        guard let view else { return }
        let own = HostMaterial(element.drawnBackground).painted
        guard type == .page, own == nil else { return view.setBackground(own) }
        Java.callStatic(JavaAPI.views, JavaAPI.groundPage, .object(view.reference))
    }
}
