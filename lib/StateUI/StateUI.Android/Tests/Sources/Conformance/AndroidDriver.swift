// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// The Android Views host as the conformance suite drives it: each user's act through the listener or the event the
/// platform's own input takes into the host, and each read from the view itself.
/// Design: docs/design/host/conformance.md#the-driver
@MainActor
final class AndroidDriver: HostDriver {
    let host = "Android Views"
    let cannot: [String: String] = [:]
    let platformHasNone = AndroidDriver.none()

    /// What Android holds none of: what StateUI draws in its own views' `onDraw` and drawables, where StateUI's
    /// layout places the children, what StateUI measures and what the host cuts - each proven by its effect in
    /// another case.
    private static func none() -> [String: String] {
        var none = [
            "read keyboardShortcut of Button":
                "Android keeps no shortcut on a view: the activity hands the host each key no view takes, as a pressed shortcut proves",
            "read growsWithText of TextEditor":
                "an editor's growing is StateUI's measuring, which no property of Android's holds; its frames prove it",
        ]
        for field in ["TextField", "SearchField", "TextEditor"] {
            none["read maximumLength of \(field)"] =
                "Android's field keeps no bound of StateUI's: the host cuts what is typed, and typing proves it"
        }
        let shapePaint = [
            "contentMode", "geometryTransform", "stroke", "lineWidth", "dashPhase", "dash",
            "lineCap", "lineJoin", "miterLimit",
        ]
        for shape in ["Capsule", "Ellipse", "Line", "Path", "Polygon", "Polyline", "Rectangle"] {
            for member in shapePaint {
                none["read \(member) of \(shape)"] =
                    "StateUI draws a shape in its view's onDraw, which holds none of its \(member); its drawing proves it"
            }
        }
        for member in ["stroke", "lineWidth", "shape"] {
            for region in ["Surface", "Spacer"] {
                none["read \(member) of \(region)"] =
                    "StateUI draws a box in a drawable of its own, which holds none of its \(member); its drawing proves it"
            }
        }
        for layout in ["Grid", "Stack", "ZStack", "ScrollView"] {
            for member in ["stroke", "lineWidth", "shape"] {
                none["read \(member) of \(layout)"] =
                    "StateUI draws a layout's box in a drawable of its own, which holds none of its \(member); its drawing proves it"
            }
        }
        for layout in ["Grid", "SplitView", "Stack", "ZStack", "ScrollView"] {
            none["read padding of \(layout)"] =
                "Android's view group places its children where StateUI's layout says; their frames prove it"
        }
        for member in ["stroke", "lineWidth", "shape"] {
            for button in ["Button", "Toggle"] {
                none["read \(member) of \(button)"] =
                    "StateUI draws a button's box in a drawable of its own, which holds none of its \(member); its drawing proves it"
            }
        }
        none["read a background of no one color"] =
            "StateUI draws the box in a drawable of its own, which holds no one color; its drawing proves it"
        none["read spacing of Stack"] =
            "Android's view group places its children where StateUI's layout says; their frames prove it"
        return none
    }

    /// What the families ask of a driver that Android's has no path for yet says so, and stands as a dot (`·`) in
    /// Android's column with why, rather than failing.
    func reason(cannot ability: String) -> String? {
        cannot[ability] ?? "Android's driver has no path for it yet"
    }

    /// The host the driver started last.
    private(set) var runtime: AndroidRuntime?

    /// What the hosts wrote to their log since the last one started.
    private let written = AndroidLogLines()

    /// The address of the folder the files a case opens and saves stand in, a slash after it.
    private(set) var filesFolder = ""

    /// The context menu the driver opened last, as `menu(of:)` said it as it opened.
    var openedMenu = ""

    /// The press the driver holds on a view that carries a value.
    var valuePress = ValuePress()

    var register: HostRegister { AndroidRealization.register }

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        started(clock: clock, reducesMotion: reducesMotion) { OneWindowApplication(page: page) }
    }

    /// Runs `application` in the test's activity: its window, the one an activity has.
    func start(clock: DriverClock?, application: @escaping @MainActor () -> any Application) throws -> MountedTree {
        started(clock: clock, reducesMotion: false, application)
    }

    /// Runs `application` on a new host in the test's activity, as an activity's start does.
    private func started(
        clock: DriverClock?, reducesMotion: Bool, _ application: @escaping @MainActor () -> any Application
    ) -> MountedTree {
        close()
        // Every case stands in touch mode, the state a finger leaves: a key sent from outside the test takes the
        // whole system out of it, and there a focus taken away comes back.
        if !TestWindow.inTouchMode { TestWindow.touchMode(true) }
        TestWindow.putKeyboardAway()
        written.listen()
        Renderer.shared.setApplication(application())
        let window = TestContext.window!
        let root = Java.new(TestJava.frameLayout, TestJava.newFrameLayout, .object(window.reference))
        let runtime = AndroidRuntime(
            context: window, root: root, density: 2, clock: clock.map { clock in { clock.now } },
            reducesMotion: { reducesMotion })
        AndroidRuntime.shared = runtime
        self.runtime = runtime
        runtime.actToolkit.announcedForTesting = []
        runtime.actToolkit.holdsShareForTesting = true
        Java.call(window.reference, Self.setContentView, .object(root.reference))
        runtime.watchFocus()
        Java.callStatic(Self.testPixels, Self.paintNothing, .object(window.reference))
        AndroidKeptValues.writeScenes("", context: window.reference)  // no scenes an earlier case kept
        Java.callStatic(Self.files, Self.holdForTesting)
        filesFolder = Java.frame { Java.text(Java.callStaticObject(Self.testFiles, Self.emptied, .object(window.reference))) }
        runtime.start()
        layOut()
        // The activity comes to the front: onResume.
        runtime.setPhase(.active)
        return runtime.runtime.tree
    }

    /// Lays the root out in the room its window gives it, and tells the host so, as the window's traversal does - at
    /// once, so a case acts on what it shows and reads what a frame changed without waiting for the display's next.
    /// Design: docs/design/platforms/android/conformance.md#layout
    private func layOut() {
        guard let runtime else { return }
        // A root just shown stands at no size until the window's traversal: its window's content frame gives it.
        let frame = Java.callObject(runtime.root.reference, Self.getParent)
        let room = frame ?? runtime.root.reference
        let width = Java.callInt(room, TestJava.getWidth)
        let height = Java.callInt(room, TestJava.getHeight)
        Java.release(local: frame)
        if width > 0, height > 0 { runtime.layOut(width: width, height: height) }
        runtime.runtime.frames.laidOut()
    }

    /// What the hosts wrote to their log since the driver last started one.
    func logged() throws -> [String] {
        written.lines
    }

    var liveViews: Int? {
        AndroidView.liveCount
    }

    /// Lets the last host's tree go - the questions it put over the window, the keyboard and the focus with it - as
    /// an activity's end does: each case starts in a window as a new activity's.
    func close() {
        runtime?.finish()
        runtime = nil
        told = (0, 0, 0)
    }

    func step() {
        Self.runLooper(10)
        _ = HostBoundary.runJobs()
        guard let runtime else { return }
        runtime.runtime.pump.turn()
        layOut()
        if runtime.frameClock.held { runtime.frame() }
    }

    func turn() {
        runtime?.runtime.pump.turn()
    }

    func frame() {
        runtime?.frame()
        layOut()
        // As the window is about to be drawn, what reads a frame says where it stands, and what that changed is laid out
        // again (`StateUIDrawing`).
        if runtime?.runtime.frames.reportLaidOut() == true { layOut() }
    }

    /// Runs the UI thread's own messages for `millis` milliseconds: a web page's client, a choreographer's frame, a
    /// posted callback arrive as they do in an application.
    /// Design: docs/design/platforms/android/conformance.md#the-ui-threads-messages
    static func runLooper(_ millis: Int64) {
        Java.callStatic(looper, runLooperFor, .long(millis))
    }

    func question(over element: MountedElement) throws -> ShownQuestion? {
        let words = Java.frame { () -> [String?]? in
            guard let asked = Java.callStaticObject(Self.dialogs, Self.question) else { return nil }
            let count = Java.jni.GetArrayLength(Java.env, asked)
            return (0..<count).map { index in
                Java.jni.GetObjectArrayElement(Java.env, asked, index).map { Java.text($0) }
            }
        }
        guard let words, words.count >= 3 else { return nil }
        return ShownQuestion(
            title: words[0] ?? "", message: words[1] ?? "", buttons: words.dropFirst(3).compactMap { $0 },
            field: words[2])
    }

    /// The document picker the relay holds: one that opens or one that saves.
    func fileDialog(over element: MountedElement) throws -> ShownFileDialog? {
        switch Java.callStaticInt(Self.files, Self.heldForTesting) {
        case 0: .open
        case 1: .save
        default: nil
        }
    }

    /// What the driver told stands over the window, in points: the system's bars at its top and its foot, and the
    /// keyboard; nothing for each new host.
    private var told = (top: 0.0, bottom: 0.0, keyboard: 0.0)

    /// A phone's status bar and gesture bar over the window, told the host as Android reports a window's insets.
    func standUnderSystemBars(top: Double, bottom: Double) {
        (told.top, told.bottom) = (top, bottom)
        tellInsets()
    }

    /// The keyboard docked at the window's foot, told the host as Android reports it among a window's insets.
    func standUnderKeyboard(height: Double) {
        told.keyboard = height
        tellInsets()
    }

    /// Tells the host what the driver says stands over the window, in pixels, as Android reports a window's insets.
    private func tellInsets() {
        guard let runtime else { return }
        func pixels(_ points: Double) -> Int32 { Int32((points * runtime.density).rounded()) }
        runtime.insetsChanged(
            left: 0, top: pixels(told.top), right: 0, bottom: pixels(told.bottom), keyboard: pixels(told.keyboard))
    }

    /// The night mode the activity's configuration stands in: the application's where it holds one.
    func theme() throws -> Theme {
        Java.callStaticBool(JavaAPI.environment, Self.night, .object(TestContext.window.reference)) ? .dark : .light
    }

    /// What the chooser the host holds offers: its words, then its address on a line of its own.
    func shared(over element: MountedElement) throws -> String? {
        runtime?.actToolkit.sharing?.shared.together
    }

    /// What the host handed Android to say to the screen reader, in order.
    func announced() throws -> [String] {
        runtime?.actToolkit.announcedForTesting ?? []
    }

    /// What the relay handed the system to launch, in order: an address as written, a document by its name.
    func launched() throws -> [String] {
        Java.frame { Java.texts(Java.callStaticObject(Self.files, Self.launchedForTesting)) }
    }

    /// The color the window shows at `point` of the view, as the user sees it; nil where the view draws nothing there.
    func color(of element: MountedElement, at point: Point) throws -> Color? {
        try colors(of: element, at: [point])[0]
    }

    /// The colors the window shows at each of `points` of the view, read from one copy of it
    /// (`TestPixels.colors`); nil where the view draws nothing.
    func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
        guard let view = (element.native as? AndroidElement)?.view else {
            throw DriverCannot("read the color of \(element.type.name)")
        }
        let pixels = points.flatMap { [Int32($0.x * 2), Int32($0.y * 2)] }
        return try completedARGB(of: element, at: points, premultiplied: false) {
            let frame = DrawingFrame(width: Double(Java.callInt(view.reference, JavaAPI.getWidth)) / 2,
                                     height: Double(Java.callInt(view.reference, JavaAPI.getHeight)) / 2)
            guard frame.covers(points, of: element.type) else { return [] }
            return Java.frame {
                guard let shown = Java.callStaticObject(
                    Self.testPixels, Self.pixels, .object(view.reference), .object(Java.ints(pixels)))
                else { return nil }
                return Java.intsOf(shown).map { UInt32(bitPattern: $0) }
            }
        }
    }

    /// Whether a press at `point` of the view reaches it or what stands in it, by the rule Android's layouts hand a
    /// touch by (`StateUIViewGroup.reaches`): from the window's root, the frontmost view under it at each level.
    func reaches(_ element: MountedElement, at point: Point) throws -> Bool {
        guard let runtime, let native = element.native as? AndroidElement, let view = native.view else {
            throw DriverCannot("read what reaches \(element.type.name)")
        }
        layOut()
        let window = Java.ints([0, 0])
        Java.call(runtime.root.reference, JavaAPI.getLocationInWindow, .object(window))
        let origin = window.map(Java.intsOf) ?? [0, 0]
        Java.release(local: window)
        // The point is of the element's laid-out rectangle, no transform in it.
        let corner = native.windowCorner ?? view.cornerInWindow
        let x = Float((corner.x + point.x) * view.density) - Float(origin[0])
        let y = Float((corner.y + point.y) * view.density) - Float(origin[1])
        return Java.callStaticBool(
            JavaAPI.viewGroupHost, Self.reachesAt, .object(runtime.root.reference), .float(x), .float(y),
            .object(view.outermost))
    }

    /// Whether a touch at a point of a root reaches a view - the layouts' own hit test.
    static let reachesAt = Java.staticMethod(
        JavaAPI.viewGroupHost, "reaches", "(Landroid/view/View;FFLandroid/view/View;)Z")

    /// A heading is a view TalkBack meets as one (`isAccessibilityHeading`).
    func isHeading(_ element: MountedElement) throws -> Bool {
        guard let view = (element.native as? AndroidElement)?.view else {
            throw DriverCannot("read whether \(element.type.name) is a heading")
        }
        return Java.callBool(view.reference, Self.isAccessibilityHeading)
    }

    /// The color the inset's layer stands on, shown.
    func showsEdge(under view: MountedElement) throws -> Bool {
        guard let layer = (view.parent?.native as? AndroidElement)?.view as? AndroidZStackView else {
            throw DriverCannot("read the edge under an inset")
        }
        return layer.insetGround?.surface.isShown == true
    }

    /// The layout's children by where each one's view stands in the order its group draws them
    /// (`TestDrawing.drawingOrder`), the last drawn last.
    func drawingOrder(of layout: MountedElement) throws -> [MountedElement] {
        let cannot = DriverCannot("read the drawing order of \(layout.type.name)")
        guard let view = (layout.native as? AndroidElement)?.view else { throw cannot }
        let group = (view as? AndroidSplitView)?.panes ?? view
        let places: [Int?] = Java.frame {
            guard let order = Java.callStaticObject(Self.testDrawing, Self.drawingOrderOf, .object(group.reference))
            else { return [] }
            let drawn = Java.intsOf(order).compactMap { Java.callObject(group.reference, TestJava.getChildAt, .int($0)) }
            return layout.presentedChildren.map { (child: MountedElement) -> Int? in
                guard let view = (child.native as? AndroidElement)?.view else { return nil }
                return drawn.firstIndex { (holder: jobject) in
                    Java.callStaticBool(Self.testDrawing, Self.isWithin, .object(view.reference), .object(holder))
                }
            }
        }
        guard places.count == layout.presentedChildren.count else { throw cannot }
        return try zip(layout.presentedChildren, places).map { child, place in
            guard let place else { throw cannot }
            return (child, place)
        }
        .sorted { $0.1 < $1.1 }.map(\.0)
    }

    /// Where the element's view stands in its window, as Android placed it.
    func place(of element: MountedElement) throws -> Rect {
        guard let view = (element.native as? AndroidElement)?.layoutItem?.view else {
            throw DriverCannot("read where \(element.type.name) stands")
        }
        let (corner, size) = (view.cornerInWindow, view.frame)
        return Rect(
            x: corner.x, y: corner.y, width: Double(size.width) / view.density, height: Double(size.height) / view.density)
    }

    func drawnRect(of element: MountedElement) throws -> Rect {
        guard let view = (element.native as? AndroidElement)?.view else {
            throw DriverCannot("read where \(element.type.name) is drawn")
        }
        let pixels: [Int32] = Java.frame {
            guard let bounds = Java.callStaticObject(Self.testDrawing, Self.drawnBoundsOf, .object(view.outermost))
            else { return [] }
            return Java.intsOf(bounds)
        }
        guard pixels.count == 4 else { throw DriverCannot("read where \(element.type.name) is drawn") }
        let density = view.density
        return Rect(
            x: Double(pixels[0]) / density, y: Double(pixels[1]) / density,
            width: Double(pixels[2] - pixels[0]) / density, height: Double(pixels[3] - pixels[1]) / density)
    }

    func focused(_ element: MountedElement) throws -> Bool {
        guard let view = (element.native as? AndroidElement)?.view else {
            throw DriverCannot("read the focus of \(element.type.name)")
        }
        // Android gives a field behind its magnifier the focus too, where no user meets it.
        return Java.callBool(view.reference, TestJava.hasFocus)
            && (element.type != .toolbarSearchField || Self.isInWindow(view))
    }

    static let clearFocus = Java.method(JavaAPI.view, "clearFocus", "()V")
    static let getParent = Java.method(JavaAPI.view, "getParent", "()Landroid/view/ViewParent;")
    static let dialogs = Java.findClass("stateui/android/StateUIDialogs")
    static let question = Java.staticMethod(dialogs, "question", "()[Ljava/lang/String;")
    static let answer = Java.staticMethod(dialogs, "answer", "(IILjava/lang/String;)Z")
    static let dismissAll = Java.staticMethod(dialogs, "dismissAll", "()V")
    static let files = Java.findClass("stateui/android/StateUIFiles")
    static let holdForTesting = Java.staticMethod(files, "holdForTesting", "()V")
    static let heldForTesting = Java.staticMethod(files, "heldForTesting", "()I")
    static let answerForTesting = Java.staticMethod(
        files, "answerForTesting", "(Landroid/content/Context;[Ljava/lang/String;)Z")
    static let launchedForTesting = Java.staticMethod(files, "launchedForTesting", "()[Ljava/lang/String;")
    static let testFiles = Java.findClass("stateui/android/test/TestFiles")
    static let isAccessibilityHeading = Java.method(JavaAPI.view, "isAccessibilityHeading", "()Z")
    static let testDrawing = Java.findClass("stateui/android/test/TestDrawing")
    static let drawingOrderOf = Java.staticMethod(testDrawing, "drawingOrder", "(Landroid/view/ViewGroup;)[I")
    static let drawnBoundsOf = Java.staticMethod(testDrawing, "drawnBounds", "(Landroid/view/View;)[I")
    static let isWithin = Java.staticMethod(
        testDrawing, "isWithin", "(Landroid/view/View;Landroid/view/View;)Z")
    static let emptied = Java.staticMethod(testFiles, "emptied", "(Landroid/content/Context;)Ljava/lang/String;")
    static let setContentView = Java.method(
        Java.findClass("android/app/Activity"), "setContentView", "(Landroid/view/View;)V")
    static let looper = Java.findClass("stateui/android/test/TestLooper")
    static let runLooperFor = Java.staticMethod(looper, "run", "(J)V")
    static let length = Java.method(Java.findClass("java/lang/CharSequence"), "length", "()I")
    static let onEditorAction = Java.method(JavaAPI.textView, "onEditorAction", "(I)V")
    static let getAlpha = Java.method(JavaAPI.view, "getAlpha", "()F")
    static let isEnabled = Java.method(JavaAPI.view, "isEnabled", "()Z")
}

/// The host's log, line by line, as the driver hears it - and logcat still.
final class AndroidLogLines: @unchecked Sendable {
    private(set) var lines: [String] = []

    /// Listens to the host's log from now on.
    @MainActor func listen() {
        lines = []
        AndroidRuntime.log = HostLog(host: "Android") { [self] line in
            lines.append(line)
            AndroidLog.log(line)
        }
    }
}
