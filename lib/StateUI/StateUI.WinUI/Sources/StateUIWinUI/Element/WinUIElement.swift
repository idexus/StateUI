// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// The WinUI half of a mounted element: its native element and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@MainActor
final class WinUIElement: NativeElement {
    /// The element of the mounted tree this is the WinUI half of; it owns this half.
    unowned let element: MountedElement

    /// The element's view; nil for an element drawn by its parent's, or none.
    private(set) var view: WinUIView?

    /// The view its layout places.
    var placedView: (any PlacedView)? { view }

    weak var host: WinUIRuntime?

    /// Whether a text shows its spans' runs in place of its own words.
    var hasRuns = false

    /// Whether the view was last given a context menu, and whether its menu changed in this patch.
    var hadContextMenu = false
    var contextMenuChanged = false

    init(_ element: MountedElement, host: WinUIRuntime) {
        self.element = element
        self.host = host
        view = makeView()
    }

    // MARK: - The element's tree, read through its mounted element

    var type: NodeType { element.type }
    var parent: WinUIElement? { element.parent?.winUI }
    var children: [WinUIElement] { element.children.map(\.winUI) }
    /// The children it places, an anchor's in the anchor's place.
    var arranged: [WinUIElement] { element.arrangedChildren.map(\.winUI) }
    func value(_ property: PropertyKey) -> MemberValue? { element.value(property) }

    // MARK: - The native half's part in a patch

    var insetScroller: (any InsetScroller)? { view as? any InsetScroller }

    var presentsView: Bool { view != nil }

    /// The view standing for the element where a window, a sheet or another arrangement holds it: its own, or for an
    /// arrangement holding insets the frame they stand in around it, made once and kept.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    var standingView: WinUIView? {
        guard let arrangement = view as? WinUILayoutView, element.standsInAFrame else { return view }
        let standing = frame ?? WinUIArrangementFrame(around: arrangement, of: element)
        frame = standing
        standing.direction = element.layoutDirection
        standing.holdChildren()
        return standing
    }

    /// The frame around an arrangement holding insets; nil until it holds any.
    private(set) var frame: WinUIArrangementFrame?

    func standingValue(_ property: PropertyKey) -> MemberValue? {
        switch (type, property) {
        case (_, .opacity): view.map { .number($0.opacity) }
        case (.slider, .value): (view as? WinUISliderView).map { .number($0.value) }
        case (.stepper, .value): (view as? WinUIStepperView).map { .number($0.value) }
        case (_, .scrollOffset): (view as? WinUIScrollView).map { $0.offset.memberValue }
        default: nil
        }
    }

    func animates(_ property: PropertyKey) -> Bool {
        TravelingProperties.presents(property, on: type)
    }

    func prepareToMove() -> (@MainActor (Bool) -> Void)? {
        guard let view else { return nil }
        let responder = stateui_winui_focused_descendant(view.handle)
        view.placingLayout?.releaseForTransfer(view)
        guard let focused = responder else { return nil }
        return { available in
            defer { stateui_winui_release(focused) }
            if available && !stateui_winui_focused(focused) { _ = stateui_winui_focus(focused, true) }
        }
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
        applyProperties(changed: changed)
        speakLanguage(changed: changed)
        if let view, let host { element.applyDrawnChildren(to: view, through: WinUIRegistrations.registry, in: host.runtime) }
        configureGestures()
        view?.setFocusChanged(element.handler(.isFocusedChanged) == nil ? nil : { [weak self] focused in
            self?.send(.isFocusedChanged, [.bool(focused)])
        })
        element.configureLayoutMotion()
        arrangeChildren()
        arrangePages(changed: changed)
        if type == .contextMenu || type == .buttonMenu { parent?.contextMenuChanged = true }
        // Its menu's entries are in reach with the view.
        if changed.contains(.isEnabled), hadContextMenu { contextMenuChanged = true }
        refreshContextMenu()
        configurePopover()
        viewFrameReadersChanged()
    }

    func presentFrame(_ changed: Set<PropertyKey>) {
        applyProperties(changed: changed)
        if changed.contains(.isPresented) { configurePopover() }
        if !changed.isDisjoint(with: MountedElement.sidebarMaterials) { groundSidebar() }
    }

    /// Stands a sidebar view's sidebar on its materials, beside the detail and over it.
    func groundSidebar() {
        guard let split = view as? WinUISidebarView else { return }
        split.grounds = (element.sidebarMaterial(over: false), element.sidebarMaterial(over: true))
    }

    func deactivate() {
        view?.detach()
        frame?.detach()
        if !element.staysDrawn { releasePresentation() }
    }

    func releasePresentation() {
        (view as? WinUIItemsView)?.releaseRows()
    }
}

extension MountedElement {
    /// This element's WinUI half.
    var winUI: WinUIElement { native as! WinUIElement }
}
