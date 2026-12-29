// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The view: made, and given the element's properties - a registered element's by its registration, what every view
/// takes here, by the host layer's reading of it.
extension UIKitElement {
    func makeView() -> UIView? {
        let view = makeOwnView()
        (view as? UIKitRefreshing)?.refresh.onPulled = { [weak self] in self?.pulled() ?? false }
        return view
    }

    private func makeOwnView() -> UIView? {
        if type == .itemsView, let host {
            return UIKitItemsView(holders: ItemHolders(element, in: host.runtime), reducesMotion: { [weak host] in
                host?.runtime.reducesMotion() ?? false
            })
        }
        if element.isDrawnByParent(in: UIKitRegistrations.registry) || element.isViewless { return nil }
        if let registered = UIKitRegistrations.registry.makeView(
            for: type,
            sending: { [weak self] event, values in self?.send(event, values) },
            reporting: { [weak self] property, event, value in self?.report(property, event, value) },
            made: element.made
        ) {
            if let scroll = registered as? UIKitScrollView { follow(scroll) }
            return registered
        }
        guard !UIKitRegistrations.registry.showsUnsupported(type) else { return UIKitUnsupportedView(type) }
        let single = UIKitSingleChildView()
        // An overlay lets a touch beside what it holds through to the page under it.
        single.passesBeside = type == .overlay
        return single
    }

    func applyProperties(changed: Set<PropertyKey>) {
        // An arrangement's background is its pages': each that says none stands on it.
        let grounded = element.pagesGroundedAnew(by: changed) { arrangement in
            // The insets around it stand on their pages' ground. Design: docs/design/host/pages.md#a-pages-ground
            if let frame = arrangement.uiKit.container, frame.isViewLoaded { frame.showGround() }
        }
        for page in grounded { (page.native as? UIKitElement)?.applyProperties(changed: [.background]) }
        guard let view else {
            if !changed.isDisjoint(with: MountedElement.arrangedProperties) { parent?.invalidateMeasurements() }
            return
        }

        ProgramWrite.perform {
            let taken = UIKitRegistrations.registry.apply(changed, to: view, presenting: element)

            let own = changed.subtracting(taken)
            for property in own {
                switch property {
                case .opacity: drawing?.ownOpacity = element.number(.opacity) ?? 1
                case .isVisible: view.isHidden = !element.standsShown
                // A view that is no control tells VoiceOver whether it answers; its hand is the host layer's.
                case .isEnabled:
                    let target = (view as? UIKitAccessibilityPresenting)?.presentedControl ?? view
                    let traits = target.accessibilityTraits
                    target.accessibilityTraits = element.presented(.isEnabled)?.bool == false
                        ? traits.union(.notEnabled) : traits.subtracting(.notEnabled)
                // Ignored, the view and all in it are passed over: a touch goes to what is under it.
                case .ignoresInput: view.isUserInteractionEnabled = !element.ignoresInput
                case .background:
                    view.backgroundColor = HostMaterial(element.drawnBackground).painted.flatMap(UIColor.init(stateUI:))
                    (controller as? UIKitPageController)?.showBackground()
                default: break
                }
            }
            if !own.isDisjoint(with: MountedElement.transformProperties) { drawing?.own = element.drawingTransform }
            if let sized = view as? any UIKitSizedByItself, sized.onSized == nil {
                sized.onSized = { [weak self] in self?.invalidateMeasurements() }
            }
            if let layers = view as? UIKitZStackView {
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

    /// Forgets what this element's layout and every one around it measured, and lays them out again - up to an
    /// ItemsView's entry, whose cell measures it again (`MountedElement.measuredUpward`).
    /// Design: docs/design/host/layout.md#measured-once
    func invalidateMeasurements() {
        let walk = element.measuredUpward()
        for each in walk.layouts {
            (each.uiKit.view as? UIKitLayoutView)?.forgetMeasurements()
            (each.uiKit.view as? UIKitLabelButton)?.forgetContentMeasurements()
            each.uiKit.view?.setNeedsLayout()
            // An arrangement's insets stand in its container, no element's view: it allocates their bands again.
            each.uiKit.container?.viewIfLoaded?.setNeedsLayout()
        }
        if let entry = walk.entry {
            (entry.parent?.uiKit.view as? UIKitItemsView)?.remeasure(entry)
            return
        }
        view?.window?.rootViewController?.view.setNeedsLayout()
    }
}

extension UIKitElement {
    /// What VoiceOver meets of the view, by the host layer's rule - its words and taps as they stand now.
    func applyAccessibility() {
        guard let view else { return }
        let target = (view as? UIKitAccessibilityPresenting)?.presentedControl ?? view
        let words = element.accessibilityDescription
        target.accessibility(words, holdingNoChildren: !element.holdsShownElements, wasSaid: accessibilityPresenceSaid)
        accessibilityPresenceSaid = words.presence != nil
        (view as? UIKitSwitchView)?.authoredLabel = words.label
        // A kind said stands in place of the view's own kind, and a value said over its own: unsaid again, the view's
        // own come back.
        if let role = words.role {
            if !accessibilityKindSaid { accessibilityOwnKind = target.accessibilityTraits.intersection(Self.kinds) }
            target.accessibilityTraits = target.accessibilityTraits.subtracting(Self.kinds)
                .union(Self.accessibilityTrait(role))
        } else if accessibilityKindSaid {
            target.accessibilityTraits = target.accessibilityTraits.subtracting(Self.kinds)
                .union(accessibilityOwnKind ?? [])
        }
        accessibilityKindSaid = words.role != nil
        if words.value != nil || accessibilityValueSaid { target.accessibilityValue = words.value }
        accessibilityValueSaid = words.value != nil
        if let authoring = target as? UIKitAccessibilityAuthoring {
            authoring.authored.kind = words.role.map(Self.accessibilityTrait)
            authoring.authored.value = words.value
        }
        applyReaderActions(words, to: target)
    }

    /// The actions VoiceOver offers on the view, and its steps of a view StateUI draws that says it is adjustable -
    /// each heard by the host layer's rule.
    /// Design: docs/design/platforms/uikit/controls.md#accessibility
    private func applyReaderActions(_ description: AccessibilityDescription, to target: UIView) {
        let heard: (HeardInput) -> Bool = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        if !description.actions.isEmpty || accessibilityActionsSaid {
            target.accessibilityCustomActions = description.actions.isEmpty ? nil : description.actions.map { name in
                UIAccessibilityCustomAction(name: name) { _ in heard(.accessibilityAction(name)) }
            }
        }
        accessibilityActionsSaid = !description.actions.isEmpty
        (target as? UIKitSteppable)?.stepAction = description.role == .adjustable
            ? { step in _ = heard(.accessibilityAdjustment(step)) }
            : nil
    }

    /// The traits saying what kind of thing a view is.
    static let kinds: UIAccessibilityTraits = [.button, .toggleButton, .adjustable, .link, .image, .staticText]

    /// UIKit's trait for a kind the element says it is.
    static func accessibilityTrait(_ role: AccessibilityRole) -> UIAccessibilityTraits {
        switch role {
        case .button: .button
        case .toggle: .toggleButton
        case .adjustable: .adjustable
        case .link: .link
        case .image: .image
        case .text: .staticText
        }
    }
}

extension UIView {
    /// The element's words for assistive technology, as VoiceOver reads a view's: what the tree no longer says falls back to
    /// the view's own. Whether it is met is UIKit's to answer while the tree says nothing of it, and `wasSaid` once it says
    /// nothing again as UIKit has its kind (`isMetByItsKind`). A view `holdingNoChildren` of the tree's -
    /// a picker, a spinner - is one thing to the user, so hidden it hides the parts UIKit offers VoiceOver inside it.
    /// Design: docs/design/platforms/uikit/controls.md#accessibility
    func accessibility(_ description: AccessibilityDescription, holdingNoChildren: Bool, wasSaid: Bool) {
        accessibilityIdentifier = description.identifier
        accessibilityLabel = description.label
        accessibilityHint = description.hint
        if isNamedAsAGroup { accessibilityContainerType = description.label == nil ? .none : .semanticGroup }
        // Written only where it turns: what is written stands over the traits UIKit works out as the control changes.
        if description.headingLevel > 0 {
            accessibilityTraits.insert(.header)
        } else if accessibilityTraits.contains(.header) {
            accessibilityTraits.remove(.header)
        }
        let hidesItsElements = description.presence == .hiddenWithContents
            || (description.presence == .hidden && holdingNoChildren)
        accessibilityElementsHidden = hidesItsElements
        // A view answering with what the tree says keeps UIKit's own answer untouched beneath it.
        guard let authoring = self as? UIKitAccessibilityAuthoring else {
            if !isMetByItsParts, description.presence != nil || wasSaid {
                isAccessibilityElement = description.isElement(standing: isMetByItsKind)
            }
            return
        }
        authoring.authored.label = description.label
        authoring.authored.hint = description.hint
        authoring.authored.isHeading = description.headingLevel > 0
        authoring.authored.isElement = description.presence.map { $0 == .element }
        authoring.authored.hidesItsElements = hidesItsElements
    }

    /// Whether VoiceOver meets this control by its parts, one by one - a stepper's two buttons, a row of choices, a date and
    /// its time, a split button's words and arrow: a word said of it names it, and would hide them made it one element.
    /// Design: docs/design/platforms/uikit/controls.md#accessibility
    var isMetByItsParts: Bool {
        self is UIDatePicker || self is UIStepper || self is UIKitChoosing && !(self is UIButton)
            || (self as? UIKitButtonView)?.isSplit == true
    }

    /// Whether VoiceOver meets a view of this kind as UIKit has it: a control, a text view and what shows work; no other view.
    var isMetByItsKind: Bool {
        !isMetByItsParts
            && (self is UIControl || self is UITextView || self is UIProgressView || self is UIActivityIndicatorView)
    }

    /// Whether VoiceOver speaks this control's name as it comes to its parts, which do not say it: a row of choices, a date
    /// and its time. A stepper's buttons and a split button's words carry it.
    private var isNamedAsAGroup: Bool { self is UIDatePicker || self is UIKitChoosing && !(self is UIButton) }
}

extension UIColor {
    /// A StateUI color: four sRGB channels, drawn in sRGB exactly; nil for a value that is no color.
    convenience init?(stateUI value: MemberValue) {
        guard let color = value.fractions else { return nil }
        self.init(red: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }
}
#endif
