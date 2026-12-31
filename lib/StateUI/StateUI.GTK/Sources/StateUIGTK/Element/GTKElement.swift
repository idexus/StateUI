// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// The GTK half of a mounted element: its widget and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@MainActor
final class GTKElement: NativeElement {
    /// The element of the mounted tree this is the GTK half of; it owns this half.
    unowned let element: MountedElement

    /// The element's view; nil for an element drawn by its parent's, or none.
    private(set) var view: GTKView?

    /// The view its layout places.
    var placedView: (any PlacedView)? { view }

    weak var host: GTKRuntime?

    /// Whether a text shows its spans' runs in place of its own words.
    var hasRuns = false

    init(_ element: MountedElement, host: GTKRuntime) {
        self.element = element
        self.host = host
        view = makeView()
    }

    // MARK: - The element's tree, read through its mounted element

    var type: NodeType { element.type }
    var parent: GTKElement? { element.parent?.gtk }
    var children: [GTKElement] { element.children.map(\.gtk) }
    /// The children it places, an anchor's in the anchor's place.
    var arranged: [GTKElement] { element.arrangedChildren.map(\.gtk) }
    func value(_ property: PropertyKey) -> MemberValue? { element.value(property) }

    // MARK: - The native half's part in a patch

    var insetScroller: (any InsetScroller)? { view as? any InsetScroller }

    var presentsView: Bool { view != nil }

    /// The view standing for the element where a window, a sheet or another arrangement holds it: its own, or for an
    /// arrangement the frame its insets stand in around it, made once and kept.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    var standingView: GTKView? {
        guard let arrangement = view as? GTKLayoutView, element.standsInAFrame else { return view }
        let standing = frame ?? GTKArrangementFrame(around: arrangement, of: element)
        frame = standing
        standing.direction = element.layoutDirection
        standing.holdChildren()
        return standing
    }

    /// The frame around an arrangement; nil until it is first shown.
    private(set) var frame: GTKArrangementFrame?

    func standingValue(_ property: PropertyKey) -> MemberValue? {
        switch (type, property) {
        case (_, .opacity): view.map { .number($0.opacity) }
        case (.slider, .value): (view as? GTKSliderView).map { .number($0.value) }
        case (.stepper, .value): (view as? GTKStepperView).map { .number($0.value) }
        case (_, .scrollOffset): (view as? GTKScrollView).map { $0.offset.memberValue }
        default: nil
        }
    }

    func animates(_ property: PropertyKey) -> Bool {
        GTKTravelingProperties.presents(property, on: type)
    }

    func prepareToMove() -> (@MainActor (Bool) -> Void)? {
        guard let widget = view?.widget, let root = gtk_widget_get_root(widget), let focused = gtk_root_get_focus(root),
              focused == widget || gtk_widget_is_ancestor(focused, widget) != 0 else { return nil }
        g_object_ref(focused)
        return { available in
            defer { g_object_unref(focused) }
            if available, let root = gtk_widget_get_root(focused), gtk_root_get_focus(root) != focused {
                gtk_widget_grab_focus(focused)
            }
        }
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
        applyProperties(changed: changed)
        speakLanguage(changed: changed)
        if let view, let host { element.applyDrawnChildren(to: view, through: GTKRegistrations.registry, in: host.runtime) }
        configureGestures()
        view?.setFocusChanged(element.handler(.isFocusedChanged) == nil ? nil : { [weak self] focused in
            self?.send(.isFocusedChanged, [.bool(focused)])
        })
        element.configureLayoutMotion()
        arrangeChildren()
        arrangePages(changed: changed)
        offerContextMenu()
        offerButtonMenu()
        configurePopover()
        viewFrameReadersChanged()
    }

    func presentFrame(_ changed: Set<PropertyKey>) {
        applyProperties(changed: changed)
        if changed.contains(.isPresented) { configurePopover() }
        if !changed.isDisjoint(with: MountedElement.sidebarMaterials) { groundSidebar() }
        if changed.contains(.showsSidebarToggle) { composeChrome() }
    }

    func deactivate() {
        view?.detach()
        frame?.detach()
        if !element.staysDrawn { releasePresentation() }
    }

    func releasePresentation() {
        (view as? GTKItemsView)?.releaseRows()
    }
}

extension MountedElement {
    /// This element's GTK half.
    var gtk: GTKElement { native as! GTKElement }
}
