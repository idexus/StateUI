// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The AppKit half of a mounted element: its native view and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@MainActor
final class AppKitElement: NSObject, NativeElement {
    /// The element of the mounted tree this is the AppKit half of; it owns this half.
    unowned let element: MountedElement
    private(set) var view: NSView?

    /// How StateUI draws the view over the frame AppKit gives it.
    var drawing: AppKitViewDrawing?

    weak var host: AppKitRuntime?
    let core = CoreLink()
    var widthConstraint: NSLayoutConstraint?
    var heightConstraint: NSLayoutConstraint?
    var minimumWidthConstraint: NSLayoutConstraint?
    var minimumHeightConstraint: NSLayoutConstraint?
    var maximumWidthConstraint: NSLayoutConstraint?
    var maximumHeightConstraint: NSLayoutConstraint?
    var buttonWidthConstraint: NSLayoutConstraint?
    var buttonHeightConstraint: NSLayoutConstraint?
    var observesFrame = false
    var frameObservedViews: [NSView] = []

    /// Whether a layout of StateUI's has placed the view.
    var isPlaced = false

    var tapRecognizer: AppKitTapRecognizer?
    var pressRecognizer: AppKitPressRecognizer?
    var longPressRecognizer: AppKitLongPressRecognizer?
    var panRecognizer: AppKitPanRecognizer?
    var handReader: AppKitHandReader?
    var pinchRecognizer: AppKitPinchRecognizer?
    var rotationRecognizer: AppKitRotationRecognizer?
    var mirroredRecognizer: AppKitMirroredRecognizer?
    var pointerRecognizer: AppKitPointerRecognizer?
    var dragSource: AppKitDragSource?
    var accessibilityDefaults: (
        isElement: Bool,
        role: NSAccessibility.Role?
    )?
    var accessibilityThroughCell: Bool?
    /// Whether the element said a value for assistive technology, which then stands over its view's own.
    var accessibilityValueSaid = false
    /// Whether the element offered a screen reader actions, which then stand in place of its view's own.
    var accessibilityActionsSaid = false
    var platformMenuItem: NSMenuItem?
    /// A picker's rows in a menu, an item each, for the version of its options they show.
    var platformOptionItems: (version: Int, items: [NSMenuItem]) = (0, [])
    /// The popover this element is, while it has been shown.
    var shownPopover: AppKitPopover?

    init(_ element: MountedElement, host: AppKitRuntime) {
        self.element = element
        self.host = host
        super.init()

        view = makeView()
        if let view { Self.views.add(view) }
        drawing = view.map { AppKitViewDrawing($0) }
    }

    /// The views made for elements, held weakly: what outlives its element stays counted.
    private static let views = NSHashTable<NSView>.weakObjects()

    /// How many views made for elements are alive - what the tally writes and a test counts to see each let go. The
    /// array AppKit hands back is drained at once, so counting holds no view.
    static var liveViewCount: Int { autoreleasepool { views.allObjects.count } }

    func prepareToMove() -> (@MainActor (Bool) -> Void)? {
        guard let view, let window = view.window, let responder = window.firstResponder,
              AppKitFocus.holds(view, responder) else { return nil }
        return { [weak window, weak view, weak responder] available in
            guard available, let window, let view, let responder, view.window === window,
                  !view.isHiddenOrHasHiddenAncestor, window.firstResponder !== responder else { return }
            window.makeFirstResponder(responder)
        }
    }

    // MARK: - The element's tree, read through its mounted element

    var id: ElementID { element.id }
    var type: NodeType { element.type }
    var mount: UInt64 { element.mount }
    var parent: AppKitElement? { element.parent?.appKit }
    var children: [AppKitElement] { element.children.map(\.appKit) }
    var events: [EventKey: Int32] { element.events }
    var driven: [PropertyKey: HostStateAttachment] { element.driven }
    var layoutMotion: HostLayoutMotion? { element.layoutMotion }
    func value(_ property: PropertyKey) -> MemberValue? { element.value(property) }
    func resolvedValue(_ property: PropertyKey) -> MemberValue? { element.resolvedValue(property) }
    func string(_ property: PropertyKey) -> String? { element.string(property) }
    func name(_ property: PropertyKey) -> String? { element.name(property) }
    func number(_ property: PropertyKey) -> Double? { element.number(property) }
    func bool(_ property: PropertyKey) -> Bool? { element.bool(property) }
    func handler(_ event: EventKey) -> Int32? { element.handler(event) }

    // MARK: - The native half's part in a patch

    var insetScroller: (any InsetScroller)? { view as? any AppKitPageScroller }

    var presentsView: Bool { view != nil }

    func standingValue(_ property: PropertyKey) -> MemberValue? {
        if type == .window, let value = host?.standingWindowValue(for: self, property: property) {
            return value
        }

        switch (type, property) {
        case (_, .opacity):
            return .number(Double(view?.alphaValue ?? 1))
        case (.slider, .value):
            return (view?.standingControl as? AppKitSliderView).map { .number($0.doubleValue) }
        case (.stepper, .value):
            return (view?.standingControl as? AppKitStepperView).map { .number($0.doubleValue) }
        case (_, .scrollOffset):
            return (view as? AppKitScrollView).map { Point($0.offset).memberValue }
        case (.progressBar, .progress):
            return (view as? AppKitProgressBarView).map { .number($0.doubleValue) }
        default:
            return nil
        }
    }

    func animates(_ property: PropertyKey) -> Bool {
        TravelingProperties.presents(property, on: type)
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
        // A page's content standing against the safe area otherwise: its window and a sidebar view's
        // panes lay their content again.
        if changed.contains(.ignoresSafeArea) {
            view?.window?.contentView?.needsLayout = true
            var holder = view?.superview
            while let each = holder {
                (each as? AppKitPaneView)?.needsLayout = true
                holder = each.superview
            }
        }
        applyProperties(changed: changed)
        speakLanguage(changed: changed)
        if let view, let host { element.applyDrawnChildren(to: view, through: AppKitRegistrations.registry, in: host.runtime) }
        configureContextMenu()
        configureButtonMenu()
        configureGestures()
        configureLayoutMotion()
        arrangeChildren()
        configurePopover()
        viewFrameReadersChanged()
    }

    func deactivate() {
        releaseNativeAttachments()
    }

    /// A stack, a grid and a ZStack keep a child that left: their subviews are what the tree presents.
    /// Design: docs/design/platforms/appkit/views.md#a-view-kept-as-it-leaves
    var keepsExits: Bool {
        view is AppKitStackView || view is AppKitGridView || view is AppKitZStackView || view is AppKitSplitView
    }

    /// Crosses a change of visibility by the host layer's rule - out, fading and then hidden, deaf to input
    /// meanwhile; back from where it stands; in from nothing - and as a fade out ends, the layout that places the
    /// element closes over it the way a patch moves its children.
    func crossVisibility() {
        guard view != nil else { return }
        element.crossVisibility(self, closingIn: (view?.superview as? AppKitTravelingLayout)?.places)
    }

    /// Shows, hides and fades the view as the tree says - kept visible and
    /// deaf to input while it fades out.
    func applyVisibility() {
        guard let view else { return }
        view.isHidden = !element.standsShown
        view.alphaValue = value(.opacity)?.number ?? 1
        let ignores = element.ignoresInput
        if let hitTestView = view as? AppKitPanelView {
            // The whole view and its children, or only its own empty area.
            hitTestView.applyInputTransparency(
                ignores || value(.letsInputThrough)?.bool == true, cascades: ignores)
        } else {
            AppKitIgnoredInput.set(view, ignores: ignores)
        }
    }

    func releaseNativeAttachments() {
        (view as? AppKitTextEditorView)?.forgetUndo()
        shownPopover?.close()
        shownPopover = nil
        if observesFrame {
            NotificationCenter.default.removeObserver(
                self, name: NSView.frameDidChangeNotification, object: nil)
            NotificationCenter.default.removeObserver(
                self, name: NSView.boundsDidChangeNotification, object: nil)
            frameObservedViews.removeAll()
            observesFrame = false
        }

        let recognizers: [NSGestureRecognizer?] = [
            tapRecognizer, pressRecognizer, panRecognizer, pinchRecognizer, rotationRecognizer, mirroredRecognizer,
        ]
        for recognizer in recognizers.compactMap({ $0 }) {
            view?.removeGestureRecognizer(recognizer)
        }
        tapRecognizer = nil
        pressRecognizer = nil
        panRecognizer = nil
        pinchRecognizer = nil
        rotationRecognizer = nil
        mirroredRecognizer = nil
        pointerRecognizer?.detach()
        pointerRecognizer = nil


    }


    /// Hands a layout what its children travel under, and tells it a patch
    /// reached it: its next arrangement places what the patch changed.
    ///
    /// Only a patch says so. A frame the display cycle presents arranges the
    /// same children in a room that is moving, and they follow it.
    func configureLayoutMotion() {
        guard let layout = view as? AppKitTravelingLayout else { return }
        layout.places.travelingLayouts = host?.runtime.travelingLayouts
        layout.places.layoutMotion = layoutMotion
        layout.places.patchArrived()
    }

    /// Whether this element may come moving as it is given its first place, by the host layer's rule.
    var entersMoving: Bool {
        view != nil && element.entersMoving(presentsOpacity: TravelingProperties.presents(.opacity, on: type))
    }

    /// Brings this element in as it is given its first place, by the host layer's rule.
    func enter(_ entry: LayoutEntry) {
        guard entersMoving else { return }
        element.enter(self, as: entry, presentsOpacity: TravelingProperties.presents(.opacity, on: type))
    }

    /// Presents one display frame of this element's own changed properties.
    func presentFrame(_ properties: Set<PropertyKey>) {
        applyProperties(changed: properties)
        if properties.contains(.isPresented) { configurePopover() }
    }

}

extension MountedElement {
    /// This element's AppKit half.
    var appKit: AppKitElement { native as! AppKitElement }
}

/// A view fades by its showing and its opacity, as the host layer's visibility rule moves them.
extension AppKitElement: FadingView {
    var isShown: Bool { view?.isHidden == false }
    var opacity: Double { Double(view?.alphaValue ?? 1) }

    func setShown(_ shown: Bool) {
        applyVisibility()
    }

    func setOpacity(_ opacity: Double) {
        view?.alphaValue = opacity
    }

    func setIgnoresInput(_ ignores: Bool) {
        applyVisibility()
    }
}
#endif
