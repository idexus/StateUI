// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One window element shown in an AppKit window: what the host layer says it shows - its arrangement of pages, its
/// sheets, its overlays, its frame, its bounds and its traits - turned into AppKit's, in step with the element as the
/// tree changes, and what AppKit tells of the window handed to the host layer.
/// Design: docs/design/platforms/appkit/runtime.md#the-window
@MainActor
final class AppKitWindowController: NSWindowController {
    /// The window element shown.
    private(set) weak var element: MountedElement?
    weak var host: AppKitRuntime?
    let presentsWindow: Bool
    var keptWindow: KeptWindow
    var keptWindowForTesting: KeptWindow { keptWindow }

    /// What the window shows, by the host layer's rule.
    let shownWindow = ShownWindow()

    /// The bounds the element asks, applied again on every presentation: they count the chrome, which can grow.
    private var sizeLimits: WindowSizeLimits?

    /// What the element says the window is.
    private(set) var traits: WindowTraits?

    /// Whether the window is on the screen yet.
    var presented = false

    /// Whether its scene hides it: another scene is in front.
    private(set) var hiddenByScene = false

    /// What AppKit last told of the window: whether it is minimized, and whether it holds the keyboard.
    var isMinimized = false
    var isKey = false

    /// Whether the window is the main one - what the user works in; a sheet over it takes the key, never this.
    var isMain = false
    var closingFromTree = false
    var modals: [AppKitSheetWindowController] = []

    /// The window's first responder, watched so every element that follows its
    /// focus hears it move.
    var focusWatch: NSKeyValueObservation?
    lazy var toolbar = AppKitWindowToolbar(windowIdentifier: keptWindow.identifier)

    /// The row a window's tabs stand in beneath its toolbar, and where it
    /// stands: the title bar's accessory, or a sidebar view detail's own.
    lazy var tabRow = AppKitTabsView(frame: NSRect(x: 0, y: 0, width: 400, height: 40))
    var tabRowAccessory: NSTitlebarAccessoryViewController?
    weak var tabRowSplit: AppKitSidebarView?
    var titleAccessory: NSTitlebarAccessoryViewController?
    let titleCluster = AppKitTitleAreaView()

    /// The page's title where a painted band hides the system's own.
    let bandTitle: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 15, weight: .bold)
        label.lineBreakMode = .byTruncatingTail
        return label
    }()
    let content = AppKitWindowContentView()
    private let nativeContentMinSize: NSSize
    private let nativeContentMaxSize: NSSize
    private let nativeCollectionBehavior: NSWindow.CollectionBehavior
    let nativeAllowsZoom: Bool
    private let nativeAllowsMinimizing: Bool

    /// The blur the window lets the desktop show through - its own, or the one standing in for glass; nil for an
    /// opaque window. See `AppKitWindowContentView.backdrop`.
    var backdrop: Blur.Thickness?

    /// The bars' edge the rooms were last laid out for.
    var shownBarScrollEdge = ScrollEdgeTreatment.automatic

    var pageMenuItemsForTesting: [NSMenuItem] { AppKitMenus.items(pageMenus) }
    var modalCountForTesting: Int { modals.count }
    var modalsForTesting: [AppKitSheetWindowController] { modals }
    var hiddenBySceneForTesting: Bool { hiddenByScene }
    var toolbarForTesting: AppKitWindowToolbar { toolbar }
    var tabRowForTesting: AppKitTabsView { tabRow }
    var tabRowStandsInTitleBarForTesting: Bool { tabRowAccessory != nil }
    var tabRowAccessoryForTesting: NSTitlebarAccessoryViewController? { tabRowAccessory }
    var tabRowSplitForTesting: AppKitSidebarView? { tabRowSplit }
    var titleAccessoryForTesting: NSTitlebarAccessoryViewController? { titleAccessory }
    var titleClusterForTesting: AppKitTitleAreaView { titleCluster }

    init(
        _ element: MountedElement,
        host: AppKitRuntime?,
        keptWindow: KeptWindow,
        nativeWindow: NSWindow? = nil,
        presentsWindow: Bool
    ) {
        self.element = element
        self.host = host
        self.keptWindow = keptWindow
        self.presentsWindow = presentsWindow
        presented = nativeWindow != nil

        let window = nativeWindow ?? Self.makeWindow()
        nativeContentMinSize = window.contentMinSize
        nativeContentMaxSize = window.contentMaxSize
        nativeCollectionBehavior = window.collectionBehavior
        nativeAllowsZoom = window.standardWindowButton(.zoomButton)?.isEnabled ?? true
        nativeAllowsMinimizing = window.styleMask.contains(.miniaturizable)
        window.isReleasedWhenClosed = false
        super.init(window: window)

        content.drops = AppKitDrops { [weak self] in self?.host?.dropTakers() ?? [:] }
        content.reportsLaidOut = { [weak self] in self?.host?.runtime.frames.reportLaidOut() ?? false }
        window.delegate = self
        configureChrome(window)
        // Tab and Shift-Tab go through the views as they stand on screen: AppKit works the loop out.
        window.autorecalculatesKeyViewLoop = true
        focusWatch = window.observe(\.firstResponder) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.focusMoved() }
        }
        if nativeWindow == nil {
            window.identifier = NSUserInterfaceItemIdentifier(keptWindow.identifier)
            window.isRestorable = true
            window.restorationClass = AppKitWindowRestorer.self
        }
    }

    /// Every StateUI window wears the system's chrome from the start: full
    /// size content under a unified toolbar that this controller fills. It
    /// is set before any geometry and keeps the frame the window stands at:
    /// AppKit would otherwise keep an adopted window's content view size and
    /// take the title bar's height off a restored frame.
    private func configureChrome(_ window: NSWindow) {
        let standing = window.frame
        window.styleMask.insert(.fullSizeContentView)
        window.titleVisibility = .visible
        window.titlebarAppearsTransparent = false
        window.toolbarStyle = .unified
        window.toolbar = toolbar.toolbar
        toolbar.window = window
        if window.frame != standing { window.setFrame(standing, display: false) }
    }

    /// The height the title bar and toolbar take from the top of the window:
    /// what separates StateUI's content area from AppKit's content view.
    private func chromeHeight(of window: NSWindow) -> CGFloat {
        max(0, window.frame.height - window.contentLayoutRect.height)
    }

    static func makeWindow() -> NSWindow {
        AppKitWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 440),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func standingValue(_ property: PropertyKey) -> MemberValue? {
        guard let window else { return nil }

        switch property {
        case WindowContract.width.token:
            return .number(Double(window.contentLayoutRect.width))
        case WindowContract.height.token:
            return .number(Double(window.contentLayoutRect.height))
        case .x:
            guard let area = Self.workArea(window) else { return nil }
            return .number(Double(window.frame.minX - area.minX))
        case .y:
            guard let area = Self.workArea(window) else { return nil }
            return .number(Double(area.maxY - window.frame.maxY))
        default:
            return nil
        }
    }

    /// Shows what `element` asks for now, the `cascade`th window of the tree. The host layer tells the page the user
    /// sees and the window made before the window is first shown, and so before it comes to the front.
    func present(_ element: MountedElement, in runtime: HostRuntime, cascade: Int) {
        self.element = element
        guard let window else { return }

        let changes = shownWindow.show(element, in: runtime.sessionPhases)
        keptWindow = KeptWindow(of: element, identifier: keptWindow.identifier, kept: keptWindow.kept)

        if let frame = changes.frame { request(frame, of: window) }
        let asked = WindowFrameRequest(of: element)
        if !presented, asked.x == nil, asked.y == nil {
            window.center()
            if cascade > 0 {
                window.setFrameOrigin(NSPoint(
                    x: window.frame.origin.x + CGFloat(cascade * 24),
                    y: window.frame.origin.y - CGFloat(cascade * 24)))
            }
        }

        let arrangement = shownWindow.arrangement
        content.visiblePage = arrangement?.visiblePage
        content.showBottomView(of: arrangement?.type == .sidebarView ? nil : arrangement?.visiblePage)
        (arrangement?.appKit.view as? AppKitSidebarView)?.columnsChanged()
        content.set(
            page: arrangement?.appKit.presentableViews.first,
            overlays: shownWindow.overlays.compactMap { $0.children.first?.appKit.layoutItem },
            spansTitleBar: arrangement?.type == .sidebarView)
        if window.contentView !== content {
            content.frame = NSRect(origin: .zero, size: window.contentLayoutRect.size)
            content.autoresizingMask = [.width, .height]
            content.unclaimedKey = { [weak self] in self?.actsByShortcut(on: $0) ?? false }
            (window as? AppKitWindow)?.takesKey = { [weak self, weak window] key, modifiers in
                self?.takesKey(key, modifiers, in: window) ?? false
            }
            window.contentView = content
        }
        synchronizeModals(shownWindow.sheets.map(\.appKit))

        if let sizeLimits = changes.sizeLimits { self.sizeLimits = sizeLimits }
        if let sizeLimits { bound(sizeLimits, window) }
        if let traits = changes.traits { apply(traits, window) }
        if let hidden = changes.hidden { setHidden(hidden, window) }
        refreshChrome()
        host?.nativeWindowAvailable(window)

        guard !presented else {
            window.invalidateRestorableState()
            return
        }

        presented = true
        if presentsWindow, !hiddenByScene { window.makeKeyAndOrderFront(nil) }
    }

    /// What a frame moved of the window, shown again - its frame, its bounds, its traits, its bars' colors, a page's
    /// words on its bar - and nothing a frame cannot move: no window, sheet, menu or restorable state.
    func followFrame(in runtime: HostRuntime) {
        guard let element, let window else { return }
        let changes = shownWindow.show(element, in: runtime.sessionPhases)
        if let frame = changes.frame { request(frame, of: window) }
        if let sizeLimits = changes.sizeLimits {
            self.sizeLimits = sizeLimits
            bound(sizeLimits, window)
        }
        if let traits = changes.traits { apply(traits, window) }
        if let hidden = changes.hidden { setHidden(hidden, window) }
        refreshVisiblePageChrome()
    }

    /// Stands the window where the tree asks, each request alone: a size is the content area the title bar and
    /// toolbar do not cover, the window keeping its top edge; a place is counted from the top left of the screen's
    /// work area. A frame AppKit's 32-bit coordinates cannot hold - over which it raises - is not asked for.
    /// Design: docs/design/platforms/appkit/runtime.md#a-windows-frame
    private func request(_ frame: WindowFrameRequest, of window: NSWindow) {
        if frame.width != nil || frame.height != nil {
            var standing = window.frame
            let top = standing.maxY
            if let width = frame.width { standing.size.width = CGFloat(width) }
            if let height = frame.height { standing.size.height = CGFloat(height) + chromeHeight(of: window) }
            standing.origin.y = top - standing.size.height
            if Self.holds(standing) { window.setFrame(standing, display: presented) }
        }
        guard frame.x != nil || frame.y != nil else { return }

        guard let area = Self.workArea(window) else { return }
        var topLeft = NSPoint(x: window.frame.minX, y: window.frame.maxY)
        if let x = frame.x { topLeft.x = area.minX + CGFloat(x) }
        if let y = frame.y { topLeft.y = area.maxY - CGFloat(y) }
        let size = window.frame.size
        guard Self.holds(NSRect(x: topLeft.x, y: topLeft.y - size.height, width: size.width, height: size.height))
        else { return }
        window.setFrameTopLeftPoint(topLeft)
    }

    /// Whether every edge of `rect` stands in AppKit's 32-bit whole points (`GeometryArithmetic.pixels`).
    private static func holds(_ rect: NSRect) -> Bool {
        [rect.minX, rect.maxX, rect.minY, rect.maxY].allSatisfy { GeometryArithmetic.pixels(Double($0)) != nil }
    }

    /// The work area of the screen `window` stands on - the screen less its menu bar and the Dock - which a place
    /// is counted from.
    static var workArea: (NSWindow) -> NSRect? = { window in
        (window.screen ?? NSScreen.main)?.visibleFrame
    }

    /// Bounds the content area as the tree asks; AppKit bounds the whole content view, which reaches under the title
    /// bar and toolbar. What the tree leaves unsaid is the window's own.
    private func bound(_ limits: WindowSizeLimits, _ window: NSWindow) {
        let chrome = chromeHeight(of: window)
        let minimum = NSSize(
            width: limits.minimumWidth.map { CGFloat($0) } ?? nativeContentMinSize.width,
            height: limits.minimumHeight.map { CGFloat($0) + chrome } ?? nativeContentMinSize.height)
        window.contentMinSize = minimum
        window.contentMaxSize = NSSize(
            width: max(minimum.width, limits.maximumWidth.map { CGFloat($0) } ?? nativeContentMaxSize.width),
            height: max(minimum.height,
                limits.maximumHeight.map { CGFloat($0) + chrome } ?? nativeContentMaxSize.height))
        // A bounded window takes no full screen; its zoom grows it to its maximum instead.
        // Design: docs/design/platforms/appkit/runtime.md#a-windows-frame
        var behavior = nativeCollectionBehavior
        if limits.maximumWidth != nil || limits.maximumHeight != nil {
            behavior.remove(.fullScreenPrimary)
            behavior.insert(.fullScreenNone)
        }
        window.collectionBehavior = behavior
    }

    /// Makes the window what the tree says: its zoom and minimize buttons, the desktop through it, and whether it
    /// floats over the application's other windows.
    private func apply(_ traits: WindowTraits, _ window: NSWindow) {
        self.traits = traits
        window.standardWindowButton(.zoomButton)?.isEnabled = traits.isMaximizable ?? nativeAllowsZoom
        let allowsMinimizing = traits.isMinimizable ?? nativeAllowsMinimizing
        if allowsMinimizing {
            window.styleMask.insert(.miniaturizable)
        } else {
            window.styleMask.remove(.miniaturizable)
        }
        window.standardWindowButton(.miniaturizeButton)?.isEnabled = allowsMinimizing
        backdrop = traits.background.blur
        content.backdrop = backdrop
        // Its sheets stand on its background too.
        for modal in modals { modal.showGround() }
        window.level = traits.floatsOnTop ? .floating : .normal
    }

    /// Takes the window off the screen while its scene hides it, and back once it does not.
    private func setHidden(_ hidden: Bool, _ window: NSWindow) {
        hiddenByScene = hidden
        guard presented else { return }

        if hidden {
            if window.isVisible { window.orderOut(nil) }
        } else if presentsWindow {
            window.orderFront(nil)
        }
    }
}

extension AppKitWindowController {
    /// A key a view takes, pressed in this window or a sheet over it, handed to that view (`KeyPresses`): the view
    /// holding the keyboard, or for Escape a divider the hand moves on the page in front - and a shortcut stated more
    /// than once, sent by the host layer before AppKit hands it to the first button stating it. Whether one took it.
    /// Design: docs/design/types/keyboard.md#on-each-platform
    func takesKey(_ key: String, _ modifiers: NSEvent.ModifierFlags, in window: NSWindow?) -> Bool {
        guard let element, let runtime = host?.runtime, let pressed = AppKitShortcuts.shortcut(key: key, modifiers: modifiers)
        else { return false }
        let responder = window?.firstResponder, typing = AppKitShortcuts.typing(responder)
        let holder = KeyPresses.holder(under: element) { held in
            (held.native as? AppKitElement)?.view.map { AppKitFocus.holds($0, responder) } ?? false
        }
        return KeyPresses.press(
            pressed.key, modifiers: pressed.modifiers, focused: holder, page: shownWindow.frontPage, typing: typing,
            in: runtime)
            || KeyboardShortcuts.pressStatedTwice(pressed, under: element, in: runtime, typing: typing, focused: holder)
    }

    /// A key equivalent no view of `window` - this one, or a sheet over it - took reaching the toggle, the bar's item or
    /// the button menu's entry stating it (`KeyboardShortcuts.act`): AppKit holds no shortcut on a switch, a toolbar's
    /// item or an entry of a button's menu, and a check box takes the same road as a switch. A button's and a menu bar
    /// entry's are AppKit's own.
    /// Design: docs/design/types/keyboard.md#on-each-platform
    func actsByShortcut(on event: NSEvent, in window: NSWindow? = nil) -> Bool {
        guard let element, let runtime = host?.runtime,
              let shortcut = AppKitShortcuts.shortcut(
                key: event.charactersIgnoringModifiers ?? "", modifiers: event.modifierFlags),
              let target = KeyboardShortcuts.target(of: shortcut, under: element),
              [.toggle, .toolbarButton, .toolbarToggle].contains(target.type)
                || KeyboardShortcuts.isButtonMenuEntry(target)
        else { return false }
        if KeyboardShortcuts.givesWay(shortcut, to: AppKitShortcuts.typing((window ?? self.window)?.firstResponder)) {
            return false
        }
        KeyboardShortcuts.act(on: target, in: runtime)
        return true
    }
}

#endif
