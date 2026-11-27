// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The GTK half of a mounted element: its widget and everything hung on it.
/// Design: docs/design/host/tree.md#the-native-half
@MainActor
final class GTKElement: NativeElement {
    /// The element of the mounted tree this is the GTK half of; it owns this half.
    unowned let element: MountedElement

    /// The element's view; nil for an element drawn by its parent's, or none.
    private(set) var view: GTKView?

    weak var host: GTKRenderer?

    /// Whether a label shows its spans' runs in place of its own words.
    var hasRuns = false

    init(_ element: MountedElement, host: GTKRenderer) {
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

    var presentsView: Bool { view != nil }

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

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
        applyProperties(changed: changed)
        speakLanguage(changed: changed)
        if let view, let host { element.applyDrawnChildren(to: view, through: GTKRegistrations.registry, in: host.runtime) }
        configureGestures()
        view?.setFocusChanged(element.handler(.isFocusedChanged) == nil ? nil : { [weak self] focused in
            self?.send(.isFocusedChanged, [.bool(focused)])
        })
        configureLayoutMotion()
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
    }
}

extension MountedElement {
    /// This element's GTK half.
    var gtk: GTKElement { native as! GTKElement }
}
