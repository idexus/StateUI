// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The UIKit half of a mounted element: its view, made by the registry, given the element's properties, placed where
/// its layout says and drawn as its transform says.
@MainActor
final class UIKitElement: NativeElement {
    unowned let element: MountedElement

    private(set) var view: UIView?

    /// The controller UIKit holds a page or an arrangement of pages by; nil for every other element.
    private(set) var controller: UIViewController?

    /// How the view is moved, turned and scaled over its place, and how opaque it is drawn.
    private(set) var drawing: UIKitViewDrawing?

    weak var host: UIKitRuntime?

    /// What the view listens for of the user's input, while it listens for anything.
    var listening: UIKitListening?
    var dragAndDrop: UIKitDragAndDrop?

    /// What a scroller's edges hang on the insets over them, once it has shown one.
    var scrollEdges: UIKitScrollEdges?

    /// What stands `bar`, this search's, on a toolbar the system stands no search in: made as one first asks for it and
    /// kept here - the bar stands in it, so a bar keeping it would never be let go.
    /// Design: docs/design/platforms/uikit/pages.md#the-bars-search
    func holder(of bar: UIKitBarSearchView) -> UIKitBarSearchHolder {
        if let searchHolder { return searchHolder }
        let made = UIKitBarSearchHolder(bar)
        (searchHolder, bar.holder) = (made, made)
        return made
    }
    private var searchHolder: UIKitBarSearchHolder?

    /// The page this element is, or stands on, left the screen: no search on its toolbars waits for the keyboard. A sheet
    /// it presents stands on a page of its own.
    func searchesLeave() {
        searchHolder?.leavesItsPage()
        for child in element.children + element.slots where child.type != .sheet { child.uiKit.searchesLeave() }
    }

    /// The search controller standing `bar`, this search's, on a page's bar: made as one first asks for it and kept here,
    /// as UIKit's controller keeps the bar.
    /// Design: docs/design/platforms/uikit/pages.md#the-bars-search
    func searchController(of bar: UIKitBarSearchView) -> UIKitBarSearchController {
        if let searchController { return searchController }
        let made = UIKitBarSearchController(bar: bar)
        made.delegate = bar
        (searchController, bar.controller) = (made, made)
        return made
    }
    private var searchController: UIKitBarSearchController?

    /// What UIKit asks for the view's context menu, while it has one.
    var contextMenu: UIKitContextMenu?

    /// The popover this element is, while it has been shown.
    var shownPopover: UIKitPopover?

    /// Whether VoiceOver meets the view of itself, read before the tree says anything of it.
    var accessibilityStanding: Bool?
    /// The view's own kind among its traits, read before the element first says one.
    var accessibilityOwnKind: UIAccessibilityTraits?
    /// Whether the element said a kind, which then stands in place of its view's own.
    var accessibilityKindSaid = false
    /// Whether the element said a value for assistive technology, which then stands over its view's own.
    var accessibilityValueSaid = false
    /// Whether the element offered a screen reader actions, which then stand in place of its view's own.
    var accessibilityActionsSaid = false

    /// What the buttons on a page's bar say, which the bar keeps them for.
    var barButtonsSaid: [[UIKitToolbarAction.Said]]?

    /// What the items on the bar at a page's foot say, which the bar keeps them for.
    var toolbarItemsSaid: [[UIKitToolbarAction.Said]]?

    /// A bar's words as UIKit was last handed them (`ToolbarLabel`).
    weak var barLabel: UIKitBarLabel?

    /// Whether a layout of StateUI's has placed the view.
    var isPlaced = false

    /// A menu item's or a toolbar item's action, as UIKit was last handed it.
    var menuAction: UIAction?

    /// A menu's entry stating a shortcut, as UIKit was last handed it: a key command, which UIKit shows the shortcut
    /// beside.
    var menuCommand: UIKeyCommand?

    /// A menu one level down, as UIKit was last handed it.
    var menuSubmenu: UIMenu?

    /// The section a menu's heading titles, as UIKit was last handed it.
    var menuSection: UIMenu?

    /// A picker's rows in a menu, an action each, as UIKit was last handed them.
    var menuOptionActions: [UIAction] = []

    /// What every action made for this element is identified by: UIKit keeps it in the copies it makes of an action.
    var actionIdentifier: UIAction.Identifier { UIAction.Identifier("stateui.action.\(element.mount)") }

    /// What the menu a bar's button made for this element opens is identified by.
    var menuIdentifier: UIMenu.Identifier { UIMenu.Identifier("stateui.menu.\(element.mount)") }

    init(_ element: MountedElement, host: UIKitRuntime) {
        self.element = element
        self.host = host
        controller = makeController()
        view = controller.map(\.view) ?? makeView()
        if let view { Self.views.add(view) }
        if type == .page { controller = UIKitPageController(page: self) }
        // What StateUI shows takes a press, as a label and a picture of UIKit's do not of themselves.
        view?.isUserInteractionEnabled = true
        drawing = view.map(UIKitViewDrawing.init)
    }

    /// The views made for elements, held weakly: what outlives its element stays counted.
    private static let views = NSHashTable<UIView>.weakObjects()

    /// How many views made for elements are alive - what the tally writes and a test counts to see each let go. The
    /// array UIKit hands back is drained at once, so counting holds no view.
    static var liveViewCount: Int { autoreleasepool { views.allObjects.count } }

    // MARK: - The element's tree, read through its mounted element

    var type: NodeType { element.type }
    var parent: UIKitElement? { element.parent?.uiKit }
    var children: [UIKitElement] { element.children.map(\.uiKit) }
    /// The children it places, an anchor's in the anchor's place.
    var arranged: [UIKitElement] { element.arrangedChildren.map(\.uiKit) }
    func value(_ property: PropertyKey) -> MemberValue? { element.value(property) }

    // MARK: - The native half's part in a patch

    var insetScroller: (any InsetScroller)? { view as? any UIKitPageScroller }

    var presentsView: Bool { view != nil }

    /// The controller standing for a page or an arrangement where a window, a sheet or another arrangement holds it: its
    /// own, or for an arrangement holding insets the container they stand in around it, made once and kept.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    var standingController: UIViewController? {
        guard let controller, element.standsInAFrame else { return controller }
        let standing = container ?? UIKitArrangementController(around: controller, of: element)
        container = standing
        standing.stand()
        return standing
    }

    /// The container around an arrangement holding insets; nil until it holds any.
    private(set) var container: UIKitArrangementController?

    func standingValue(_ property: PropertyKey) -> MemberValue? {
        switch property {
        case .opacity: drawing.map { .number($0.opacity) }
        case .scrollOffset: (view as? UIKitScrollView).map { $0.toolkitStanding.memberValue }
        case .value:
            (view as? UIKitSliderView).map { .number($0.standing) }
                ?? (view as? UIKitStepperView).map { .number($0.value) }
        default: nil
        }
    }

    func animates(_ property: PropertyKey) -> Bool {
        TravelingProperties.presents(property, on: type)
    }

    func prepareToMove() -> (@MainActor (Bool) -> Void)? {
        guard let view, let responder = UIKitFocus.find() as? UIView, responder.isDescendant(of: view) else { return nil }
        return { [weak responder] available in
            guard available, let responder, responder.window != nil, !responder.isFirstResponder else { return }
            _ = responder.becomeFirstResponder()
        }
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if wasDescribed, changed.contains(.isVisible) { crossVisibility() }
        applyProperties(changed: changed)
        if let view, let host { element.applyDrawnChildren(to: view, through: UIKitRegistrations.registry, in: host.runtime) }
        configureGestures()
        applyAccessibility()
        speakLanguage(changed: changed)
        configureContextMenu()
        configureButtonMenu()
        element.configureLayoutMotion()
        arrangeChildren()
        arrangePages(changed: changed)
        configurePopover()
        viewFrameReadersChanged()
    }

    func presentFrame(_ changed: Set<PropertyKey>) {
        applyProperties(changed: changed)
        // Words a state carries name a control holding content anew, as described ones do.
        if element.changesAccessibility(changed) { applyAccessibility() }
        if changed.contains(.isPresented) { configurePopover() }
        if changed.contains(.showsSidebarToggle) { offerSidebarToggle() }
        if !changed.isDisjoint(with: MountedElement.sidebarMaterials), let split = controller as? UIKitSidebarViewController {
            split.paintsSidebar = element.paintsSidebar
            split.showPageBackgrounds()
        }
    }

    func deactivate() {
        listening?.detach()
        listening = nil
        dragAndDrop?.detach()
        dragAndDrop = nil
        shownPopover?.close()
        shownPopover = nil
        releasePages()
    }

}

extension UIKitElement: PlacedView {
    /// Where the view stands in its parent, in points; set, it stands there by its bounds and its center, which
    /// hold under any transform, and its drawing is composed for its size again.
    var placedFrame: Rect {
        get {
            guard let view else { return Rect(x: 0, y: 0, width: 0, height: 0) }
            let size = view.bounds.size
            return Rect(
                x: view.center.x - size.width / 2, y: view.center.y - size.height / 2, width: size.width,
                height: size.height)
        }
        set {
            guard let view else { return }
            let size = CGSize(width: max(0, newValue.width), height: max(0, newValue.height))
            if view.bounds.size != size { view.bounds.size = size }
            view.center = CGPoint(x: newValue.x + size.width / 2, y: newValue.y + size.height / 2)
            isPlaced = true
            drawing?.compose()
        }
    }

    var wordsFrame: Rect? {
        get { (view as? UIKitWordsFraming)?.wordsFrame.map { Rect(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height) } }
        set { (view as? UIKitWordsFraming)?.wordsFrame = newValue.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) } }
    }

    var takesWordsFrame: Bool { view is UIKitWordsFraming }

    func travels(to destination: Rect?) {
        (view as? UIKitLayoutView)?.arrangementRoom = destination.map { CGSize(width: $0.width, height: $0.height) }
    }
}

extension MountedElement {
    var uiKit: UIKitElement { native as! UIKitElement }
}

/// A view laying out words that stands them in the frame the host layer gives it while its box travels.
/// Design: docs/design/host/motion.md#words-on-the-way
@MainActor
protocol UIKitWordsFraming: AnyObject {
    /// The frame its words stand in, in its own coordinates; nil standing.
    var wordsFrame: CGRect? { get set }
}

extension UIKitTextView: UIKitWordsFraming {}
extension UIKitButtonView: UIKitWordsFraming {}
#endif
