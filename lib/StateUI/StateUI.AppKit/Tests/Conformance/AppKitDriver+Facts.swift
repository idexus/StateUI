// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance

/// What the AppKit driver reads besides a control's value: a window's, a view's menu and the page's menus, the
/// keyboard's holder, and what a press reaches - each from AppKit itself.
/// Design: docs/design/platforms/appkit/conformance.md#what-the-driver-reads
extension AppKitDriver {
    func menu(of element: MountedElement) throws -> String {
        if element.type == .window { return Self.said(try controller(of: element).pageMenuItemsForTesting) }
        guard let view = (element.native as? AppKitElement)?.view else {
            throw DriverCannot("read the menu of \(element.type.name)")
        }
        return Self.said(view.menu?.items ?? [])
    }

    /// The row at `index` of `picker`'s group, held by its item: choosing it sends the item's action to its target,
    /// as AppKit's menu does when the item is chosen.
    func heldRow(_ index: Int, of picker: MountedElement) throws -> HeldRow {
        let row = try shownRow(index, of: picker)
        return HeldRow {
            guard let action = row.action else { throw DriverCannot("choose a held row") }
            NSApp.sendAction(action, to: row.target, from: row)
        }
    }

    /// The menu the button standing for `button` opens - a toolbar's button, the menu of its toolbar item; at the
    /// page's foot its control's; behind either bar's overflow the submenu under its words.
    func buttonMenu(of button: MountedElement) throws -> String {
        if button.type == .toolbarButton {
            let identifier = NSToolbarItem.Identifier("StateUI.action.\(button.mount)")
            if let foot = strip(holding: button)?.controlForTesting(identifier.rawValue) {
                switch foot {
                case let split as AppKitBarSplit: return Self.said(split.arrow.offered.items)
                case let clicked as AppKitBarMenuButton: return Self.said(clicked.offered.items)
                case let held as AppKitBarLongPressButton: return Self.said(held.offered.items)
                case let item as NSMenuItem: return Self.said(item.submenu?.items ?? [])
                default: throw DriverCannot("read the menu \(button.type.name) opens: its control at the foot opens none")
                }
            }
            let toolbar = try controller(of: button).toolbarForTesting
            if let item = toolbar.itemForTesting(identifier) as? NSMenuToolbarItem { return Self.said(item.menu.items) }
            if let submenu = toolbar.overflowItemForTesting(identifier)?.submenu { return Self.said(submenu.items) }
            throw DriverCannot("read the menu \(button.type.name) opens: its toolbar item opens none")
        }
        guard let view = (button.native as? AppKitElement)?.view as? AppKitButtonView, view.opening != .none else {
            throw DriverCannot("read the menu \(button.type.name) opens")
        }
        return Self.said(view.offeredItems)
    }

    /// The bar at `edge` of `page`: at its top the window's toolbar - the actions before the first flexible space and
    /// after the last, each run between two spaces a group, then the overflow's actions - at its foot the strip of
    /// its room's bottom view.
    func bar(of page: MountedElement, at edge: ToolbarEdge) throws -> String {
        var root = page
        while let parent = root.parent { root = parent }
        guard edge == .top else { return Self.said(bottomToolbar(of: page), under: root) }
        let toolbar = try controller(of: page).toolbarForTesting
        let identifiers = toolbar.identifiersForTesting
        let word = { (identifier: NSToolbarItem.Identifier, enabled: Bool) -> String? in
            guard identifier.rawValue.hasPrefix("StateUI.action."),
                  let mount = UInt64(identifier.rawValue.dropFirst("StateUI.action.".count)),
                  let element = Self.element(mounted: mount, in: root)
            else { return nil }
            return BarTranscript.word(element, enabled: enabled)
        }
        let groups = { (part: ArraySlice<NSToolbarItem.Identifier>) -> [[String]] in
            part.split(separator: .space).map { run in
                run.compactMap { word($0, toolbar.itemForTesting($0)?.isEnabled ?? true) }
            }.filter { !$0.isEmpty }
        }
        // A sidebar view's page reads its part: the sidebar's before the separator tracking it, the detail's after.
        let separator = identifiers.firstIndex(of: .sidebarTrackingSeparator)
        let inSidebar = page.splitBarPane?.pane == .sidebar
        let part = separator.map { inSidebar ? identifiers[..<$0] : identifiers[($0 + 1)...] } ?? identifiers[...]
        let first = part.firstIndex(of: .flexibleSpace) ?? part.endIndex
        let last = part.lastIndex(of: .flexibleSpace).map { $0 + 1 } ?? part.endIndex
        let overflow = inSidebar ? toolbar.sidebarOverflowForTesting : toolbar.overflowForTesting
        return BarTranscript.said(
            leading: groups(part[..<first]), trailing: groups(part[last...]),
            overflow: overflow.compactMap { word($0.identifier, $0.isEnabled) })
    }

    /// The strip at the foot of `page`, standing in its room's bottom view in any window the host shows; nil for none.
    /// The bar a toolbar standing in content shows: its own strip, read as a page's foot is.
    func toolbar(_ toolbar: MountedElement) throws -> String {
        guard let strip = (toolbar.native as? AppKitElement)?.view as? AppKitBottomToolbar else {
            throw DriverCannot("read the bar \(toolbar.type.name) shows")
        }
        var root = toolbar
        while let parent = root.parent { root = parent }
        return Self.said(strip, under: root)
    }

    /// What `strip` shows - nothing where there is none - its controls named by the elements under `root`.
    private static func said(_ strip: AppKitBottomToolbar?, under root: MountedElement) -> String {
        guard let shown = strip?.shownForTesting else {
            return BarTranscript.said(leading: [], trailing: [], overflow: [])
        }
        let word = { (identifier: String, enabled: Bool) -> String? in
            if identifier.hasPrefix(AppKitBottomToolbar.roomIdentifier.rawValue) {
                return BarTranscript.room(width: identifier.split(separator: ":").dropFirst().first.flatMap { Double($0) })[0]
            }
            guard let mount = UInt64(identifier.dropFirst("StateUI.action.".count)),
                  let element = Self.element(mounted: mount, in: root)
            else { return nil }
            return BarTranscript.word(element, enabled: enabled)
        }
        let groups = { (groups: [[(String, Bool)]]) in groups.map { $0.compactMap(word) }.filter { !$0.isEmpty } }
        return BarTranscript.said(
            leading: groups(shown.leading), trailing: groups(shown.trailing), overflow: shown.overflow.compactMap(word))
    }

    /// The strip `item` stands on: the toolbar's own where it stands in one in content, else its page's foot's.
    func strip(holding item: MountedElement) -> AppKitBottomToolbar? {
        if let toolbar = item.enclosing(type: .toolbar) {
            return (toolbar.native as? AppKitElement)?.view as? AppKitBottomToolbar
        }
        return item.enclosing(type: .page).flatMap(bottomToolbar(of:))
    }

    func bottomToolbar(of page: MountedElement) -> AppKitBottomToolbar? {
        func search(_ view: NSView) -> AppKitBottomToolbar? {
            if let bar = view as? AppKitBottomView, bar.page === page, bar.showsAnything { return bar.toolbar }
            return view.subviews.lazy.compactMap(search).first
        }
        return NSApp.windows.lazy.compactMap { $0.contentView.flatMap(search) }.first
    }

    /// The element of `mount` in the tree under `root`, its slots included.
    private static func element(mounted mount: UInt64, in root: MountedElement) -> MountedElement? {
        if root.mount == mount { return root }
        for child in root.children + root.slots {
            if let found = element(mounted: mount, in: child) { return found }
        }
        return nil
    }

    /// A window's: its title, the place and size of its content area, their bounds, its buttons, the desktop through
    /// it, whether it floats, and the kind and value its restoration record keeps. The driver orders no window in, so
    /// none stands shown or hidden to read.
    func windowHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        let controller = try controller(of: element)
        guard let window = controller.window else { throw DriverCannot(reading: property, of: element) }
        let chrome = window.frame.height - window.contentLayoutRect.height
        let screen = window.screen ?? NSScreen.main
        switch property {
        case WindowContract.title.token: return window.title.memberValue
        case .x: return screen.map { Double(window.frame.minX - $0.visibleFrame.minX).rounded().memberValue }
        case .y: return screen.map { Double($0.visibleFrame.maxY - window.frame.maxY).rounded().memberValue }
        case WindowContract.width.token: return Double(window.contentLayoutRect.width).rounded().memberValue
        case WindowContract.height.token: return Double(window.contentLayoutRect.height).rounded().memberValue
        case WindowContract.minimumWidth.token: return Double(window.contentMinSize.width).memberValue
        case WindowContract.minimumHeight.token: return Double(window.contentMinSize.height - chrome).rounded().memberValue
        case WindowContract.maximumWidth.token: return Double(window.contentMaxSize.width).memberValue
        case WindowContract.maximumHeight.token: return Double(window.contentMaxSize.height - chrome).rounded().memberValue
        case .isMaximizable: return (window.standardWindowButton(.zoomButton)?.isEnabled ?? false).memberValue
        case .isMinimizable: return window.styleMask.contains(.miniaturizable).memberValue
        case .background: return Self.ground(of: window)
        case .floatsOnTop: return (window.level == .floating).memberValue
        case .windowKind: return controller.keptWindowForTesting.kind.map { .name($0) }
        case .windowValue: return controller.keptWindowForTesting.value.map { .string($0) }
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// What `window` stands on: a blur the desktop shows through, in the color laid over it; else its own color.
    static func ground(of window: NSWindow) -> MemberValue? {
        let content = window.contentView as? AppKitWindowContentView
        if let role = content?.materialForTesting?.material, let thickness = AppKitMaterialView.thickness(role) {
            let blur = Blur(thickness)
            return Material.blur(content?.materialTint.map { blur.tint(Self.color($0)) } ?? blur).memberValue
        }
        return window.backgroundColor.map { Material.color(Self.color($0)).memberValue }
    }

    /// What the sheet `element` stands on, as its window shows it.
    func sheetGround(_ element: MountedElement) throws -> MemberValue? {
        guard let page = element.children.first, let window = try sheet(of: page).window else {
            throw DriverCannot("read the ground of a sheet")
        }
        return Self.ground(of: window)
    }

    /// The color the bar's words of the window `element` stands in are drawn in: its painted title's, which a band
    /// painted in a bar color shows; nil on the system's material, where the system draws the title.
    func barWordsColor(_ element: MountedElement) throws -> MemberValue? {
        let controller = try controller(of: element)
        guard controller.bandTitle.window != nil else { return nil }
        return controller.bandTitle.textColor.map { Self.color($0).memberValue }
    }

    /// The name of the picture `shown` is, among the pictures the suite shows: the host gives a control the
    /// picture it keeps for a name.
    func pictureName(_ shown: NSImage?) -> MemberValue? {
        guard let shown else { return nil }
        let names = ["test_dot.png", "test_wide.png", "photo.png"]
        let picture = shown.glyphSource ?? shown
        return names.first { runtime?.image(named: $0) === picture }.map { .string($0) }
    }

    /// The color the bar of the window `element` stands in - its sheet's, in one - is painted: the band the title bar
    /// lets show only while a color is painted; nil on the system's material.
    func barHolds(_ element: MountedElement) throws -> MemberValue? {
        let inSheet = element.enclosing(type: .sheet) != nil
        guard let window = inSheet ? try sheet(of: element).window : try controller(of: element).window,
              window.titlebarAppearsTransparent,
              let band = (window.contentView as? AppKitWindowContentView)?.barBrush
        else { return nil }
        // What paints the band - its color, or the blur it stands in for, or its gradient.
        return StandIns.material(painted: band.brush)?.memberValue
    }

    /// The words the host keeps under `key`, as the next launch reads them: a value every scene shares from the
    /// driver's preferences; one of the first scene from its first window's restoration record.
    func kept(_ key: String, inScene: Bool) throws -> String? {
        guard let runtime else { throw DriverCannot("read what is kept before a host runs") }
        if inScene { return runtime.windowsForTesting.first?.keptWindowForTesting.kept[key]?.string }
        return store.string(forKey: key)
    }

    /// The question AppKit's alert shows now, as it shows it.
    func question(over element: MountedElement) throws -> ShownQuestion? {
        guard let showing = runtime?.actToolkit.showing else { return nil }
        // A question stands as a sheet on the window that asked it: over another window, none.
        if element.type == .window, showing.window !== (try? window(of: element)) { return nil }
        let shown = showing.shownForTesting
        return ShownQuestion(title: shown.title, message: shown.message, buttons: shown.buttons, field: shown.field)
    }

    /// What the host told the screen reader, in order, as it posted it.
    func announced() throws -> [String] {
        runtime?.actToolkit.announcedForTesting ?? []
    }

    /// The application's effective appearance, which its windows show.
    func theme() throws -> Theme {
        NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
    }

    /// The file dialog AppKit's panel shows now: one that opens or one that saves.
    func fileDialog(over element: MountedElement) throws -> ShownFileDialog? {
        runtime?.fileToolkit.showing.map { $0.dialog.kind == .save ? .save : .open }
    }

    /// What the sharing picker the host holds offers: its words, then its address on a line of its own.
    func shared(over element: MountedElement) throws -> String? {
        runtime?.actToolkit.sharing?.shared.together
    }

    /// What the host handed macOS to launch, in order: an address as written, a file by its name.
    func launched() throws -> [String] {
        (runtime?.fileToolkit.launchedForTesting ?? []).map { target in
            target.contains("://") ? target : URL(fileURLWithPath: target).lastPathComponent
        }
    }

    /// What the host wrote to its log since it started.
    func logged() throws -> [String] {
        written.lines
    }

    var liveViews: Int? {
        AppKitElement.liveViewCount
    }

    /// The color of a point in a completed AppKit drawing.
    func color(of element: MountedElement, at point: Point) throws -> Color? {
        try colors(of: element, at: [point])[0]
    }

    func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
        guard let view = (element.native as? AppKitElement)?.view else {
            throw DriverCannot("read the color of \(element.type.name)")
        }
        return try completedColors(of: element, at: points) {
            view.window?.contentView?.layoutSubtreeIfNeeded()
            let bounds = view.bounds
            let size = bounds.size
            let (width, height) = (Int(size.width.rounded(.up)), Int(size.height.rounded(.up)))
            guard width > 0, height > 0 else { return nil }
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let data = context.data else { throw DriverCannot("allocate a bitmap for \(element.type.name)") }
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            view.displayIgnoringOpacity(bounds, in: NSGraphicsContext(cgContext: context, flipped: false))
            defer { withExtendedLifetime(context) {} }
            let frame = DrawingFrame(width: size.width, height: size.height)
            let bytes = UnsafeRawBufferPointer(start: data, count: context.bytesPerRow * context.height)
            let samples = points.map { Point(x: $0.x - bounds.minX, y: $0.y - bounds.minY) }
            return frame.colors(of: element.type, at: samples, rgba: bytes)
        }
    }

    func focused(_ element: MountedElement) throws -> Bool {
        guard let view = (element.native as? AppKitElement)?.view else {
            throw DriverCannot("read the focus of \(element.type.name)")
        }
        return AppKitFocus.holds(view, view.window?.firstResponder)
    }

    func reaches(_ element: MountedElement, at point: Point) throws -> Bool {
        guard let view = (element.native as? AppKitElement)?.view, let window = view.window,
              let content = window.contentView, let frame = content.superview
        else { throw DriverCannot("read what reaches \(element.type.name)") }
        content.layoutSubtreeIfNeeded()
        let local = NSPoint(x: point.x, y: view.isFlipped ? point.y : view.bounds.height - point.y)
        let inWindow = view.convert(local, to: nil)
        // A window standing over the element's - a sheet on it, a child window - takes a press where it covers it.
        let onScreen = window.convertPoint(toScreen: inWindow)
        if Self.windows(over: window).contains(where: { $0.isVisible && $0.frame.contains(onScreen) }) { return false }
        guard let hit = content.hitTest(frame.convert(inWindow, from: nil)) else { return false }
        return hit === view || hit.isDescendant(of: view)
    }

    /// The windows standing over `window`: its sheets, its child windows, and those over them.
    private static func windows(over window: NSWindow) -> [NSWindow] {
        (window.sheets + (window.childWindows ?? [])).flatMap { [$0] + windows(over: $0) }
    }

    /// A heading is what assistive technology meets with AppKit's heading role.
    func isHeading(_ element: MountedElement) throws -> Bool {
        guard let native = element.native as? AppKitElement, let view = native.view else {
            throw DriverCannot("read whether \(element.type.name) is a heading")
        }
        return native.accessibilityTarget(of: view).accessibilityRole()?.rawValue == "AXHeading"
    }

    /// The blur the inset's layer stands on, shown.
    func showsEdge(under view: MountedElement) throws -> Bool {
        guard let layer = (view.parent?.native as? AppKitElement)?.view as? AppKitZStackView else {
            throw DriverCannot("read the edge under an inset")
        }
        return layer.insetGround?.blur.isHidden == false
    }

    /// The layout's children by where each one's view stands among its view's subviews, the last drawn last.
    func drawingOrder(of layout: MountedElement) throws -> [MountedElement] {
        let cannot = DriverCannot("read the drawing order of \(layout.type.name)")
        guard let view = (layout.native as? AppKitElement)?.view else { throw cannot }
        let parent = (view as? AppKitSplitView)?.drawingSurface ?? view
        return try layout.presentedChildren.map { child in
            guard var view = (child.native as? AppKitElement)?.view else { throw cannot }
            while let above = view.superview, above !== parent { view = above }
            guard let place = parent.subviews.firstIndex(where: { $0 === view }) else { throw cannot }
            return (child, place)
        }
        .sorted { $0.1 < $1.1 }.map(\.0)
    }

    /// Menu items as the suite writes them: each by its caption, "!" before one that cannot be chosen, "-" a
    /// separator, a submenu's entries in brackets after its caption, ";" between.
    static func said(_ items: [NSMenuItem]) -> String {
        // A section's heading is no entry: the line before it says the section.
        items.filter { !$0.isSectionHeader }.map { item in
            if item.isSeparatorItem { return "-" }
            let caption = (item.isEnabled ? "" : "!") + item.title
            guard let submenu = item.submenu else { return caption }
            return caption + "[" + said(submenu.items) + "]"
        }.joined(separator: ";")
    }
}
/// The host's log, line by line, as the driver hears it.
final class AppKitLogLines: @unchecked Sendable {
    private(set) var lines: [String] = []

    /// Listens to the host's log from now on.
    @MainActor func listen() {
        lines = []
        AppKitRuntime.log = HostLog(host: "AppKit") { [self] line in
            lines.append(line)
            print(line, terminator: "")
        }
    }
}

#endif
