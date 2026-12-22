// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The DOM element: made, and given the element's properties.
extension WebElement {
    func makeView() -> WebDOMView? {
        if type == .itemsView, let host {
            let items = WebItemsView(holders: ItemHolders(element, in: host.runtime))
            // Scrolled, every item moves in the window, which no observer of the page tells.
            items.listen("scroll") { [weak host] in host?.runtime.frames.laidOut() }
            return items
        }
        if element.isDrawnByParent(in: WebRegistrations.registry) || element.isViewless { return nil }
        if let registered = WebRegistrations.registry.makeView(
            for: type,
            sending: { [weak self] event, values in self?.send(event, values) },
            reporting: { [weak self] property, event, value in self?.report(property, event, value) },
            made: element.made
        ) {
            if let scroll = registered as? WebScrollView { follow(scroll) }
            return registered
        }

        switch type {
        case .page: return WebLayoutView(tag: "section", arrangement: .single)
        case .popover: return WebPopoverView()
        case .navigationStack:
            let stack = WebNavigationStackView()
            // A page arriving moves on the browser's own animation, which nothing else tells has ended.
            stack.listen("animationend") { [weak self] in self?.host?.runtime.frames.laidOut() }
            return stack
        case .sidebarView: return WebSidebarView()
        case .tabView: return WebTabView()
        case .overlay:
            let layer = WebLayoutView(arrangement: .single)
            layer.setLetsInputThrough(true)
            return layer
        default: return WebUnsupportedView(type)
        }
    }

    /// Puts the changed properties on the DOM element, its registration's first, then what every element takes.
    /// Design: docs/design/host/patches.md#program-write
    func applyProperties(changed: Set<PropertyKey>) {
        // An arrangement's background is its pages': each that says none stands on it.
        for page in element.pagesGroundedAnew(by: changed) {
            (page.native as? WebElement)?.applyProperties(changed: [.background])
        }
        guard let view else { return }

        let taken = WebRegistrations.registry.apply(changed, to: view, presenting: element)

        let own = changed.subtracting(taken)
        let drawn: WebDOMView = element.staysDrawn ? frame ?? view : view
        for property in own {
            switch property {
            case .opacity: drawn.setOpacity(element.value(.opacity)?.number ?? 1)
            case .isEnabled: view.setEnabled(element.presented(.isEnabled)?.bool ?? true)
            case .isVisible:
                // A view a layout only measures keeps its box, so the browser measures it, out of sight and reach.
                // Design: docs/design/platforms/web/layout.md#a-view-only-measured
                view.setShown(element.standsShown || element.measuringOnly)
                view.setMeasuredOnly(element.measuringOnly)
            case .background: view.setBackground(element.drawnBackground)
            case .ignoresInput: view.setIgnoresInput(element.ignoresInput)
            case .tooltip: view.attribute("title", element.string(.tooltip))
            default: break
            }
        }
        if !own.isDisjoint(with: MountedElement.transformProperties) { drawn.setTransform(element.drawingTransform) }
        if element.changesAccessibility(changed) { view.setAccessibility(element.accessibilityDescription) }
        if let layers = view as? WebLayoutView, layers.arrangement == .layers {
            if layers.placementInRoom == nil, element.type == .layout {
                layers.placementInRoom = element.placementInRoom
            } else if element.type == .safeAreaInset || element.type == .zStack {
                // An inset chain's views stand at its one operation's places in the room the browser gave the holder,
                // and travel there as every layout's children do. Design: docs/design/host/layout.md#an-inset-chain
                layers.placesByChain = element.type == .safeAreaInset || element.wrapsContent
                layers.placementInRoom = nil
                if layers.placesByChain {
                    layers.standsChainInRoom = { [weak self] room in self?.standInsetChain(in: room) }
                } else {
                    layers.standsChainInRoom = nil
                }
            }
            layers.setPlacement(element.placements)
            writeProgramSize()
        }
    }

    /// Hears the scroller's movement on the display's frames: where it went, and that it came to rest.
    private func follow(_ scroll: WebScrollView) {
        scroll.onOffsetChanged = { [weak self] old, new in
            guard let self, let host else { return }
            element.reportScrolled(from: old, to: new, in: host.runtime)
            host.runtime.frames.laidOut()
        }
        scroll.onScrollStopped = { [weak self] in self?.send(.scrollStopped, []) }
        scroll.userScroll.onFramesWanted = { [weak self, weak scroll] in
            if let scroll { self?.host?.runtime.frames.serve(scroll, order: scroll.serial) }
        }
    }
}

extension WebElement {
    /// Stands an inset chain's holder's children at the chain's places in `room` - each by its own values off any
    /// chain's path.
    fileprivate func standInsetChain(in room: Size) {
        guard let layers = view as? WebLayoutView else { return }
        // A chain at a page's content stands by the page's space as it stands now.
        (element.roomStandingIt?.native as? WebElement)?.sayRoomSpace()
        let bounds = Rect(x: 0, y: 0, width: room.width, height: room.height)
        guard let chain = element.insetChainToPlaceChildren(in: bounds, measure: Self.measuring)
        else { return layers.standByChain(nil) }
        element.placesChildren(by: chain)
        // Written each time, in the room it stands in: a size its first inset asks there, and none - containment
        // let go - on an inset that begins no chain any more.
        writeInsetChainSize(fittedTo: room.width)
        let frames = element.arrangedChildren.map(chain.frame(of:))
        if frames != layers.chainFrames { host?.runtime.frames.laidOut() }
        layers.standByChain(frames)
    }

    /// Writes the size the chain this inset begins asks as the size CSS takes its box to have, as a custom layout's
    /// is; nothing where it begins none, its box sized by what it holds.
    /// Design: docs/design/host/layout.md#a-size-written-on-the-view
    func writeInsetChainSize(fittedTo width: Double? = nil) {
        guard let view else { return }
        if let width { chainWidth = width }
        let size = element.writtenInsetChainSize(fittedTo: chainWidth, measure: Self.measuring)
        view.style("contain", size == nil ? nil : "size")
        view.style("contain-intrinsic-size", size.map { "\(WebCSS.signedPixels($0.width)) \(WebCSS.signedPixels($0.height))" })
        // A size written anew measures otherwise for the layout program placing this one, as a program's own does.
        guard size != writtenProgramSize else { return }
        writtenProgramSize = size
        // So it does for a chain above whose band or content holds this one.
        host?.placements.sizedAnew(view)
        element.parent?.web.frame?.stand()
        if let runtime = host?.runtime { element.parent?.viewsSizedAnew(in: runtime)?.native.invalidateMeasurements() }
    }

    /// `element`'s size as the browser lays its view out in a proposal of `width` and `height` - a rail measured in the
    /// height a band leaves it, a heading in the width; a layout its program sizes, as its program says.
    fileprivate static func measuring(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        guard let web = element.native as? WebElement else { return .zero }
        guard element.layoutProgram == nil, let placed = web.placedElement?.view else {
            return web.measured(width: width, height: height).size
        }
        // Offered and sized by its own stated sizes and bounds, as every host's layout child is.
        let values = element.layoutValues
        let fitted = placed.withOwnWords {
            WebRelay.fitting(placed.node, width: values.offer(width), height: values.offerHeight(height))
        }
        return values.sized(fitted)
    }
}

