// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import ImageIO
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// The UIKit host's runtime: the host layer's (`HostRuntime`) over UIKit's windows - each StateUI window in a
/// window scene iOS connected - and the core turned after each pass of the main run loop.
/// Design: docs/design/platforms/uikit/runtime.md
@MainActor
final class UIKitRuntime {
    static var log = HostLog(host: "UIKit", output: SystemLog.output(host: "UIKit"))

    /// The one runtime of the process, which every scene iOS connects shows a window of.
    static let shared = UIKitRuntime()

    /// Where the application's pictures are.
    static var resourceDirectory: URL?

    let frameClock: UIKitFrameClock

    /// Whether the user asked for less motion.
    let reducesMotion: () -> Bool

    /// Whether each window has a scene of its own, which the host asks iOS for and lets go with the window; a host
    /// under test stands its windows in the one scene it has, which stays.
    var ownsScenes = true

    private(set) lazy var runtime = HostRuntime(
        clock: frameClock, reducesMotion: reducesMotion,
        makeNative: { [unowned self] element in UIKitElement(element, host: self) },
        log: { UIKitRuntime.log.error($0) }, views: { UIKitElement.liveViewCount })

    /// Every StateUI window with the controller showing it.
    let roster = WindowRoster<UIKitWindowController>()

    /// Where kept values stand between launches.
    let preferences: UserDefaults

    /// What the application stands on - the theme, the locale, the battery, the network - as UIKit tells it.
    private(set) lazy var environment = UIKitEnvironment(core: runtime.core)

    /// UIKit's part of the acts every host performs, and the host layer's performer of them.
    private(set) lazy var actToolkit = UIKitActToolkit(runtime: self)
    /// UIKit's part of the files the user opens and saves, and of what iOS launches.
    private(set) lazy var fileToolkit = UIKitFileToolkit(runtime: self)
    private(set) lazy var acts = HostActPerformer(
        toolkit: actToolkit, files: fileToolkit, network: URLSessionNetwork(), answers: runtime.core,
        tree: { [unowned self] in runtime.tree })

    /// The key a scene's session keeps its window's record under, for iOS to hand back as it restores the scene.
    static let keptWindowKey = "StateUI.Window"

    /// The scenes iOS connected that no StateUI window stands in yet, each as the window it came in as.
    let restored = RestoredWindows<UIWindowScene>()

    /// What each StateUI scene keeps, by its key, for the records of its windows.
    var sceneValues = SceneValues()

    /// Whether iOS connected the scene the application launched in.
    private var launched = false

    private var started = false

    /// The turn after every pass of the main run loop, once the host has started.
    var turns: RunLoopTurns?

    /// The menu bar as it was last built.
    private var menuBarSaid: [MenuEntry.Said] = []

    init(
        clock: (() -> Double)? = nil, preferences: UserDefaults = .standard,
        reducesMotion: @escaping () -> Bool = { UIAccessibility.isReduceMotionEnabled }
    ) {
        frameClock = clock.map { UIKitFrameClock(now: $0, ticksWithTheDisplay: false) } ?? UIKitFrameClock()
        self.preferences = preferences
        self.reducesMotion = reducesMotion
        runtime.toolkit = self
        // Nothing renders before iOS connects the first scene: a window it kept opens its StateUI scene with what
        // that kept.
        runtime.pump.waitsForFirstWindow = true
        // On iOS the focus moves between the fields and editors the user types in, which say so.
        for name in [
            UITextField.textDidBeginEditingNotification, UITextField.textDidEndEditingNotification,
            UITextView.textDidBeginEditingNotification, UITextView.textDidEndEditingNotification,
        ] {
            NotificationCenter.default.addObserver(self, selector: #selector(typingChanged), name: name, object: nil)
        }
    }

    /// The field or editor the user types in, as UIKit said it began; nil once it ended.
    private weak var typing: UIView?
    private var focusReportQueued = false

    /// A field or an editor began or ended its typing: the focus moved with it.
    @objc func typingChanged(_ note: Notification) {
        switch note.name {
        case UITextField.textDidBeginEditingNotification, UITextView.textDidBeginEditingNotification:
            typing = note.object as? UIView
        default:
            if typing === note.object as AnyObject { typing = nil }
        }
        focusMoved()
    }

    /// The focus moved: every element following it hears where it is - on iOS a field or an editor holds it, or a
    /// view in it does.
    func focusMoved() {
        guard !focusReportQueued else { return }
        focusReportQueued = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            focusReportQueued = false
            runtime.tree.root?.reportFocus(in: runtime) { element in
                (element.native as? UIKitElement)?.view.map(UIKitElement.holdsFocus)
            }
        }
    }

    /// A field standing hidden once a pass is laid out gives up the keyboard, which UIKit leaves in a hidden view.
    /// Design: docs/design/platforms/uikit/pages.md#a-field-shown-nowhere
    func letHiddenFieldGo() {
        guard let field = typing, field.isFirstResponder else { return }
        var view: UIView? = field
        while let current = view {
            if current.isHidden {
                field.resignFirstResponder()
                return
            }
            view = current.superview
        }
    }

    /// Starts the runtime as the application launches: what the host realizes and what the device is, then a turn
    /// after every pass of the main run loop where the core has work.
    /// Design: docs/design/host/runtime.md#the-turn-on-apple
    func start() {
        guard !started else { return }
        started = true
        runtime.start(
            realizing: UIKitRegistrations.registry.realization, unrealized: UIKitRealization.unrealized,
            register: UIKitRealization.register,
            complainingTo: UIKitRuntime.log,
            environment: {
                reportEnvironment()
                environment.start(reportingChanges: { [weak self] report in self?.runtime.environmentChanged(report) })
            },
            kept: readKeptFromPreferences, turns: startTurns)
    }

    /// Lays out what waits in every window now, what each presents standing in it.
    func layOutWindows() {
        for (_, controller) in roster.windows { controller.window?.layoutIfNeeded() }
    }

    /// Takes a turn after every pass of the main run loop, where the core has work for one.
    /// Design: docs/design/host/runtime.md#the-turn-on-apple
    func startTurns() {
        guard turns == nil else { return }
        turns = RunLoopTurns(runtime.pump, laidOut: { [weak self] in self?.letHiddenFieldGo() })
    }

    /// Asks iOS for a scene for a window the tree holds and no scene stands for - on an iPad another window.
    private func requestScene() {
        UIApplication.shared.activateSceneSession(
            for: UISceneSessionActivationRequest(role: .windowApplication), errorHandler: { error in
                MainActor.assumeIsolated { Self.log.error("no scene for another window: \(error.localizedDescription)") }
            })
    }

    /// A scene's lifecycle moved: the window standing in it is in front of the user and activated, off the screen
    /// once in the background, and neither between.
    func scene(_ scene: UIWindowScene, movedTo phase: SessionPhase) {
        guard let shown = roster.windows.first(where: { $0.1.window?.windowScene === scene })?.0 else { return }
        window(shown, movedTo: Self.standing(in: scene, moved: phase))
    }

    /// Where a window stands for the user in `scene`, moved to `phase`: iPadOS keeps every window on screen active
    /// and dims those behind the one the user works in, which stand inactive.
    /// Design: docs/design/platforms/uikit/runtime.md#scenes
    private static func standing(in scene: UIWindowScene, moved phase: SessionPhase) -> SessionPhase {
        phase == .active && scene.traitCollection.activeAppearance == .inactive ? .inactive : phase
    }

    /// The user came to the window in `scene` or went to another: it stands in front, or behind, where its scene is
    /// active.
    private func frontMoved(in scene: UIWindowScene) {
        guard scene.activationState == .foregroundActive else { return }
        self.scene(scene, movedTo: .active)
    }

    /// `window`'s lifecycle moved: the host layer settles what that means for it, its scene and the application.
    func window(_ window: MountedElement, movedTo phase: SessionPhase) {
        roster.windows.first { $0.0 === window }?.1.toldPhase = phase
        runtime.windowStateChanged(window, inBackground: phase == .background, activated: phase == .active)
    }

    /// A window that came to stand in a scene already in front, or already behind, hears where it stands: its scene
    /// tells no move it made before the window stood in it.
    private func tellStandingPhases() {
        for (element, controller) in roster.windows where controller.toldPhase == nil {
            switch controller.window?.windowScene?.activationState {
            case .foregroundActive?:
                guard let scene = controller.window?.windowScene else { break }
                window(element, movedTo: Self.standing(in: scene, moved: .active))
            case .background?: window(element, movedTo: .background)
            default: break
            }
        }
    }

    /// The user closed the window standing in the scene `session` names - on an iPad, swiped it away.
    func closedByUser(_ session: UISceneSession) {
        guard let window = roster.windows.first(where: { $0.1.session === session })?.0 else { return }
        runtime.userClosed(window)
    }

    /// A scene iOS connected, which says what the display is and, the first, what theme the user chose: the window
    /// standing for its session comes back to it; else the window it kept comes in as its kind for its value; else a
    /// window the tree holds, waiting for the scene the host asked for, stands in it; else it is a new window.
    /// Design: docs/design/platforms/uikit/runtime.md#scenes
    func connect(_ scene: UIWindowScene) {
        environment.followTheme(of: scene)
        environment.reportDisplay(of: scene)
        let first = !launched
        launched = true

        if let standing = roster.windows.first(where: { $0.1.holds(scene.session) })?.1 {
            standing.stand(in: scene)
            return synchronizeWindows()
        }
        let kept = (scene.session.userInfo?[Self.keptWindowKey] as? String).flatMap(KeptWindow.init)
        if let kept, restored.accept(kept, native: scene, values: &sceneValues, in: runtime) {
            return runtime.pump.turn()
        }
        if !first, let waiting = roster.windows.first(where: { $0.1.session == nil })?.1 {
            waiting.stand(in: scene)
            return synchronizeWindows()
        }
        // The first is the window launch opens; any other, one more of the group with no name. A kept window no
        // scene declares now is a new one: iOS connected its scene, and the user is to see something in it.
        let new = KeptWindow(identifier: scene.session.persistentIdentifier)
        _ = restored.accept(new, native: scene, values: &sceneValues, in: runtime)
        runtime.pump.turn()
    }

    /// The system asked the application to open `addresses` in `scene`: each reaches a window by the host layer's
    /// rule - the scene's own where it stands and hears links.
    /// Design: docs/design/platforms/uikit/runtime.md#a-link-opened
    func openLinks(_ addresses: [String], in scene: UIWindowScene) {
        let window = roster.windows.first { $0.1.window?.windowScene === scene }?.0
        for address in addresses { runtime.openLink(address, in: window) }
    }

    /// A scene iOS let go of - in the background, to come back - takes its window with it; the StateUI window
    /// stands until its session comes back or the user closes it, and the theme is followed on a scene iOS holds.
    func disconnect(_ scene: UIWindowScene) {
        roster.windows.first { $0.1.window?.windowScene === scene }?.1.sceneLeft()
        environment.stopFollowingTheme(of: scene)
        if let held = roster.windows.lazy.compactMap({ $0.1.window?.windowScene }).first(where: { $0 !== scene }) {
            environment.followTheme(of: held)
        }
    }

    /// A scene keeps a value: every window of it writes it in its session's record, for whichever comes back first.
    func keepSceneValue(_ call: HostActCall) {
        guard sceneValues.keep(call.arguments) != nil else { return }
        keepRecords()
    }

    /// Writes each window's record in its scene's session: its kind, its value and what its StateUI scene keeps.
    private func keepRecords() {
        for (element, controller) in roster.windows {
            let scene = element.enclosing(type: .scene).map(SceneValues.key(of:)) ?? ""
            controller.keep { KeptWindow(of: element, identifier: $0, kept: sceneValues[scene]) }
        }
    }

    private func reportEnvironment() {
        runtime.core.setDeviceInfo(Self.deviceReport)
        runtime.core.setApplicationInfo(SystemFacts.application)
    }

    /// The device the application runs on, as the host reports it before the first render: a tablet or a phone.
    static var deviceReport: HostDeviceInfo {
        let device = UIDevice.current
        #if targetEnvironment(simulator)
        let isVirtual = true
        #else
        let isVirtual = false
        #endif
        return HostDeviceInfo(
            formFactor: device.userInterfaceIdiom == .pad ? .tablet : .phone, platform: "iOS", model: device.model,
            manufacturer: "Apple", name: device.name, platformVersion: device.systemVersion, isVirtual: isVirtual,
            searchEdge: device.userInterfaceIdiom == .phone ? .bottom : .top)
    }

    /// Shows every StateUI window in a window scene of its own, the first waiting one; a window the tree no longer
    /// holds lets its scene go.
    func synchronizeWindows() {
        guard let root = runtime.tree.root, root.type == .application else { return }

        sceneValues.keep(only: Set(SceneValues.scenes(of: root).map(SceneValues.key(of:))))
        roster.update(root: root, make: { [unowned self] element in
            let scene = restored.take(for: element)?.native
            if scene == nil, ownsScenes, launched { requestScene() }
            let controller = UIKitWindowController(element, scene: scene)
            controller.onFrontMoved = { [weak self] scene in self?.frontMoved(in: scene) }
            controller.onResizing = { [weak self] scene in self?.environment.displayMoved(for: scene) }
            return controller
        }, close: { [unowned self] closing in
            guard ownsScenes else { return closing.hide() }
            guard UIApplication.shared.supportsMultipleScenes else { return standAnew(insteadOf: closing) }
            bringBack(insteadOf: closing, staying: root.windows)
            closing.close()
        })
        acts.windowsOpen(roster.windows.map(\.element))
        for (element, controller) in roster.windows {
            controller.present(element, in: runtime)
            if let window = controller.window { UIKitKeyboardPlace.follow(window, for: element) }
        }
        keepRecords()
        tellStandingPhases()
        rebuildMenuBarWhereItChanged()
        runtime.displayCycle.hold()
    }

    /// The window closing leaves its scene, which iOS keeps on the screen of a device with no other: a new window
    /// stands in it, as the one launch opens, with nothing the closed one kept.
    /// Design: docs/design/platforms/uikit/runtime.md#scenes
    private func standAnew(insteadOf closing: UIKitWindowController) {
        let scene = closing.window?.windowScene
        closing.hide()
        guard let scene else { return }
        scene.session.userInfo?[Self.keptWindowKey] = nil
        Task { @MainActor [weak self] in self?.connect(scene) }
    }

    /// A window closing in front of the user leaves the one they were in before in front of them, where it stood
    /// under it - iPadOS shows the home screen once the scene in front goes.
    /// Design: docs/design/platforms/uikit/runtime.md#scenes
    private func bringBack(insteadOf closing: UIKitWindowController, staying: [MountedElement]) {
        guard let back = runtime.sessionPhases.activatedLast(among: staying) ?? staying.first,
              let controller = roster.windows.first(where: { $0.0 === back })?.1,
              let session = controller.session,
              Self.bringsBack(closing: closing.window?.windowScene?.activationState,
                              staying: controller.window?.windowScene?.activationState)
        else { return }
        UIApplication.shared.activateSceneSession(
            for: UISceneSessionActivationRequest(session: session), errorHandler: { error in
                MainActor.assumeIsolated { Self.log.error("no window to come back to: \(error.localizedDescription)") }
            })
    }

    /// Whether the window staying is brought back as one in scene `closing` closes: only from under it - the closing
    /// one in front, the staying one off the screen. One on the screen beside it stays where and as big as it is:
    /// brought back, iPadOS would stand it in the closing window's place, at its size.
    static func bringsBack(closing: UIScene.ActivationState?, staying: UIScene.ActivationState?) -> Bool {
        let shown: (UIScene.ActivationState?) -> Bool = { $0 == .foregroundActive || $0 == .foregroundInactive }
        return shown(closing) && !shown(staying)
    }

    /// The menus the user's window's page puts on the application's menu bar, as the host layer composes them.
    var pageMenus: [MenuEntry] {
        roster.windows.first { $0.1.window === userWindow }?.1.pageMenus ?? []
    }

    /// Those menus as UIKit's main menu takes them, each under an identifier of its own.
    var menuBar: [UIMenu] {
        pageMenus.enumerated().map { index, menu in
            UIKitMenus.menu(
                menu.entries, title: menu.title,
                identifier: UIMenu.Identifier("stateui.menu.\(menu.standard?.description ?? String(index))"),
                inReach: menu.isEnabled)
        }
    }

    /// Asks UIKit to build its main menu again where the page's menus show something else now - a word, a check, a
    /// mark, a picture - or stand for other elements (`MenuEntry.Said`): UIKit changes no built menu in place.
    /// Design: docs/design/platforms/uikit/pages.md#menus
    private func rebuildMenuBarWhereItChanged() {
        let said = pageMenus.map(\.said)
        guard said != menuBarSaid else { return }
        menuBarSaid = said
        menuBarBuildsForTesting += 1
        UIMenuSystem.main.setNeedsRebuild()
    }

    /// How many times UIKit was asked to build its main menu again.
    private(set) var menuBarBuildsForTesting = 0

    /// The window the user is looking at: the key one, else the first.
    var userWindow: UIWindow? {
        roster.windows.first { $0.1.window?.isKeyWindow == true }?.1.window ?? roster.windows.first?.1.window
    }

    /// The window element whose window is `window`.
    func element(of window: UIWindow) -> MountedElement? {
        roster.windows.first { $0.controller.window === window }?.element
    }

    /// The root of the user's window, which presents a question, a dialog or a preview over what the window shows.
    var userRoot: UIKitRootViewController? {
        userWindow?.rootViewController as? UIKitRootViewController
    }

    /// The window a window's act asks in: the one `element` stands in, or, where nil, the one the user is looking
    /// at; nil where `element` stands in no window shown.
    func window(asked element: MountedElement?) -> UIWindow? {
        guard let element else { return userWindow }
        return roster.controller(of: element)?.window
    }

    /// The root of the window a window's act asks in (`window(asked:)`).
    func root(asked element: MountedElement?) -> UIKitRootViewController? {
        window(asked: element)?.rootViewController as? UIKitRootViewController
    }

    /// A picture the application ships, by its name: its own file, else its drawing (`PictureArithmetic.drawnFiles`),
    /// each at the pixels a point it holds - read from exactly that file, as UIKit's own reading of a path would take
    /// a `@3x` file beside it for it. No name asks for no picture.
    static func image(named name: String) -> UIImage? {
        guard !name.isEmpty else { return nil }
        for drawn in PictureArithmetic.drawnFiles(for: name) {
            guard let path = resourceDirectory?.appendingPathComponent(drawn.file).path,
                  let data = FileManager.default.contents(atPath: path),
                  let image = UIImage(data: data, scale: CGFloat(drawn.scale))
            else { continue }
            // Named by the name it was asked for, which reads it back.
            image.accessibilityIdentifier = name
            return image
        }
        log.error("no picture named \(name) in the application's images")
        return nil
    }

    /// The picture the application's files hold for `asked` (`PictureArithmetic.standing`): one picture a file,
    /// whichever theme asked for it.
    private static func standing(_ asked: HostPicture) -> HostPicture {
        asked.standing(drawn: true) { file in
            resourceDirectory.map { FileManager.default.fileExists(atPath: $0.appendingPathComponent(file).path) } ?? false
        }
    }

    /// The native image for a picture, made once: a file the application ships, the SF Symbol for an icon - a
    /// template, drawn in the color of what holds it - or the bytes decoded at a point a pixel. Each is named by its
    /// identity.
    static func image(_ asked: HostPicture) -> UIImage? {
        let picture = standing(asked)
        return pictures.image(picture) {
            let image: UIImage? = switch picture {
            case .file(let name): image(named: name)
            case .icon(let icon): UIImage(systemName: icon.sfSymbol)
            case .bytes(let bytes): UIImage(data: Data(bytes), scale: 1)
            }
            image?.accessibilityIdentifier = picture.identity
            return image
        }
    }

    /// The frames of a picture holding more than one - a GIF, an animated WebP - as ImageIO reads them, each named as
    /// the picture is, and how long they run together; nil for a still picture. Read for the view showing it alone.
    /// Design: docs/design/platforms/uikit/drawing.md#a-pictures-frames
    static func frames(_ asked: HostPicture) -> (images: [UIImage], duration: Double)? {
        let picture = standing(asked)
        let read: (data: Data, scale: Double)?
        switch picture {
        case .file(let name):
            read = PictureArithmetic.drawnFiles(for: name).lazy.compactMap { drawn in
                resourceDirectory.flatMap { FileManager.default.contents(atPath: $0.appendingPathComponent(drawn.file).path) }
                    .map { (data: $0, scale: Double(drawn.scale)) }
            }.first
        case .bytes(let bytes): read = (Data(bytes), 1)
        case .icon: read = nil
        }
        guard let read, let source = CGImageSourceCreateWithData(read.data as CFData, nil),
              CGImageSourceGetCount(source) > 1 else { return nil }
        var (images, duration) = ([UIImage](), 0.0)
        for index in 0..<CGImageSourceGetCount(source) {
            guard let frame = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            let image = UIImage(cgImage: frame, scale: CGFloat(read.scale), orientation: .up)
            image.accessibilityIdentifier = picture.identity
            images.append(image)
            duration += delay(of: source, at: index)
        }
        return images.count > 1 ? (images, duration) : nil
    }

    /// How long frame `index` stands, as its file says; a tenth of a second where it says none or next to nothing.
    private static func delay(of source: CGImageSource, at index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let webP = properties?[kCGImagePropertyWebPDictionary] as? [CFString: Any]
        let said = [gif?[kCGImagePropertyGIFUnclampedDelayTime], gif?[kCGImagePropertyGIFDelayTime],
                    webP?[kCGImagePropertyWebPUnclampedDelayTime], webP?[kCGImagePropertyWebPDelayTime]]
            .lazy.compactMap { $0 as? Double }.first ?? 0
        return said > 0.01 ? said : 0.1
    }

    /// The pictures made, and their glyphs at each height: each found again while a view shows it, the latest asked
    /// for kept within the host layer's budget until the system says memory runs short.
    static let pictures: PictureCache<UIImage> = {
        let pictures = PictureCache<UIImage>(pixels: { $0.cgImage.map { $0.width * $0.height } ?? 0 })
        pictures.letGoOfKeptWhenMemoryRunsShort()
        return pictures
    }()

    /// The picture as a bar or a tab shows it: `height` points tall and as wide as its shape makes it
    /// (`PictureArithmetic.glyph`) - its own pixels, drawn smaller; a symbol as UIKit sizes it there.
    /// Design: docs/design/platforms/uikit/pages.md#pictures-on-the-bars
    static func glyph(_ asked: HostPicture, height: Double) -> UIImage? {
        let picture = standing(asked)
        if case .icon = picture { return image(picture) }
        return pictures.image(picture, height: height) {
            guard let image = image(picture) else { return nil }
            guard let pixels = image.cgImage, image.size.height > 0 else { return image }
            let size = PictureArithmetic.glyph(
                Size(width: image.size.width, height: image.size.height), height: height)
            let glyph = UIImage(
                cgImage: pixels, scale: image.scale * image.size.height / size.height, orientation: image.imageOrientation)
                .withRenderingMode(image.renderingMode)
            glyph.accessibilityIdentifier = picture.identity
            return glyph
        }
    }
}

extension UIKitRuntime: RuntimeToolkit {
    var localClock: HostLocalClock { SystemFacts.clock }

    func presentRendered(touchedChrome: Bool) {
        if touchedChrome { synchronizeWindows() } else { tellStandingPhases() }
        for popover in runtime.tree.takeWaitingPopovers() { popover.uiKit.configurePopover() }
    }

    func presentFrame(movedChrome: Bool) {
        if movedChrome { synchronizeWindows() }
    }

    func fitSheets() {
        roster.controllers.forEach { $0.fitSheets() }
    }

    func perform(_ call: HostActCall) {
        acts.perform(call)
    }

    func open(link address: String) {
        acts.open(link: address)
    }

    func focus(_ element: MountedElement) {
        acts.focus(element)
    }

    func cancelBarSearch(_ element: MountedElement) {
        guard let field = (element.native as? UIKitElement)?.view as? UIKitBarSearchView else { return }
        field.closeBarSearch()
    }

    func turn(_ toggle: MountedElement) {
        ((toggle.native as? UIKitElement)?.view as? any UIKitToggling)?.turnAsTheUser()
    }
}
#endif
