// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The Android half of a mounted element: its native view and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@MainActor
final class AndroidElement: NativeElement {
    /// The element of the mounted tree this is the Android half of; it owns this half.
    unowned let element: MountedElement

    /// The element's view; nil for an element drawn by its parent's, or none.
    private(set) var view: AndroidView?

    /// The view its layout places.
    var placedView: (any PlacedView)? { view }

    weak var host: AndroidRuntime?

    /// Whether a text shows its spans' runs rather than its own words.
    var hasRuns = false

    /// A menu item's or an action's place among the items of the menu it last stood in - its Android item's id,
    /// less one.
    var menuPlace: Int?
    /// The places a picker's rows stand at in the menu last written, in order.
    var menuRowPlaces: [Int] = []

    init(_ element: MountedElement, host: AndroidRuntime) {
        self.element = element
        self.host = host
        view = makeView()
    }

    // MARK: - The element's tree, read through its mounted element

    var type: NodeType { element.type }
    var parent: AndroidElement? { element.parent?.android }
    var children: [AndroidElement] { element.children.map(\.android) }
    /// The children it places, an anchor's in the anchor's place.
    var arranged: [AndroidElement] { element.arrangedChildren.map(\.android) }
    func value(_ property: PropertyKey) -> MemberValue? { element.value(property) }

    // MARK: - The native half's part in a patch

    var insetScroller: (any InsetScroller)? { view as? any InsetScroller }

    var presentsView: Bool { view != nil }

    /// The view standing for the element where a window, a sheet or another arrangement holds it: its own, or for an
    /// arrangement holding insets the frame they stand in around it, made once and kept.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    var standingView: AndroidView? {
        guard let arrangement = view as? AndroidLayoutView, element.standsInAFrame else { return view }
        let standing = frame ?? AndroidArrangementFrame(around: arrangement, of: element)
        frame = standing
        standing.direction = element.layoutDirection
        standing.holdChildren()
        return standing
    }

    /// The frame around an arrangement holding insets; nil until it holds any.
    private(set) var frame: AndroidArrangementFrame?

    func standingValue(_ property: PropertyKey) -> MemberValue? {
        switch (type, property) {
        case (_, .opacity): view.map { .number($0.opacity) }
        case (.slider, .value): (view as? AndroidSliderView).map { .number($0.value) }
        case (.stepper, .value): (view as? AndroidStepperView).map { .number($0.value) }
        case (_, .scrollOffset): (view as? AndroidScrollView).map { $0.offset.memberValue }
        default: nil
        }
    }

    func animates(_ property: PropertyKey) -> Bool {
        TravelingProperties.presents(property, on: type)
    }

    func prepareToMove() -> (@MainActor (Bool) -> Void)? {
        guard let view, let local = Java.callObject(view.outermost, JavaAPI.findFocus) else { return nil }
        let focused = JavaObject(local)
        return { available in
            if available && !Java.callBool(focused.reference, JavaAPI.hasFocus) {
                _ = Java.callBool(focused.reference, JavaAPI.requestFocus)
            }
        }
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        AndroidDisplacedFocus.working { apply(changed: changed, wasDescribed: wasDescribed) }
    }

    private func apply(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
        if !wasDescribed, type == .page { paintBackground() }
        applyProperties(changed: changed)
        speakLanguage(changed: changed)
        if let view, let host { element.applyDrawnChildren(to: view, through: AndroidRegistrations.registry, in: host.runtime) }
        configureGestures()
        view?.setFocusChanged(element.handler(.isFocusedChanged) == nil ? nil : { [weak self] focused in
            self?.send(.isFocusedChanged, [.bool(focused)])
        })
        element.configureLayoutMotion()
        arrangeChildren()
        arrangePages(changed: changed)
        configureContextMenu()
        configureButtonMenu()
        configurePopover()
        viewFrameReadersChanged()
    }

    func presentFrame(_ changed: Set<PropertyKey>) {
        AndroidDisplacedFocus.working { present(changed) }
    }

    private func present(_ changed: Set<PropertyKey>) {
        applyProperties(changed: changed)
        if changed.contains(.isPresented) { configurePopover() }
        if !changed.isDisjoint(with: MountedElement.sidebarMaterials) { groundSidebar() }
        if changed.contains(.showsSidebarToggle) { refreshBars() }
    }

    func deactivate() {
        view?.detach()
        frame?.detach()
        if !element.staysDrawn { releasePresentation() }
    }

    func releasePresentation() {
        (view as? AndroidItemsView)?.releaseRows()
    }
}

extension MountedElement {
    /// This element's Android half.
    var android: AndroidElement { native as! AndroidElement }
}
