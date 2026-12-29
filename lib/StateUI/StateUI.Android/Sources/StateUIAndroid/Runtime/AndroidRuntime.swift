// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// The Android Views runtime: the mounted tree over Android views, the activity's window around it, and the turn.
/// Design: docs/design/platforms/android/runtime.md#the-android-views-runtime
@MainActor
final class AndroidRuntime {
    /// What the host says for whoever reads its log: logcat, or wherever a test listens. Written from JNI's load too,
    /// before any actor runs.
    nonisolated(unsafe) static var log = HostLog(host: "Android", output: AndroidLog.log)

    /// The one runtime of the process, made when the activity starts it.
    static var shared: AndroidRuntime?

    /// The context every view is made in: the activity.
    static var context: jobject { shared!.context.reference }

    /// The window element the activity shows - a question and a file dialog stand over it - else the tree's root.
    static var window: MountedElement? {
        shared?.runtime.tree.root.flatMap { $0.first(type: .window) ?? $0 }
    }

    /// The window a window's act asks in: the one the activity shows, where the act names it or none; nil for
    /// another.
    static func window(asked element: MountedElement?) -> MountedElement? {
        guard let window, element == nil || element?.enclosing(type: .window) === window else { return nil }
        return window
    }

    /// Pixels per point, the display's density.
    static var density: Double { shared?.density ?? 1 }

    let frameClock: AndroidFrameClock

    /// Whether the user asked for less motion: every animation arrives at once.
    let reducesMotion: () -> Bool

    /// The parts every host holds alike - the core's link, the motions, the display cycle, the mounted tree and
    /// the turn - each element's Android half an `AndroidElement`.
    private(set) lazy var runtime = HostRuntime(
        clock: frameClock, reducesMotion: reducesMotion,
        makeNative: { [unowned self] element in AndroidElement(element, host: self) },
        log: { AndroidRuntime.log.error($0) }, views: { AndroidView.liveCount })

    private let context: JavaObject

    /// The view the page is shown in: the activity's root.
    let root: JavaObject
    private(set) var density: Double

    /// What the first window shows, by the host layer's rule: its arrangement of pages, its sheets, its overlays.
    private let shownWindow = ShownWindow()

    /// The words the status bar shows over the window's top: those of the bar the window's visible stack paints
    /// under it - light on a dark band - else the theme's.
    /// Design: docs/design/platforms/android/pages.md#the-bar
    private(set) var statusWords = AndroidBarView.Words.platform

    /// Gives the status bar the words of the bar under it - the visible stack's, a page's own, a detail's, of the sheet
    /// filling the window or the arrangement - as the window shows, as a bar is shown again and as the window turns.
    func showStatusWords() {
        let arrangement = sheets.fillingTheWindow ?? shownWindow.arrangement
        // As a stack's below: past a top inset the bar stands below it.
        let alone = arrangement?.visiblePage.flatMap {
            $0.showsItsOwnBar && !$0.standsPastAnArrangementsInset(at: .top) ? $0 : nil
        }
        let standalone = alone.map { AndroidBarView.Words(on: $0.barColors.background) }
            ?? arrangement?.android.detailBarsWords ?? .platform
        let words = arrangement?.visibleNavigationStack.map { stack -> AndroidBarView.Words in
            // Past a top inset the bar stands below it, the window's own color under the status bar.
            guard stack.arrangedChildren.last?.showsTheStacksBar ?? true,
                  stack.visiblePage?.standsPastAnArrangementsInset(at: .top) != true
            else { return .platform }
            return AndroidBarView.Words(on: (stack.visiblePage?.barColors ?? stack.barColors).background)
        } ?? standalone
        guard words != statusWords else { return }
        statusWords = words
        Java.callStatic(JavaAPI.views, JavaAPI.statusWords, .object(context.reference), .int(words.rawValue))
    }

    /// The application's scenes as they stand, kept for its next start - one for the process, handed from each
    /// activity to the next.
    private(set) var scenes = SceneKeeper()

    /// Whether the activity was last told there is a way back.
    private var handlesBack = false

    /// Whether the tree held a window at the last render: one gone since finishes the activity.
    private var windowStood = false

    /// The title the activity was last given, as the first window says it; none before any window says.
    private(set) var windowTitle: String??

    /// A runtime showing its page in `root`, on the display's clock or on `clock`,
    /// with the motion the user's settings allow or as `reducesMotion` says.
    init(
        context: JavaObject, root: JavaObject, density: Double,
        clock: (() -> Double)? = nil, reducesMotion: @escaping () -> Bool = { AndroidRuntime.animationsRemoved() }
    ) {
        self.context = context
        self.root = root
        self.density = density
        frameClock = clock.map { AndroidFrameClock(now: $0, ticksWithTheDisplay: false) } ?? AndroidFrameClock()
        self.reducesMotion = reducesMotion
        runtime.toolkit = self
    }

    /// Whether the user turned the system's animations off, which StateUI reads as asking for less motion.
    /// Design: docs/design/platforms/android/motion.md#less-motion
    static func animationsRemoved() -> Bool {
        !Java.callStaticBool(JavaAPI.valueAnimator, JavaAPI.areAnimatorsEnabled)
    }

    /// Starts the host in an activity's root, then rings the doorbell for everything after its first render.
    /// An activity after the first takes over the scene the one before showed, rendered whole; where Back ended
    /// that scene, the scenes kept come back, as for the first activity.
    /// Design: docs/design/platforms/android/runtime.md#a-later-activity
    @discardableResult
    static func start(context: JavaObject, root: JavaObject, density: Double) -> AndroidRuntime {
        let previous = shared
        let sceneStands = previous?.runtime.tree.root?.children.contains { $0.type == .scene } == true
        previous?.runtime.endPresentation()
        // What the runtime before laid in its root leaves with its tree: the same root, at a new density, holds the
        // new window alone.
        if let previous { Java.call(previous.root.reference, JavaAPI.removeAllViews) }

        let host = AndroidRuntime(context: context, root: root, density: density)
        shared = host
        // The same root - a new density - is watched already.
        if previous.map({ Java.jni.IsSameObject(Java.env, $0.root.reference, root.reference) == 0 }) ?? true {
            host.watchLayout()
            host.watchFocus()
        }
        if let previous { host.scenes = previous.scenes }
        host.start(restoringKept: previous == nil, restoringScenes: !sceneStands, turns: AndroidDoorbell.install)
        AndroidMainQueue.watch()
        if previous != nil {
            // The activity before left its dialogs unanswered: the question showing is asked again in this one.
            actToolkit.forgetDialogs()
            acts.askAgain()
        }
        return host
    }

    /// Hears every layout pass and scroll of the root's window: where a view stands may have moved.
    /// Design: docs/design/platforms/android/layout.md#where-a-view-stands
    private func watchLayout() {
        let listener = Java.new(JavaAPI.listener, JavaAPI.newListener, .long(0))
        let observer = Java.callObject(root.reference, JavaAPI.getViewTreeObserver)!
        withExtendedLifetime(listener) {
            Java.call(observer, JavaAPI.addOnGlobalLayoutListener, .object(listener.reference))
            Java.call(observer, JavaAPI.addOnScrollChangedListener, .object(listener.reference))
        }
        Java.release(local: observer)
        followDrawing()
    }

    /// Follows the drawing of the root's window: before each frame is drawn, what reads a frame says where it stands,
    /// and what that changes is laid out again in the same pass (`StateUIDrawing`).
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    func followDrawing() {
        Java.callStatic(JavaAPI.drawing, JavaAPI.followDrawing, .object(root.reference))
    }

    /// The pages the window presents over its page.
    private lazy var sheets = AndroidSheets(root: root, reducesMotion: reducesMotion)
    var sheetsForTesting: AndroidSheets { sheets }

    /// Android's part of the acts every host performs, the files the user opens and saves and what the system
    /// launches, and the host layer's performer of them - the process's: a question, a document chosen or a script
    /// outlives the activity it began in, which Android may make again meanwhile, and acts in the one standing now.
    /// Design: docs/design/platforms/android/runtime.md#acts
    private static let actToolkit = AndroidActToolkit(core: CoreLink())
    private static let files = AndroidFileToolkit()
    private static let network = AndroidNetworkToolkit()
    private static let acts = HostActPerformer(
        toolkit: actToolkit, files: files, network: network, answers: CoreLink(),
        tree: { AndroidRuntime.shared?.runtime.tree })
    var actToolkit: AndroidActToolkit { Self.actToolkit }
    var fileToolkit: AndroidFileToolkit { Self.files }
    private var acts: HostActPerformer { Self.acts }

    /// An act waiting under a ticket was answered - a dialog, a script: its caller resumes in a job of its own.
    static func answered(ticket: Int64, accepted: Bool, words: String?) {
        actToolkit.answered(ticket: ticket, accepted: accepted, words: words)
    }

    /// The choice of actions waiting under a ticket was answered by the action at `place`.
    func actionChosen(ticket: Int64, place: Int) {
        actToolkit.actionChosen(ticket: ticket, place: place)
    }

    /// The tickets of the scripts waiting for their answer, oldest first.
    var waitingScripts: [Int64] {
        actToolkit.waitingScripts
    }

    /// The document picker under `ticket` closed: its caller resumes with the documents chosen.
    func filesChosen(ticket: Int64, addresses: [String], names: [String], failure: String?) {
        fileToolkit.chose(ticket: ticket, addresses: addresses, names: names, failure: failure)
    }

    /// The document read under `ticket`: its caller resumes with its bytes.
    static func fileRead(ticket: Int64, bytes: [UInt8], failure: String?) {
        files.read(ticket: ticket, bytes: bytes, failure: failure)
    }

    /// The request under `ticket` was answered, or failed: its caller resumes.
    static func requestAnswered(ticket: Int64, status: Int, headers: [String], body: [UInt8], failure: String?) {
        Self.network.answered(ticket: ticket, status: status, headers: headers, body: body, failure: failure)
    }

    /// What was launched under `ticket` was taken, or not: its caller resumes.
    static func launched(ticket: Int64, taken: Bool) {
        files.launched(ticket: ticket, taken: taken)
    }

    /// Starts the runtime in the host layer's order, told what the host stands on and, `restoringKept`, what it
    /// kept; the application renders whole - where no activity shows a scene, the scenes kept for this start come
    /// back first, else the window launch opens - and `turns` posts the turns after it.
    /// Design: docs/design/host/runtime.md#starting
    func start(restoringKept: Bool = false, restoringScenes: Bool = true, turns: () -> Void = {}) {
        runtime.start(
            realizing: AndroidRegistrations.registry.realization, unrealized: AndroidRealization.unmade,
            register: AndroidRealization.register,
            complainingTo: AndroidRuntime.log,
            environment: { AndroidEnvironment.report(to: runtime.core, activity: context.reference) },
            kept: { if restoringKept { AndroidKeptValues.readKept(into: runtime.core, context: context.reference) } },
            windows: {
                if restoringScenes { scenes.restore(AndroidKeptValues.readScenes(context: context.reference), in: runtime) }
                runtime.pump.turn()
            },
            turns: turns)
    }

    /// A scene keeps a value, kept with the scenes for the next start.
    func keepSceneValue(_ call: HostActCall) {
        if scenes.keep(call.arguments), let text = scenes.changed(root: runtime.tree.root) {
            AndroidKeptValues.writeScenes(text, context: context.reference)
        }
    }

    /// The activity's lifecycle moved: its one window stands activated in front of the user (onResume), off the
    /// screen once stopped (onStop), and neither between; the host layer settles what that means for the
    /// application, its scene and its window, each rendered before the next. An activity paused and stopped only
    /// to be made again for a new configuration moves nothing: the next resumes at once.
    /// Design: docs/design/platforms/android/runtime.md#the-activitys-lifecycle
    func setPhase(_ phase: SessionPhase, beingMadeAgain: Bool = false) {
        guard !beingMadeAgain else { return }
        actToolkit.phaseTurned(phase)
        guard let window = runtime.tree.root?.first(type: .window) else {
            runtime.core.setApplicationPhase(phase)
            return runtime.pump.turn()
        }
        runtime.windowStateChanged(window, inBackground: phase == .background, activated: phase == .active)
    }

    /// The activity is finishing - Back, or the application finished it: the user closed its window, which hears it
    /// is going, and its scene that the window closed; then what waited over it is answered as dismissed, once the
    /// window went, as every host answers what stood over a window gone.
    /// Design: docs/design/host/runtime.md#questions-for-the-user
    func destroying() {
        if let window = runtime.tree.root?.first(type: .window) { runtime.userClosed(window) }
        Self.endActs()
        guard Self.shared === self else { return }
        stopWatchingFocus()
        runtime.toolkit = nil
        runtime.endPresentation()
        Java.call(root.reference, JavaAPI.removeAllViews)
        Self.shared = nil
    }

    /// Answers every question and picker still waiting as dismissed: the activity they were asked over finished,
    /// and the next activity of the process asks afresh.
    static func endActs() {
        acts.dismissAll()
        actToolkit.forgetDialogs()
        files.forgetDialogs()
    }

    /// The zone, the clock, the battery, the network or an accessibility setting changed.
    func environmentChanged() {
        runtime.environmentChanged { AndroidEnvironment.reportChanging(to: runtime.core, context: context.reference) }
    }

    /// The activity's configuration changed - the display turned or resized: the core is told what stands now,
    /// and the window laid out again, its sheets standing on a card or on the whole window as its width now asks.
    /// Pixels a point changing - the display's size, another screen - make the window
    /// again at the new density, as an activity Android makes again does.
    /// Design: docs/design/platforms/android/runtime.md#a-later-activity
    func configured() {
        let density = AndroidEnvironment.density(of: context.reference)
        guard density == self.density else {
            AndroidRuntime.start(context: context, root: root, density: density)
            return
        }
        runtime.environmentChanged {
            AndroidEnvironment.report(to: runtime.core, activity: context.reference)
            Java.call(root.reference, JavaAPI.requestLayout)
        }
        sheets.standAtTheirSizes()
        standUnderTheWindowsInsets()
        showStatusWords()
    }

    /// The safe area's top left in the window, in points: where the page's root stands.
    var safeAreaOrigin: Point {
        let window = Java.ints([0, 0])
        Java.call(root.reference, JavaAPI.getLocationInWindow, .object(window))
        var pixels: [Int32] = [0, 0]
        pixels.withUnsafeMutableBufferPointer { Java.jni.GetIntArrayRegion(Java.env, window, 0, 2, $0.baseAddress) }
        Java.release(local: window)
        return Point(x: Double(pixels[0]) / density, y: Double(pixels[1]) / density)
    }

    /// The color the activity's window was last painted in behind its pages; nil while it keeps its own.
    private var paintedBackground: Int32?

    /// Paints the activity's window behind its pages as the window's element says, and gives it the theme's own back
    /// once it says none - a window never painted keeps whatever it shows.
    private func showBackground(_ background: MemberValue?) {
        let argb = background.flatMap { HostBrush($0).firstColor }.flatMap(AndroidView.argb)
        guard argb != paintedBackground else { return }
        paintedBackground = argb
        Java.frame {
            Java.callStatic(
                JavaAPI.environment, JavaAPI.setWindowBackground, .object(context.reference), .int(argb ?? 0),
                .bool(argb != nil))
        }
    }

    /// Names the activity after the first window: the title its chrome shows, the visible page's that names it first.
    private func showTitle(of window: MountedElement) {
        let title = WindowChrome(window: window, arrangement: shownWindow.arrangement).title
        guard windowTitle != .some(title) else { return }

        windowTitle = .some(title)
        Java.frame {
            Java.callStatic(
                JavaAPI.environment, JavaAPI.setWindowTitle, .object(context.reference),
                .object(title.flatMap(Java.string)))
        }
    }

    /// Shows what the first window asks for: its arrangement of pages in the activity's root, its overlays over
    /// them, and the pages its modal stack presents over those, each with its own overlays. The host layer tells the page the user sees and the
    /// window made.
    /// Design: docs/design/platforms/android/pages.md#the-windows-overlays
    private func showWindow() {
        guard let window = runtime.tree.root?.first(type: .window) else { return }
        let changes = shownWindow.show(window, in: runtime.sessionPhases)
        showTitle(of: window)
        if let traits = changes.traits {
            showBackground(traits.background.painted)
            for page in window.pages { (page.native as? AndroidElement)?.paintBackground() }
            // The surfaces over the page stand on it too: the sheets, and the sidebars over the detail.
            sheets.ground()
            for split in window.sidebarViews { (split.native as? AndroidElement)?.groundSidebar() }
        }
        if let (_, arrangement) = changes.arrangement {
            // The arrangement shown before leaves alone; the new one stands under the overlays and the sheets.
            if let leaving = shownArrangement { Java.call(root.reference, JavaAPI.removeView, .object(leaving.reference)) }
            shownArrangement = arrangement?.android.standingView
            if let page = shownArrangement {
                page.forgetPlace()
                Java.call(root.reference, JavaAPI.addViewAt, .object(page.reference), .int(0))
            }
        }
        if let sheets = changes.sheets { self.sheets.present(sheets) }
        if let sheetOverlays = changes.sheetOverlays { sheets.lay(sheetOverlays) }
        // Another tab in a stack or beside a sidebar brings the bar around it another page's items, with no render.
        ([shownWindow.arrangement].compactMap { $0 } + shownWindow.sheets).forEach { $0.android.refreshBars() }
        showPageBars(of: window)
        standUnderTheWindowsInsets()
        showStatusWords()

        // The window's overlays lie over its arrangement and under its sheets, the first lowest; they take no touch
        // beside what they hold, which goes on to the page under them.
        let overlays = shownWindow.overlays.compactMap(\.android.view)
        if !overlays.elementsEqual(shownOverlays, by: ===) {
            for leaving in shownOverlays { Java.call(root.reference, JavaAPI.removeView, .object(leaving.reference)) }
            let first: Int32 = shownArrangement == nil ? 0 : 1
            for (place, overlay) in overlays.enumerated() {
                overlay.forgetPlace()
                Java.call(root.reference, JavaAPI.addViewAt, .object(overlay.reference), .int(first + Int32(place)))
            }
            shownOverlays = overlays
        }
    }

    /// The overlays' views the root holds now, the first lowest, let go of as the window stops showing them.
    private var shownOverlays: [AndroidView] = []

    /// The view of the arrangement the window shows, standing first in the root.
    private var shownArrangement: AndroidView?

    /// What stands over the activity's root on each edge, in points: the system's bars and a cutout, and the keyboard
    /// at the bottom - Android draws the root edge to edge.
    /// Design: docs/design/platforms/android/pages.md#the-safe-area
    private(set) var windowInsets = Clearance.none

    /// Whether the on-screen keyboard stands over the root.
    private(set) var keyboardStands = false

    /// What hears the focus move in the root's window, while the runtime watches it.
    private var focusWatch: JavaObject?

    /// Hears every move of the focus in the root's window - the window's own listener, which a view's own focus
    /// listener does not reach as the focus moves between the views a layout holds.
    /// Design: docs/design/host/runtime.md#the-focus
    func watchFocus() {
        guard focusWatch == nil else { return }
        let listener = Java.new(JavaAPI.listener, JavaAPI.newListener, .long(0))
        let observer = Java.callObject(root.reference, JavaAPI.getViewTreeObserver)!
        Java.call(observer, JavaAPI.addOnGlobalFocusChangeListener, .object(listener.reference))
        Java.release(local: observer)
        focusWatch = listener
    }

    /// Stops hearing the focus move, as the root leaves its window.
    func stopWatchingFocus() {
        guard let listener = focusWatch else { return }
        let observer = Java.callObject(root.reference, JavaAPI.getViewTreeObserver)!
        Java.call(observer, JavaAPI.removeOnGlobalFocusChangeListener, .object(listener.reference))
        Java.release(local: observer)
        focusWatch = nil
    }

    /// The focus moved somewhere in the root's window: each observing layout hears where it stands, a view holding it where
    /// it or a view in it has it.
    /// Design: docs/design/host/runtime.md#the-focus
    func focusMoved() {
        guard AndroidDisplacedFocus.moved() else { return }
        runtime.tree.root?.reportLayoutFocus { element in
            (element.native as? AndroidElement)?.view.map { Java.callBool($0.outermost, JavaAPI.hasFocus) }
        }
    }

    /// Android told what stands over the root now, in pixels: every arrangement it shows stands under it again.
    func insetsChanged(left: Int32, top: Int32, right: Int32, bottom: Int32, keyboard: Int32) {
        keyboardStands = keyboard > 0
        runtime.tree.root?.first(type: .window)?.reportOnScreenKeyboard(keyboardStands)
        let insets = Clearance(
            top: Double(top) / density, left: Double(left) / density,
            bottom: SafeAreaArithmetic.bottom(system: Double(bottom), keyboard: Double(keyboard)) / density,
            right: Double(right) / density)
        guard insets != windowInsets else { return }
        windowInsets = insets
        standUnderTheWindowsInsets()
    }

    /// Hands what stands over the root to every arrangement standing in it - the window's, a full sheet's page - and
    /// to the overlays.
    private func standUnderTheWindowsInsets() {
        runtime.tree.root?.first(type: .window)?.reportOnScreenKeyboard(keyboardStands)
        (shownWindow.arrangement?.android.standingView as? AndroidLayoutView)?.roomInsets = windowInsets
        for overlay in shownWindow.overlays { (overlay.android.view as? AndroidLayoutView)?.roomInsets = windowInsets }
        sheets.standUnder(windowInsets)
    }

    /// Shows the first window's chrome again where a frame moved what it shows (`WindowChrome.follows`): its title,
    /// the bar and tab row of every arrangement it and its sheets show, and whether there is a way back.
    private func showChrome() {
        guard let window = runtime.tree.root?.first(type: .window) else { return }
        showTitle(of: window)
        shownWindow.arrangement?.android.refreshBars()
        shownWindow.sheets.forEach { $0.android.refreshBars() }
        refreshBack()
        showPageBars(of: window)
        showStatusWords()
    }

    /// Each page's bars, its own at the top where it stands alone and the one at its foot, as they stand, and each sheet as
    /// large as its page and the bar at its foot ask.
    private func showPageBars(of window: MountedElement) {
        for page in window.pages.compactMap({ $0.native as? AndroidElement }) {
            page.refreshItsOwnBar()
            page.showFootBar()
        }
        sheets.standAtTheirSizes()
    }

    /// Goes the way back the window offers the user - a sidebar sliding over the page closing first, then the host
    /// layer's (`ShownWindow.backNavigation`); whether there was one, or a page holds Back where it is.
    /// Design: docs/design/host/pages.md#the-way-back
    func goBack() -> Bool {
        if let close = (shownWindow.sheets.last ?? shownWindow.arrangement)?.android.drawerBack {
            close()
            return true
        }
        guard let way = systemBackNavigation else { return shownWindow.holdsBack || keptOpenAtTheRoot() }
        goBack(way)
        return true
    }

    /// Back with no way back closes the window: whether the activity stays instead, a page of the window being
    /// asked first - it finishes once its pages agree.
    /// Design: docs/design/platforms/android/runtime.md#back-at-the-root
    private func keptOpenAtTheRoot() -> Bool {
        guard let window = runtime.tree.root?.first(type: .window) else { return false }
        return !runtime.userAsksToClose(window)
    }

    /// The tree let its window go - its pages agreed to a close, or the application closed it: the activity
    /// finishes, once.
    /// Design: docs/design/platforms/android/runtime.md#back-at-the-root
    private func finishWithItsWindow() {
        let stands = runtime.tree.root?.first(type: .window) != nil
        defer { windowStood = stands }
        guard windowStood, !stands, Java.jni.IsInstanceOf(Java.env, context.reference, JavaAPI.activity) != 0
        else { return }
        Java.call(context.reference, JavaAPI.finish)
    }

    /// The way back the system's back takes: the page on top of what stands in front, where it keeps its way back, its bar
    /// hidden or not - Android's back is the system's, not the bar's - and then the host layer's.
    private var systemBackNavigation: BackNavigation? {
        let front = shownWindow.sheets.last ?? shownWindow.arrangement
        return front?.backStack(underABar: false).map(BackNavigation.pop) ?? shownWindow.backNavigation
    }

    /// A key going down or up before any view has it: down, sent to a view taking it (`KeyPresses`) - the view
    /// holding the keyboard, or for Escape a divider the hand moves on the page in front - and kept, so its going up
    /// is taken too. Whether one took it.
    func taken(down: Bool, code: Int32, character: Int32, meta: Int32) -> Bool {
        guard down else { return takenKeys.remove(code) != nil }
        guard let pressed = AndroidShortcuts.shortcut(code: code, character: character, meta: meta),
              let window = runtime.tree.root?.first(type: .window)
        else { return false }
        guard KeyPresses.press(
            pressed.key, modifiers: pressed.modifiers, focused: holder(under: window), page: shownWindow.frontPage,
            in: runtime)
        else { return false }
        takenKeys.insert(code)
        return true
    }

    /// The element under `window` holding the keyboard: the deepest whose view has the focus.
    private func holder(under window: MountedElement) -> MountedElement? {
        KeyPresses.holder(under: window) { held in
            (held.native as? AndroidElement)?.view.map { Java.callBool($0.reference, JavaAPI.hasFocus) } ?? false
        }
    }

    /// The keys a view took as they went down, whose going up is taken with them.
    private var takenKeys: Set<Int32> = []

    /// A key pressed that no view took, reaching the element of the window stating it as a shortcut; whether one
    /// took it.
    func pressed(code: Int32, character: Int32, meta: Int32) -> Bool {
        guard let shortcut = AndroidShortcuts.shortcut(code: code, character: character, meta: meta),
              let window = runtime.tree.root?.first(type: .window)
        else { return false }
        return KeyboardShortcuts.press(shortcut, under: window, in: runtime, focused: holder(under: window))
    }

    /// Goes `way` back in the first window.
    func goBack(_ way: BackNavigation) {
        guard let window = runtime.tree.root?.first(type: .window) else { return }
        runtime.goBack(way, in: window)
    }

    /// Tells the activity whether Back is the host's - a way back, a page holding it, or a window asked before it
    /// closes - so the system's own back gesture knows whose it is.
    func refreshBack() {
        let handles = systemBackNavigation != nil || shownWindow.holdsBack
            || (shownWindow.sheets.last ?? shownWindow.arrangement)?.android.drawerBack != nil
            || runtime.tree.root?.first(type: .window).map(HostRuntime.isAskedToClose) == true
        guard handles != handlesBack else { return }

        handlesBack = handles
        guard Java.jni.IsInstanceOf(Java.env, context.reference, JavaAPI.activity) != 0 else { return }
        Java.call(context.reference, JavaAPI.setHandlesBack, .bool(handles))
    }
}

extension AndroidRuntime: RuntimeToolkit {
    var localClock: HostLocalClock {
        HostLocalClock { second in
            Int(Java.callStaticInt(JavaAPI.environment, JavaAPI.utcOffsetAt, .long(second)))
        }
    }

    /// Android lays the window out before it draws the frame.
    /// Design: docs/design/host/runtime.md#two-rectangles
    var laysOutAfterFrame: Bool { true }

    /// Shows what a render changed: the activity's title, the window's pages, its sheets and its overlays, and
    /// whether there is a way back - where it changed what they are made of; the scenes it keeps, always.
    func presentRendered(touchedChrome: Bool) {
        // A page that comes to be asked before its window closes touches the chrome: Back is read again with it.
        if touchedChrome {
            showWindow()
            refreshBack()
        }
        finishWithItsWindow()
        for popover in runtime.tree.takeWaitingPopovers() { popover.android.configurePopover() }
        if let text = scenes.changed(root: runtime.tree.root) {
            AndroidKeptValues.writeScenes(text, context: context.reference)
        }
    }

    func presentFrame(movedChrome: Bool) {
        if movedChrome { showChrome() }
    }

    func fitSheets() {
        sheets.standAtTheirSizes()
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
        guard let field = (element.native as? AndroidElement)?.view as? AndroidTextInputView else { return }
        guard let bar = field.holder as? AndroidBarView else { return }
        Java.call(bar.reference, JavaAPI.collapseSearch)
    }

    func turn(_ toggle: MountedElement) {
        ((toggle.native as? AndroidElement)?.view as? AndroidToggleView)?.turnAsTheUser()
    }
}
