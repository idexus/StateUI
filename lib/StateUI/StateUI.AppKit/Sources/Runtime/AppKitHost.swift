// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import Foundation
import QuartzCore
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// Runs a StateUI application as native AppKit controls in the current process.
///
/// The host materializes StateUI's application structure, page containers,
/// foundational layouts and controls as AppKit objects. A control this host
/// does not present shows as a diagnostic label in its place.
@MainActor
public enum AppKitHost {
    /// Starts `NSApplication`, displays the application already registered
    /// with `Application.register()`, and ends the process as the application ends.
    ///
    /// - Parameters:
    ///   - resourceDirectory: where the application's pictures are; nil shows the `Images` the program carries -
    ///     in its bundle, as the stateui tool builds every application, or in the `Resources` beside an unbundled one.
    ///   - applicationIcon: the complete image shown for the running application; nil shows the
    ///     `Resources/AppIcon/appicon_macos.svg` beside the program, and a bundle shows its own.
    public static func run(
        resourceDirectory: URL? = nil,
        applicationIcon: URL? = nil
    ) -> Never {
        let carried = AppKitCarriedArtwork(program: Bundle.main.executableURL, bundleResources: Bundle.main.resourceURL)
        let application = NSApplication.shared
        let delegate = AppKitApplicationDelegate(resourceDirectory: resourceDirectory ?? carried.images)

        application.setActivationPolicy(.regular)
        if let iconFile = applicationIcon ?? carried.icon, let icon = NSImage(contentsOf: iconFile) {
            application.applicationIconImage = icon
        }
        application.delegate = delegate
        // The menu bar speaks the user's language, so the core hears it first.
        CoreLink().setLocaleInfo(SystemFacts.locale)
        configureMainMenu(application: application, delegate: delegate)
        application.run()

        withExtendedLifetime(delegate) {}
        exit(0)
    }

    private static func configureMainMenu(
        application: NSApplication,
        delegate: AppKitApplicationDelegate
    ) {
        let main = mainMenu(newWindow: delegate)
        application.windowsMenu = main.items.first { $0.identifier == AppKitMenus.identifier(.window) }?.submenu
        application.mainMenu = main
    }

    /// The menu bar every StateUI application stands with: the application's own, File with a new window for
    /// `newWindow`, Edit with the text commands a field answers through the responder chain, and Window - in the
    /// system's language, as the library's own words. A page's menus join it as it shows.
    /// Design: docs/design/platforms/appkit/runtime.md#the-menu-bar
    static func mainMenu(newWindow: AnyObject?) -> NSMenu {
        let main = AppKitMainMenu()
        let name = ProcessInfo.processInfo.processName
        let core = CoreLink()
        let (words, edit) = (core.menuWords, core.editWords)

        let applicationMenu = NSMenu()
        applicationMenu.addItem(
            withTitle: "\(words.quit) \(name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(submenu: applicationMenu, titled: name)

        let fileMenu = NSMenu(title: words.file)
        let newWindowItem = NSMenuItem(
            title: words.newWindow, action: #selector(AppKitApplicationDelegate.newWindow(_:)), keyEquivalent: "n")
        newWindowItem.target = newWindow
        fileMenu.addItem(newWindowItem)
        main.addItem(submenu: fileMenu, titled: words.file, standard: .file)

        let editMenu = NSMenu(title: words.edit)
        editMenu.addItem(withTitle: edit.undo, action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: edit.redo, action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: edit.cut, action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: edit.copy, action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: edit.paste, action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: edit.delete, action: #selector(NSText.delete(_:)), keyEquivalent: "")
        editMenu.addItem(withTitle: edit.selectAll, action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(submenu: editMenu, titled: words.edit, standard: .edit)

        let windowMenu = NSMenu(title: words.window)
        windowMenu.addItem(
            withTitle: words.minimize, action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(
            withTitle: words.bringAllToFront, action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        main.addItem(submenu: windowMenu, titled: words.window, standard: .window)
        return main
    }
}

private extension NSMenu {
    /// Adds `submenu` to the bar under `title`, known as the platform's `standard` menu where it is one.
    func addItem(submenu: NSMenu, titled title: String, standard: StandardMenu? = nil) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        item.identifier = standard.map(AppKitMenus.identifier)
        addItem(item)
    }
}

@MainActor
final class AppKitApplicationDelegate: NSObject, NSApplicationDelegate {
    private let host: AppKitRuntime

    init(resourceDirectory: URL?) {
        host = AppKitRuntime(resourceDirectory: resourceDirectory)
        super.init()
        AppKitRestorationBroker.shared.host = host
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        host.start()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        host.openLinks(urls.map(\.absoluteString))
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        host.reopen(hasVisibleWindows: flag)
        return true
    }

    func applicationDidHide(_ notification: Notification) {
        host.applicationHidden(true)
    }

    func applicationDidUnhide(_ notification: Notification) {
        host.applicationHidden(false)
    }

    func applicationWillTerminate(_ notification: Notification) {
        host.runtime.ending()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    @objc func newWindow(_ sender: Any?) {
        host.openNewWindow()
    }
}
#endif
