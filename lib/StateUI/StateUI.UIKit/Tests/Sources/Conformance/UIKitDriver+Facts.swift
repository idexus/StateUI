// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// What the UIKit driver reads of the screen: the color at a point of a view, and whether a touch there reaches it.
/// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-reads
extension UIKitDriver {
    /// The color the user sees at `point` of the element's view, as the screen shows it, in sRGB; nil where
    /// nothing opaque is drawn there. A page is read on its controller's view, which its background stands on.
    /// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-reads
    func color(of element: MountedElement, at point: Point) throws -> Color? {
        try colors(of: element, at: [point])[0]
    }

    /// Every point in a sample comes from the same completed drawing.
    func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
        guard let native = element.native as? UIKitElement, let shown = native.view else {
            throw DriverCannot("read the color of \(element.type.name)")
        }
        return try completedColors(of: element, at: points) {
            try drawing(of: element, in: native, shown: shown, at: points)
        }
    }

    private func drawing(
        of element: MountedElement, in native: UIKitElement, shown: UIView, at points: [Point]
    ) throws -> [Color?]? {
        runtime?.layOut()
        let view = (native.controller as? UIKitPageController)?.view ?? shown
        if let image = view as? UIKitImageView, image.image == nil {
            switch HostPicture(element.value(ImageContract.source.token)) {
            case .icon(let icon): throw DriverCannot("draw the missing platform icon \(icon)")
            case .bytes: throw DriverCannot("draw the image from its encoded bytes")
            default: break
            }
        }
        let size = view.bounds.size
        let (width, height) = (Int(size.width.rounded(.up)), Int(size.height.rounded(.up)))
        guard width > 0, height > 0 else { return nil }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { throw DriverCannot("allocate a bitmap for \(element.type.name)") }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        var complete = false
        let drawn = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            complete = view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        guard complete, let image = drawn.cgImage else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        defer { withExtendedLifetime(context) {} }
        let frame = DrawingFrame(width: size.width, height: size.height)
        let bytes = UnsafeRawBufferPointer(start: data, count: context.bytesPerRow * context.height)
        let samples = points.map { point in
            let at = view.convert(CGPoint(x: point.x, y: point.y), from: shown)
            return Point(x: at.x, y: at.y)
        }
        return frame.colors(of: element.type, at: samples, rgba: bytes)
    }

    /// The bar at `edge` of `page`: at its top read from its navigation item - its leading and trailing groups, the
    /// overflow's entries - at its foot from its toolbar items.
    func bar(of page: MountedElement, at edge: ToolbarEdge) throws -> String {
        guard edge == .top else { return try toolbar(of: page) }
        guard let controller = (page.native as? UIKitElement)?.controller else {
            throw DriverCannot("read the bar of \(page.type.name)")
        }
        guard let (navigation, top) = Self.standing(controller), !navigation.isNavigationBarHidden else {
            return BarTranscript.said(leading: [], trailing: [], overflow: [])
        }
        let item = top.navigationItem
        let word = Self.word(on: page)
        let groups = { (groups: [UIBarButtonItemGroup]) -> [[String]] in
            groups.map { $0.barButtonItems.compactMap(word) }.filter { !$0.isEmpty }
        }
        let overflow = item.trailingItemGroups.flatMap(\.barButtonItems)
            .filter { $0.primaryAction == nil && $0.customView == nil }
            .flatMap { Self.entries(of: $0, on: page) }
        return BarTranscript.said(
            leading: groups(item.leadingItemGroups), trailing: groups(item.trailingItemGroups), overflow: overflow)
    }

    /// How the bar over `page` says an item of its own - an action by the element whose identifier it carries, words
    /// by the element whose label it shows; nil for one no element stands for.
    private static func word(on page: MountedElement) -> (UIBarButtonItem) -> String? {
        var root = page
        while let parent = root.parent { root = parent }
        let elements = toolbarItems(in: root)
        return { item in
            let element = elements.first { element in
                guard let native = element.native as? UIKitElement else { return false }
                if let label = item.customView { return native.barLabel === label }
                return item.primaryAction.map { $0.identifier == native.actionIdentifier } ?? false
            }
            return element.map { BarTranscript.word($0, enabled: item.isEnabled) }
        }
    }

    /// The entries of a menu behind a bar's overflow, its sections' run together: a submenu stands as one.
    static func overflowEntries(of menu: UIMenu?) -> [UIMenuElement] {
        (menu?.children ?? []).flatMap { entry in
            (entry as? UIMenu).map { $0.options.contains(.displayInline) ? $0.children : [$0] } ?? [entry]
        }
    }

    /// The entries of the menu `item` opens behind a bar's overflow, each said by its element.
    private static func entries(of item: UIBarButtonItem, on page: MountedElement) -> [String] {
        var root = page
        while let parent = root.parent { root = parent }
        let elements = toolbarItems(in: root)
        return overflowEntries(of: item.menu).compactMap { entry in
            guard let action = entry as? UIAction,
                  let element = elements.first(where: { ($0.native as? UIKitElement)?.actionIdentifier == action.identifier })
            else { return nil }
            return BarTranscript.word(element, enabled: !action.attributes.contains(.disabled))
        }
    }

    /// The bar at `page`'s foot, read from its toolbar items while its stack shows the toolbar: the groups apart by
    /// fixed spaces, the leading before the space between the edges, the overflow the More button's entries.
    private func toolbar(of page: MountedElement) throws -> String {
        guard let controller = (page.native as? UIKitElement)?.controller else {
            throw DriverCannot("read the bar at the foot of \(page.type.name)")
        }
        guard let (navigation, top) = Self.standing(controller), !navigation.isToolbarHidden else {
            return BarTranscript.said(leading: [], trailing: [], overflow: [])
        }
        return Self.said(top.toolbarItems ?? [], on: page)
    }

    /// The navigation controller whose bars stand over `controller`, and the controller on its top they are said by - the
    /// page's own, or the tabs' it is shown in; nil where none shows it, whatever its own items say.
    private static func standing(_ controller: UIViewController) -> (UINavigationController, UIViewController)? {
        guard let navigation = controller.navigationController, let top = navigation.topViewController else { return nil }
        var each: UIViewController? = controller
        while let one = each, one !== top { each = one.parent }
        return each.map { _ in (navigation, top) }
    }

    /// The bar a toolbar standing in content shows: its own items, read as a page's foot's are.
    func toolbar(_ toolbar: MountedElement) throws -> String {
        guard let view = (toolbar.native as? UIKitElement)?.view as? UIKitToolbarView else {
            throw DriverCannot("read the bar \(toolbar.type.name) shows")
        }
        return Self.said(view.items ?? [], on: toolbar)
    }

    /// What a toolbar's `items` say, each by the element under `holder`'s root standing for it.
    private static func said(_ items: [UIBarButtonItem], on holder: MountedElement) -> String {
        let (page, word) = (holder, Self.word(on: holder))
        var sides: [[[String]]] = [[[]]]
        var overflow: [String] = []
        for item in items {
            if item.identifier == UIKitBottomToolbar.betweenIdentifier {
                sides.append([[]])
            } else if item.identifier == UIKitBottomToolbar.moreIdentifier {
                overflow = Self.entries(of: item, on: page)
            } else if item.identifier == UIKitToolbarAction.roomIdentifier {
                sides[sides.count - 1] += [BarTranscript.room(width: item.width > 0 ? Double(item.width) : nil), []]
            } else if let said = word(item) {
                sides[sides.count - 1][sides[sides.count - 1].count - 1].append(said)
            } else {
                sides[sides.count - 1].append([])
            }
        }
        let groups = { (side: Int) in sides.indices.contains(side) ? sides[side].filter { !$0.isEmpty } : [] }
        return BarTranscript.said(leading: groups(0), trailing: groups(1), overflow: overflow)
    }

    /// Every toolbar item under `root`, the arrangements' slots included.
    private static func toolbarItems(in root: MountedElement) -> [MountedElement] {
        (NodeType.toolbarItemTypes.contains(root.type) ? [root] : []) + (root.children + root.slots).flatMap { toolbarItems(in: $0) }
    }

    /// A view's context menu, or a window's menus on the menu bar, as UIKit is handed them.
    func menu(of element: MountedElement) throws -> String {
        if element.type == .window { return UIKitMenus.said(runtime?.menuBar ?? []) }
        guard let native = element.native as? UIKitElement, native.view != nil else {
            throw DriverCannot("read the menu of \(element.type.name)")
        }
        return UIKitMenus.said(native.builtContextMenu?.children ?? [])
    }

    /// The menu UIKit's button standing for `button` holds - a bar's button, the menu of its bar button.
    func buttonMenu(of button: MountedElement) throws -> String {
        if button.type == .toolbarButton {
            guard let identifier = (button.native as? UIKitElement)?.menuIdentifier,
                  let menu = barMenu(identified: identifier)
            else { throw DriverCannot("read the menu \(button.type.name) opens: its bar button opens none") }
            return UIKitMenus.said(menu.children)
        }
        guard let view = (button.native as? UIKitElement)?.view as? UIKitButtonView, let menu = view.offeredMenu else {
            throw DriverCannot("read the menu \(button.type.name) opens")
        }
        return UIKitMenus.said(menu.children)
    }

    /// The question UIKit's alert shows now, as it shows it.
    func question(over element: MountedElement) throws -> ShownQuestion? {
        guard let shown = runtime?.actToolkit.showing else { return nil }
        let field = shown.question.kind == .prompt ? shown.alert.textFields?.first?.text ?? "" : nil
        return ShownQuestion(
            title: shown.alert.title ?? "", message: shown.alert.message ?? "", buttons: shown.buttons.map(\.caption),
            field: field)
    }

    /// What the activity sheet the window presents offers: its words, then its address on a line of its own.
    func shared(over element: MountedElement) throws -> String? {
        guard let sheet = runtime?.actToolkit.sharing, sheet.controller != nil else { return nil }
        return sheet.shared.together
    }

    /// The file dialog UIKit's document picker shows now: one that opens or one that exports.
    func fileDialog(over element: MountedElement) throws -> ShownFileDialog? {
        guard let shown = runtime?.fileToolkit.showing, shown.picker != nil else { return nil }
        return shown.dialog.kind == .save ? .save : .open
    }

    /// What the host handed iOS to launch, in order: an address as written, a file by its name.
    func launched() throws -> [String] {
        (runtime?.fileToolkit.launchedForTesting ?? []).map { target in
            target.contains("://") ? target : URL(fileURLWithPath: target).lastPathComponent
        }
    }

    /// What the host told VoiceOver, in order.
    func announced() throws -> [String] {
        runtime?.actToolkit.announcedForTesting ?? []
    }

    /// The style the user's window stands in.
    func theme() throws -> Theme {
        guard let window = runtime?.userWindow else { throw DriverCannot("read the theme: no window shows") }
        return window.traitCollection.userInterfaceStyle == .dark ? .dark : .light
    }

    /// The tint the user's window draws its controls in.
    func accent() throws -> Color {
        guard let window = runtime?.userWindow else { throw DriverCannot("read the accent: no window shows") }
        // A window with no tint of its own draws in the system's.
        let tint: UIColor? = window.tintColor
        return Self.color(tint ?? UIColor.tintColor.resolvedColor(with: window.traitCollection))
    }

    /// The words the host keeps under `key` for the next launch.
    func kept(_ key: String, inScene: Bool) throws -> String? {
        if inScene {
            let keptWindow = TestScene.scene?.session.userInfo?[UIKitRuntime.keptWindowKey] as? String
            return keptWindow.flatMap(KeptWindow.init)?.kept[key]?.string
        }
        return TestScene.preferences.string(forKey: key)
    }

    /// Whether a touch at `point` of the element's view lands on it or on something inside it, as the window's
    /// hit testing finds it.
    func reaches(_ element: MountedElement, at point: Point) throws -> Bool {
        guard let native = element.native as? UIKitElement, let view = native.view, let window = view.window else {
            throw DriverCannot("read what reaches \(element.type.name)")
        }
        runtime?.layOut()
        // The point is of the element's laid-out rectangle, no transform in it.
        guard let corner = native.windowCorner else { return false }
        let touched = CGPoint(x: corner.x + point.x, y: corner.y + point.y)
        guard let hit = window.hitTest(touched, with: nil) else { return false }
        return hit === view || hit.isDescendant(of: view)
    }

    /// A heading is a view VoiceOver meets with the header trait.
    func isHeading(_ element: MountedElement) throws -> Bool {
        guard let view = (element.native as? UIKitElement)?.view else {
            throw DriverCannot("read whether \(element.type.name) is a heading")
        }
        return Self.met(view).accessibilityTraits.contains(.header)
    }

    /// The effect of the scroller UIKit names the layer over, which UIKit draws while rows stand past their rest there;
    /// or the layer's own blur over content that scrolls not.
    func showsEdge(under view: MountedElement) throws -> Bool {
        guard let layer = (view.parent?.native as? UIKitElement)?.view as? UIKitZStackView else {
            throw DriverCannot("read the edge under an inset")
        }
        guard let shown = UIKitScrollEdges.shown(under: layer) else { return layer.insetGround?.blur.isHidden == false }
        return shown != .none && Self.rowsPass(under: layer)
    }

    /// Whether the rows of the scroller `layer` is named over stand past their rest at its edge.
    private static func rowsPass(under layer: UIView) -> Bool {
        layer.interactions.contains { interaction in
            guard let named = interaction as? UIScrollEdgeElementContainerInteraction, let scroller = named.scrollView
            else { return false }
            let (at, clear, room, size) = (scroller.contentOffset, scroller.adjustedContentInset, scroller.bounds.size, scroller.contentSize)
            return switch named.edge {
            case .top: at.y + clear.top > 0.5
            case .left: at.x + clear.left > 0.5
            case .bottom: size.height + clear.bottom - room.height - at.y > 0.5
            default: size.width + clear.right - room.width - at.x > 0.5
            }
        }
    }

    /// The layout's children by where each one's view stands among its view's subviews - a higher layer's
    /// `zPosition` drawn later still - the last drawn last.
    func drawingOrder(of layout: MountedElement) throws -> [MountedElement] {
        let cannot = DriverCannot("read the drawing order of \(layout.type.name)")
        guard let view = (layout.native as? UIKitElement)?.view else { throw cannot }
        let parent = (view as? UIKitSplitView)?.drawingSurface ?? view
        return try layout.presentedChildren.map { child in
            guard var view = (child.native as? UIKitElement)?.view else { throw cannot }
            while let above = view.superview, above !== parent { view = above }
            guard let place = parent.subviews.firstIndex(where: { $0 === view }) else { throw cannot }
            return (child, view.layer.zPosition, place)
        }
        .sorted { ($0.1, $0.2) < ($1.1, $1.2) }.map(\.0)
    }
}
