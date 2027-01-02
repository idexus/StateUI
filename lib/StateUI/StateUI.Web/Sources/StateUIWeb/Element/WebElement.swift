// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The Web half of a mounted element: its DOM element and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@MainActor
final class WebElement: NativeElement {
    /// The element of the mounted tree this is the Web half of; it owns this half.
    unowned let element: MountedElement

    /// The element's view; nil for an element with none of its own.
    private(set) var view: WebDOMView?

    /// The view its layout places.
    var placedView: (any PlacedView)? { view }

    weak var host: WebRuntime?

    /// The size last written on its view as its own - its layout program's, or the chain it begins; nil before any.
    var writtenProgramSize: Size?

    /// The kinds of the user's input the view listens for already.
    var listening: Hearing = []

    /// Whether the view's size changing is followed, for a frame the tree reads.
    var observesSize = false

    /// The width the browser gave a custom layout's box when its program's size was last written for it.
    var programWidthWritten: Double?

    /// The width the browser gave the chain this inset begins as its views were last placed: what its height is asked in
    /// again as anything else of the inset turns; nil before it placed any.
    var chainWidth: Double?

    /// The page's bar at its foot, once it has shown one.
    var footBar: WebFootBar?

    /// What the bar over the page does as the edges the page's rows make turn (`showBarEdges`).
    var onBarEdges: (@MainActor () -> Void)?

    /// Two boxes in a page as large as the depths it pads by - the top's and the left's at its corner, the foot's and
    /// the right's at the other - which say what of the page is safe; made once a chain at its content asks.
    var depthBoxes: (lead: WebDOMView, trail: WebDOMView)?

    /// The physical sides a page's content ran under as the page last padded itself - top, left, bottom, right; nil
    /// before it did.
    var paddedSides: [Bool]?

    /// The scroller of this page the keys that scroll it reach, marked so on the document; nil while it has none.
    weak var keyedScroller: WebDOMView?

    /// Whether the view listens for the user's asking for its context menu.
    var listensForMenu = false
    var listensForButtonMenu = false

    /// The menu the view showed last - its context menu, or its button's - which goes as the view leaves.
    weak var menuShown: WebMenu?

    /// Whether the view listens for the keyboard coming into it and leaving it.
    var listensForFocus = false

    /// The pointers pressed on the view, for a drag or a pinch it hears.
    var press = WebPress()

    /// The pointer pressed with ⌥/Alt over the element, read as two fingers, while it is down.
    var mirroring: Int?

    /// Whether a finger made the last press on the view, whether it was let go over the view, and the run its taps
    /// make: a phone's browser clicks each tap with a count of one, so the view counts a finger's run itself, as
    /// UIKit measures a double tap.
    /// Design: docs/design/host/runtime.md#a-run-of-taps
    var pressedByFinger = false
    var fingerPressTapped = false
    var fingerTaps = TapRun(interval: .milliseconds(350), slop: 45)

    /// The hand over a layout, its fingers as the host layer reads them: past four CSS pixels along either axis it
    /// asks the layout.
    var handRecognition = HandRecognition(distance: .eachAxis(x: 4, y: 4))

    init(_ element: MountedElement, host: WebRuntime) {
        self.element = element
        self.host = host
        view = makeView()
    }

    var type: NodeType { element.type }
    var parent: WebElement? { element.parent?.web }

    var insetScroller: (any InsetScroller)? { view as? any WebPageScroller }

    var presentsView: Bool { view != nil }

    /// The view standing for the element where a window, a sheet or another arrangement holds it: its own, or for an
    /// arrangement the frame its insets stand in around it, made once and kept - as it stood, for one leaving.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    var standingView: WebDOMView? {
        guard element.lifecycle == .active else { return frame ?? view }
        guard let view, element.standsInAFrame else { return view }
        let standing = frame ?? WebArrangementFrame(around: view, of: element)
        frame = standing
        standing.stand()
        return standing
    }

    /// The frame around an arrangement; nil until it is first shown.
    private(set) var frame: WebArrangementFrame?

    /// A slider's or a stepper's value as it stands on the page, where an animation of it starts.
    func standingValue(_ property: PropertyKey) -> MemberValue? {
        if property == .scrollOffset { return (view as? WebScrollView).map { $0.offset.memberValue } }
        guard property == .value else { return nil }
        if let slider = view as? WebSliderView { return .number(slider.value) }
        return (view as? WebStepperView).map { .number($0.value) }
    }

    func animates(_ property: PropertyKey) -> Bool {
        WebTravelingProperties.presents(property, on: type)
    }

    func prepareToMove() -> (@MainActor (Bool) -> Void)? {
        guard let node = view?.node, WebRelay.beginMove(node) else { return nil }
        return { available in WebRelay.finishMove(node, available: available) }
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        // Nothing of its own changed and no child moved - a change inside a child, which the child applies: nothing
        // of the element's own is placed, read or written again.
        // Design: docs/design/platforms/web/layout.md#a-change-inside-a-child
        let still = wasDescribed && changed.isEmpty && !element.childrenNeedArranging
        if !still {
            host?.placements.beforeChange(along: layoutsUp)
            if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
            applyProperties(changed: changed)
            speakLanguage(changed: changed)
            if let view, let host {
                element.applyDrawnChildren(to: view, through: WebRegistrations.registry, in: host.runtime)
            }
            followPages(changed: changed, wasDescribed: wasDescribed)
        }
        followPlaces()
        element.configureLayoutMotion()
        if !still { arrangeChildren() }
        // A page stands against its safe area again as it or its content says another way (`standInTheSafeArea`), and
        // as a view it seeks its scroller through changes: the scroller may be another.
        if !still {
            standInTheSafeArea()
            element.roomSeekingScroller?.web.standInTheSafeArea()
        }
        // A page places content again as its ignored edges change. Design: docs/design/host/layout.md#the-safe-area
        if changed.contains(.ignoresSafeArea) {
            element.parent?.web.standInTheSafeArea()
        }
        listenForTheUser()
        offerContextMenu()
        offerButtonMenu()
        configurePopover()
        viewFrameReadersChanged()
        if let picture = view as? WebImageView, picture.onSized == nil {
            picture.onSized = { [weak self, weak picture] in
                guard let self, let host else { return }
                element.viewsSizedAnew(in: host.runtime)
                if let picture { host.placements.sizedAnew(picture) }
            }
        }
    }

    func presentFrame(_ changed: Set<PropertyKey>) {
        // A place chosen anew travels from where the children stand: read them before the browser moves any.
        if !changed.isDisjoint(with: MountedElement.placeChoiceProperties) { host?.placements.beforeChange(along: layoutsUp) }
        applyProperties(changed: changed)
        if changed.contains(.isPresented) { configurePopover() }
        if !changed.isDisjoint(with: MountedElement.sidebarMaterials), let split = view as? WebSidebarView {
            split.ground(beside: element.sidebarMaterial(over: false), over: element.sidebarMaterial(over: true))
            host?.refreshChrome()
        }
    }

    func directionChanged() {
        // The browser turns the children at once: where they stood is read first, for a turn that travels.
        host?.placements.beforeChange(along: layoutsUp)
        view?.setDirection(element.layoutDirection)
        // A page pads its physical sides again: the start its content ignores may be the other side now.
        standInTheSafeArea()
    }

    func deactivate() {
        menuShown?.takeDown()
        host?.placements.beforeChange(along: layoutsUp)
        // Drawn on as it leaves, it is dragged no more: its surface would go on taking what the page still carries.
        if element.staysDrawn, let view, view.carriesPart { view.offerDrag(.none) { _ in } }
        if !element.staysDrawn { releasePresentation() }
    }

    var closingSheet: WebSheet?

    func releasePresentation() {
        closingSheet?.close()
        closingSheet = nil
        footBar?.release()
        footBar = nil
        depthBoxes?.lead.release()
        depthBoxes?.trail.release()
        depthBoxes = nil
        view?.release()
        frame?.release()
    }

    /// A stack, a grid and a ZStack keep a child that left: its view stands out of their flow until its release.
    var keepsExits: Bool { (view as? WebLayoutView)?.keepsLeaving ?? false }

    /// A window draws its own sheets, and moves one out as it closes.
    /// Design: docs/design/platforms/web/pages.md#sheets
    var keepsClosingSheets: Bool { element.type == .window }

    /// A navigation stack draws its own pages: on a page as narrow as a phone's one popped slides out at the trailing
    /// edge as a phone's own stack moves it, and on a wider one it goes at once as the page under it returns.
    /// Design: docs/design/platforms/web/pages.md#a-stack
    var poppedPageExit: (effect: HostTransitionEffect, law: MotionLaw)? {
        guard view is WebNavigationStackView, WebRelay.narrowPage else { return nil }
        var effect = HostTransitionEffect()
        effect.outside = element.layoutDirection == .rightToLeft ? .left : .right
        return (effect, .eased(.milliseconds(350)))
    }

    /// An event the view raised, with what it carries.
    func send(_ event: EventKey, _ values: [MemberValue]) {
        guard let host else { return }
        element.send(event, values, in: host.runtime)
    }

    /// A menu's entry or a bar's item chosen (`MountedElement.chosen`).
    func choose() {
        guard let host else { return }
        element.chosen(in: host.runtime)
    }

    /// A row of a picker's group chosen (`MountedElement.chosen(_:in:)`).
    func choose(_ row: MenuOption) {
        guard let host else { return }
        element.chosen(row, in: host.runtime)
    }

    /// A value the user changed in the view, by the host layer's rule (`reportUserChange`).
    func report(_ property: PropertyKey, _ event: EventKey?, _ value: MemberValue) {
        guard let host else { return }
        element.reportUserChange(property, event, value, in: host.runtime)
    }
}

extension MountedElement {
    /// This element's Web half.
    var web: WebElement { native as! WebElement }
}
