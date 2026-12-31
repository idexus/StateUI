// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The native view: made, and given the element's properties.
extension AppKitElement {
    func makeView() -> NSView? {
        if element.isDrawnByParent(in: AppKitRegistrations.registry) || element.isViewless { return nil }
        if let registered = AppKitRegistrations.registry.makeView(
            for: type,
            sending: { [weak self] event, values in self?.send(event, values) },
            reporting: { [weak self] property, event, value in self?.report(property, event, value) },
            made: element.made
        ) {
            // A picture crosses as a file NAME, and the files are the
            // runtime's: it holds the resource directory and the cache over
            // it. A registration is made once for the process and has no
            // runtime to ask, so a view that draws pictures is given the way
            // to resolve one here, where it is made.
            if let drawing = (registered as? any AppKitPictureResolving)
                ?? (registered.standingControl as? any AppKitPictureResolving) {
                drawing.picture = { [weak self] picture in self?.host?.image(picture) }
            }

            return registered
        }

        switch type {
        case .application, .scene, .window:
            return nil

        case .page, .popover:
            let page = AppKitPageView()
            page.translatesAutoresizingMaskIntoConstraints = true
            return page

        case .sheet, .overlay, .toolbarGroup, .menuBar, .contextMenu,
             .menu, .menuItem, .menuToggle,
             .textSpans, .textSpan:
            return nil

        case .navigationStack:
            return AppKitNavigationStackView()

        case .tabView:
            return AppKitTabView()

        case .sidebarView:
            return AppKitSidebarView()

        case .itemsView:
            guard let host else { return nil }
            return AppKitItemsView(holders: ItemHolders(element, in: host.runtime), reducesMotion: { [weak host] in
                host?.runtime.reducesMotion() ?? false
            })

        case .zStack, .layout, .safeAreaInset:
            let layers = AppKitZStackView()
            layers.isCustomLayout = type == .layout
            if type != .layout { layers.chainElement = element }
            layers.programSize = element.programSize
            if type == .layout {
                layers.placementInRoom = element.placementInRoom
                layers.onLaidOut = { [weak self] in
                    guard let self, let host else { return }
                    element.viewsSizedAnew(in: host.runtime)
                }
            }
            return layers


        case .scrollView:
            let scroll = AppKitScrollView()
            scroll.onOffsetChanged = { [weak self] old, new in
                self?.scrolled(from: old, to: new)
            }
            scroll.onScrollStopped = { [weak self] in self?.scrollStopped() }
            scroll.onFramesWanted = { [weak self, weak scroll] in
                guard let scroll else { return }
                self?.host?.runtime.frames.serve(scroll, order: Int64(truncatingIfNeeded: self?.element.mount ?? 0))
            }
            return scroll

        case .text:
            return AppKitTextView()

        case .toolbarButton, .toolbarToggle:
            // The window's toolbar makes the native item; see refreshVisiblePageChrome.
            return nil

        default:
            return AppKitUnsupportedView(type)
        }
    }

    func applyProperties(changed: Set<PropertyKey>) {
        guard let view else { return }

        if !changed.subtracting(element.ownPlacementProperties).isSubset(of: MountedElement.unmeasuredProperties) {
            view.invalidateMeasurements()
        }

        applyVisibility()
        // An arrangement's background is its pages': each that says none stands on it.
        for page in element.pagesGroundedAnew(by: changed) {
            (page.native as? AppKitElement)?.applyProperties(changed: [.background])
        }
        if let scroll = view as? AppKitScrollView {
            scroll.boxBackground = paintedColor(value(.background))
        } else if !(view is AppKitTravelingLayout), !AppKitRegistrations.drawOwnBackground.contains(type) {
            view.wantsLayer = true
            if let background = element.drawnBackground, background != .nothing {
                if backgroundBeforeOverride == nil { backgroundBeforeOverride = .some(view.layer?.backgroundColor) }
                view.layer?.backgroundColor = paintedColor(background)?.cgColor
            } else if let original = backgroundBeforeOverride {
                view.layer?.backgroundColor = original
                backgroundBeforeOverride = nil
            }
            if let page = view as? AppKitPageView {
                let painted = AppKitBrush(HostMaterial(element.drawnBackground).painted)
                page.gradient = painted.brush.isGradient ? painted : AppKitBrush()
            }
        }

        // A family the registry realizes takes its own members there, each read
        // as this element presents it; the arms below are the families this
        // host applies itself.
        let taken = AppKitRegistrations.registry.apply(changed, to: view, presenting: element)
        if changed.contains(.isEnabled), !taken.contains(.isEnabled) {
            // A view that is no control tells assistive technology whether it answers; its hand is the host layer's.
            view.setAccessibilityEnabled(element.presented(.isEnabled)?.bool ?? true)
        }

        if let split = view as? AppKitSidebarView {
            // THE VALUE IS THE REGISTRY'S; THIS REPORT IS THE HOST'S. A change
            // the user makes walks into the first child's page lifetime,
            // which no contract describes, so the closure stays here.
            split.onPresentationChanged = { [weak self] presented in self?.sidebarShown(presented) }
        }

        if let layers = view as? AppKitZStackView {
            layers.takeLocalValues(element.whole(ZStackContract.localDropScope.token) != nil)
            layers.refusesLocalValue = LocalDropAnswer.refuses(element.bool(ZStackContract.localDropRefused.token))
            layers.placements = element.placements
            layers.padding = element.insets(.padding)
        }

        if let layout = view as? AppKitTravelingLayout {
            layout.box.apply(
                background: element.drawnBackground, stroke: value(BorderElementContract.stroke.token),
                lineWidth: value(BorderElementContract.lineWidth.token)?.number, shape: value(.shape),
                clips: value(.clipsContent)?.bool ?? false, to: layout)
        }

        let minimumWidth = requested(VisualElementContract.minimumWidth.token)
        let minimumHeight = requested(VisualElementContract.minimumHeight.token)
        let maximumWidth = requested(VisualElementContract.maximumWidth.token).map { max($0, minimumWidth ?? 0) }
        let maximumHeight = requested(VisualElementContract.maximumHeight.token).map { max($0, minimumHeight ?? 0) }
        widthConstraint = reconciledConstraint(
            widthConstraint,
            value: requested(VisualElementContract.width.token).map {
                CGFloat(ExtentArithmetic.bounded(Double($0), minimum: minimumWidth.map(Double.init),
                    maximum: maximumWidth.map(Double.init)))
            },
            make: { view.widthAnchor.constraint(equalToConstant: $0).stated })
        heightConstraint = reconciledConstraint(
            heightConstraint,
            value: requested(VisualElementContract.height.token).map {
                CGFloat(ExtentArithmetic.bounded(Double($0), minimum: minimumHeight.map(Double.init),
                    maximum: maximumHeight.map(Double.init)))
            },
            make: { view.heightAnchor.constraint(equalToConstant: $0).stated })
        minimumWidthConstraint = reconciledConstraint(
            minimumWidthConstraint,
            value: minimumWidth,
            make: { view.widthAnchor.constraint(greaterThanOrEqualToConstant: $0).stated })
        minimumHeightConstraint = reconciledConstraint(
            minimumHeightConstraint,
            value: minimumHeight,
            make: { view.heightAnchor.constraint(greaterThanOrEqualToConstant: $0).stated })
        maximumWidthConstraint = reconciledConstraint(
            maximumWidthConstraint,
            value: maximumWidth,
            make: { view.widthAnchor.constraint(lessThanOrEqualToConstant: $0).stated })
        maximumHeightConstraint = reconciledConstraint(
            maximumHeightConstraint,
            value: maximumHeight,
            make: { view.heightAnchor.constraint(lessThanOrEqualToConstant: $0).stated })

        // A button's room, a toggle's button's too - a check box draws its own control.
        if let button = view as? AppKitButtonView, button.contentLayout != nil {
            // A button holding content measures its padding with its content, which comes after its values.
            (button.cell as? AppKitButtonCell)?.padding = value(.padding) != nil ? nativeInsets(.padding) : NSEdgeInsetsZero
            button.invalidateMeasurements()
            buttonWidthConstraint?.isActive = false
            buttonWidthConstraint = nil
            buttonHeightConstraint?.isActive = false
            buttonHeightConstraint = nil
        } else if let button = view as? NSButton, !(button is AppKitCheckBoxView), value(.padding) != nil {
            let padding = nativeInsets(.padding)
            (button.cell as? AppKitButtonCell)?.padding = padding
            let intrinsic = button.intrinsicContentSize
            buttonWidthConstraint = reconciledConstraint(
                buttonWidthConstraint,
                value: intrinsic.width + padding.left + padding.right,
                make: {
                    let constraint = button.widthAnchor.constraint(
                        greaterThanOrEqualToConstant: $0)
                    constraint.priority = .defaultHigh
                    return constraint
                })
            buttonHeightConstraint = reconciledConstraint(
                buttonHeightConstraint,
                value: intrinsic.height + padding.top + padding.bottom,
                make: {
                    let constraint = button.heightAnchor.constraint(
                        greaterThanOrEqualToConstant: $0)
                    constraint.priority = .defaultHigh
                    return constraint
                })
        } else {
            (view as? NSButton).flatMap { $0.cell as? AppKitButtonCell }?.padding = NSEdgeInsetsZero
            buttonWidthConstraint?.isActive = false
            buttonWidthConstraint = nil
            buttonHeightConstraint?.isActive = false
            buttonHeightConstraint = nil
        }

        drawing?.own = element.drawingTransform
        if changed.contains(.tooltip) { view.toolTip = string(.tooltip) }
        // Last, so the words meet the control as configured above - a text
        // field may just have swapped in a password field.
        applyAccessibility(to: view)
    }

    /// Keeps the native constraint identity stable while a host channel moves
    /// its constant. Creating and tearing down the Auto Layout graph on every
    /// display frame is both unnecessary work and visible as uneven motion.
    func reconciledConstraint(
        _ existing: NSLayoutConstraint?,
        value: CGFloat?,
        make: (CGFloat) -> NSLayoutConstraint
    ) -> NSLayoutConstraint? {
        guard let value else {
            existing?.isActive = false
            return nil
        }

        if let existing {
            existing.constant = value
            return existing
        }

        let constraint = make(value)
        constraint.isActive = true
        return constraint
    }

    /// Resolves an image-valued property through the host's resource policy.
    func image(_ property: PropertyKey) -> NSImage? {
        HostPicture(value(property)).flatMap { host?.image($0) }
    }

    func enumeration(_ property: PropertyKey) -> Int32? {
        value(property)?.enumeration
    }

    /// A text's words: its spans as runs over the label's own look (`MountedElement.textRuns`), else its own words
    /// in its case.
    /// Design: docs/design/host/tree.md#runs-of-words
    func attributedLabelText() -> NSAttributedString {
        let look = element.textLook
        let fallbackFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let labelCase = value(.textCase)?.enumeration.flatMap(TextCase.init(rawValue:)) ?? .none
        let runs = element.textRuns ?? [TextRun(text: labelCase.applied(to: string(.text) ?? ""), look: TextLook())]
        let result = NSMutableAttributedString()
        for run in runs {
            let runLook = run.look.over(look)
            let font = appKitFont(runLook, fallback: fallbackFont)
            result.append(NSAttributedString(
                string: run.text, attributes: appKitAttributes(runLook, font: font, fallbackColor: .labelColor)))
        }
        return result
    }

    /// The most lines a text's words stand on, by the host layer's rule; none for no bound.
    func maximumLines() -> Int {
        lineBreak.lines(maximum: element.whole(.maximumLines)) ?? 0
    }

    func color(_ property: PropertyKey) -> NSColor? {
        value(property).flatMap(nsColor)
    }

    func image(named name: String) -> NSImage? {
        host?.image(named: name)
    }

    func transformComponents(_ property: PropertyKey) -> [Double]? {
        guard let components = value(property)?.values, components.count == 6 else {
            return nil
        }

        let numbers = components.compactMap(\.number)
        return numbers.count == components.count ? numbers : nil
    }

    /// `property`'s insets as a native control is padded by them: left and right by the element's direction.
    /// Design: docs/design/host/layout.md#right-to-left
    func nativeInsets(_ property: PropertyKey) -> NSEdgeInsets {
        let sides = element.insets(property).sides(in: element.layoutDirection)
        return NSEdgeInsets(top: sides.top, left: sides.left, bottom: sides.bottom, right: sides.right)
    }

    /// A negative request is StateUI's explicit "measure me" sentinel. Keep
    /// it out of both Auto Layout and the frame-based layout algorithms so the
    /// native control's fitting size remains authoritative.
    func requested(_ property: PropertyKey) -> CGFloat? {
        guard let value = number(property), value.isFinite, value >= 0 else { return nil }
        return CGFloat(value)
    }

    /// How the element's words break, as the tree says; word wrapping where it says nothing.
    var lineBreak: LineBreak {
        enumeration(.lineBreak).flatMap(LineBreak.init(rawValue:)) ?? .wordWrap
    }
}

extension NSLineBreakMode {
    /// AppKit's break for StateUI's.
    init(_ breaking: LineBreak) {
        self = switch breaking {
        case .noWrap: .byClipping
        case .wordWrap: .byWordWrapping
        case .characterWrap: .byCharWrapping
        case .headTruncation: .byTruncatingHead
        case .tailTruncation: .byTruncatingTail
        case .middleTruncation: .byTruncatingMiddle
        }
    }
}

extension NSLayoutConstraint {
    /// A size the tree states, for a native measurement to read: just short of required, since a layout of StateUI's
    /// places the view by its frame, whose own constraints stand over it before the first layout gives that frame.
    /// Design: docs/design/platforms/appkit/views.md#a-stated-size
    fileprivate var stated: NSLayoutConstraint {
        priority = NSLayoutConstraint.Priority(999)
        return self
    }
}
#endif
