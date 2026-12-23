// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

/// The context every test's views are made in: the test APK's application.
@MainActor
enum TestContext {
    static var context: JavaObject!

    /// The activity whose window the conformance families show their pages in.
    static var window: JavaObject!
}

extension XCTestCase {
    /// Runs `body` as the main actor's: the runner runs every test on the UI thread.
    func onMainActor(_ body: @MainActor () throws -> Void) rethrows {
        try MainActor.assumeIsolated(body)
    }
}

/// The activity's window as a test drives it: its input mode, and its UI thread's messages.
@MainActor
enum TestWindow {
    private static let runner = Java.findClass("stateui/android/test/StateUITestRunner")
    private static let setTouchMode = Java.staticMethod(runner, "touchMode", "(Z)V")
    private static let getWindow = Java.method(
        Java.findClass("android/app/Activity"), "getWindow", "()Landroid/view/Window;")
    private static let getDecorView = Java.method(
        Java.findClass("android/view/Window"), "getDecorView", "()Landroid/view/View;")
    private static let isInTouchMode = Java.method(JavaAPI.view, "isInTouchMode", "()Z")

    /// Takes the window into touch mode or out of it, as a finger or a hardware key does, and waits until it is.
    static func touchMode(_ inTouch: Bool) {
        Java.callStatic(runner, setTouchMode, .bool(inTouch))
        for _ in 0..<50 {
            guard inTouchMode != inTouch else { break }
            run(for: 20)
        }
    }

    private static let insets = Java.findClass("android/view/WindowInsets")
    private static let getRootInsets = Java.method(
        JavaAPI.view, "getRootWindowInsets", "()Landroid/view/WindowInsets;")
    private static let isVisible = Java.method(insets, "isVisible", "(I)Z")
    private static let insetsType = Java.findClass("android/view/WindowInsets$Type")
    private static let keyboardType = Java.staticMethod(insetsType, "ime", "()I")
    private static let getInsetsController = Java.method(
        Java.findClass("android/view/Window"), "getInsetsController", "()Landroid/view/WindowInsetsController;")
    private static let hideInsets = Java.method(
        Java.findClass("android/view/WindowInsetsController"), "hide", "(I)V")

    /// Puts away an on-screen keyboard a test before left up, and waits until it is gone: a page read while it goes
    /// stands at two depths.
    static func putKeyboardAway() {
        guard showsKeyboard else { return }
        Java.frame {
            guard let window = Java.callObject(TestContext.window.reference, getWindow),
                  let controller = Java.callObject(window, getInsetsController)
            else { return }
            Java.call(controller, hideInsets, .int(Java.callStaticInt(insetsType, keyboardType)))
        }
        for _ in 0..<100 {
            guard showsKeyboard else { break }
            run(for: 20)
        }
        // Its last frames draw after the window says it is gone.
        run(for: 300)
    }

    private static var showsKeyboard: Bool {
        Java.frame {
            guard let window = Java.callObject(TestContext.window.reference, getWindow),
                  let decor = Java.callObject(window, getDecorView), let standing = Java.callObject(decor, getRootInsets)
            else { return false }
            return Java.callBool(standing, isVisible, .int(Java.callStaticInt(insetsType, keyboardType)))
        }
    }

    /// The class and frame of the view holding the focus, as Android writes a view.
    static var focused: String {
        Java.frame {
            Java.callObject(TestContext.window.reference, getCurrentFocus)
                .map { Java.text(Java.callObject($0, TestJava.toText)) } ?? "nothing"
        }
    }

    private static let getCurrentFocus = Java.method(
        Java.findClass("android/app/Activity"), "getCurrentFocus", "()Landroid/view/View;")

    /// Whether the window is in touch mode, where only a view that takes the focus from a finger takes it.
    static var inTouchMode: Bool {
        Java.frame {
            guard let window = Java.callObject(TestContext.window.reference, getWindow),
                  let decor = Java.callObject(window, getDecorView)
            else { return true }
            return Java.callBool(decor, isInTouchMode)
        }
    }

    /// Presses the hardware key `code`, runs `held` while it is down, and lets it go: each half reaches the view
    /// holding the focus at that moment, as the window hands a key on.
    static func press(key code: Int32, while held: () -> Void) {
        for action: Int32 in [0, 1] {
            let event = Java.new(TestJava.keyEvent, TestJava.newKeyEvent, .int(action), .int(code))
            withExtendedLifetime(event) {
                _ = Java.callBool(TestContext.window.reference, dispatchKeyEvent, .object(event.reference))
            }
            if action == 0 { held() }
        }
    }

    /// Presses the key `code` held with `meta` and lets it go, as the window hands a key on: whether a view took it.
    static func dispatch(code: Int32, meta: Int32) -> Bool {
        var took = false
        for action: Int32 in [0, 1] {
            let event = Java.new(TestJava.keyEvent, TestJava.newHeldKeyEvent, .long(0), .long(0), .int(action), .int(code),
                                 .int(0), .int(meta))
            withExtendedLifetime(event) {
                let taken = Java.callBool(TestContext.window.reference, dispatchKeyEvent, .object(event.reference))
                if action == 0 { took = taken }
            }
        }
        return took
    }

    private static let dispatchKeyEvent = Java.method(
        Java.findClass("android/app/Activity"), "dispatchKeyEvent", "(Landroid/view/KeyEvent;)Z")

    /// Runs the UI thread's own messages for `millis` milliseconds: an animation's frames, a posted callback.
    static func run(for millis: Int64) {
        Java.callStatic(AndroidDriver.looper, AndroidDriver.runLooperFor, .long(millis))
    }
}

/// The Java a test reads back: where a view stands, and what a group holds.
@MainActor
enum TestJava {
    static let frameLayout = Java.findClass("android/widget/FrameLayout")
    static let newFrameLayout = Java.method(frameLayout, "<init>", "(Landroid/content/Context;)V")
    static let getLeft = Java.method(JavaAPI.view, "getLeft", "()I")
    static let getTop = Java.method(JavaAPI.view, "getTop", "()I")
    static let getWidth = Java.method(JavaAPI.view, "getWidth", "()I")
    static let getMeasuredWidth = Java.method(JavaAPI.view, "getMeasuredWidth", "()I")
    static let getHeight = Java.method(JavaAPI.view, "getHeight", "()I")
    static let getPaddingTop = Java.method(JavaAPI.view, "getPaddingTop", "()I")
    static let getPaddingBottom = Java.method(JavaAPI.view, "getPaddingBottom", "()I")
    static let getChildCount = Java.method(JavaAPI.viewGroup, "getChildCount", "()I")
    static let indexOfChild = Java.method(JavaAPI.viewGroup, "indexOfChild", "(Landroid/view/View;)I")
    static let getToolbarTitle = Java.method(
        Java.findClass("android/widget/Toolbar"), "getTitle", "()Ljava/lang/CharSequence;")
    static let toText = Java.method(Java.findClass("java/lang/Object"), "toString", "()Ljava/lang/String;")
    static let getClipChildren = Java.method(JavaAPI.viewGroup, "getClipChildren", "()Z")
    static let getClipToPadding = Java.method(JavaAPI.viewGroup, "getClipToPadding", "()Z")
    static let getTextSize = Java.method(JavaAPI.textView, "getTextSize", "()F")
    static let getCurrentTextColor = Java.method(JavaAPI.textView, "getCurrentTextColor", "()I")
    static let onEditorAction = Java.method(JavaAPI.textView, "onEditorAction", "(I)V")
    static let getImeOptions = Java.method(JavaAPI.textView, "getImeOptions", "()I")
    static let getInputType = Java.method(JavaAPI.textView, "getInputType", "()I")
    static let getExtendedPaddingTop = Java.method(JavaAPI.textView, "getExtendedPaddingTop", "()I")
    static let getExtendedPaddingBottom = Java.method(JavaAPI.textView, "getExtendedPaddingBottom", "()I")
    static let getDefaultColor = Java.method(JavaAPI.colorStateList, "getDefaultColor", "()I")
    static let getFilesDir = Java.method(JavaAPI.contextClass, "getFilesDir", "()Ljava/io/File;")
    static let getForeground = Java.method(JavaAPI.view, "getForeground", "()Landroid/graphics/drawable/Drawable;")
    static let layerDrawable = Java.findClass("android/graphics/drawable/LayerDrawable")
    static let getLayerWidth = Java.method(layerDrawable, "getLayerWidth", "(I)I")
    static let getLayerHeight = Java.method(layerDrawable, "getLayerHeight", "(I)I")
    static let getLayer = Java.method(layerDrawable, "getDrawable", "(I)Landroid/graphics/drawable/Drawable;")
    static let getNumberOfLayers = Java.method(layerDrawable, "getNumberOfLayers", "()I")
    static let getId = Java.method(layerDrawable, "getId", "(I)I")
    static let getLayerInsetRight = Java.method(layerDrawable, "getLayerInsetRight", "(I)I")
    static let getCompoundDrawablesRelative = Java.method(
        JavaAPI.textView, "getCompoundDrawablesRelative", "()[Landroid/graphics/drawable/Drawable;")
    static let object = Java.findClass("java/lang/Object")
    static let getClass = Java.method(object, "getClass", "()Ljava/lang/Class;")
    static let javaClass = Java.findClass("java/lang/Class")
    static let getName = Java.method(javaClass, "getName", "()Ljava/lang/String;")
    static let getTypeface = Java.method(JavaAPI.textView, "getTypeface", "()Landroid/graphics/Typeface;")
    static let getSelectedView = Java.method(JavaAPI.picker, "getSelectedView", "()Landroid/view/View;")
    static let onDateSet = Java.method(JavaAPI.dateField, "onDateSet", "(Landroid/widget/DatePicker;III)V")
    static let offered = Java.method(JavaAPI.dateField, "offered", "()[I")
    static let hasFocus = Java.method(JavaAPI.view, "hasFocus", "()Z")
    static let requestFocus = Java.method(JavaAPI.view, "requestFocus", "()Z")
    static let onTimeSet = Java.method(JavaAPI.dateField, "onTimeSet", "(Landroid/widget/TimePicker;II)V")
    static let onItemSelected = Java.method(
        JavaAPI.picker, "onItemSelected", "(Landroid/widget/AdapterView;Landroid/view/View;IJ)V")
    static let file = Java.findClass("java/io/File")
    static let getAbsolutePath = Java.method(file, "getAbsolutePath", "()Ljava/lang/String;")
    static let getLayout = Java.method(JavaAPI.textView, "getLayout", "()Landroid/text/Layout;")
    static let textLayout = Java.findClass("android/text/Layout")
    static let getLineWidth = Java.method(textLayout, "getLineWidth", "(I)F")
    static let getLineLeft = Java.method(textLayout, "getLineLeft", "(I)F")
    static let getCompoundDrawablePadding = Java.method(JavaAPI.textView, "getCompoundDrawablePadding", "()I")
    static let getLayoutHeight = Java.method(textLayout, "getHeight", "()I")
    static let getTextLength = Java.method(JavaAPI.textView, "length", "()I")
    static let getDrawable = Java.method(JavaAPI.imageView, "getDrawable", "()Landroid/graphics/drawable/Drawable;")
    static let bitmapDrawable = Java.findClass("android/graphics/drawable/BitmapDrawable")
    static let getBitmap = Java.method(bitmapDrawable, "getBitmap", "()Landroid/graphics/Bitmap;")
    static let editable = Java.findClass("android/text/Editable")
    static let insert = Java.method(editable, "insert", "(ILjava/lang/CharSequence;)Landroid/text/Editable;")
    static let motionEvent = Java.findClass("android/view/MotionEvent")
    static let obtain = Java.staticMethod(motionEvent, "obtain", "(JJIFFI)Landroid/view/MotionEvent;")
    static let recycle = Java.method(motionEvent, "recycle", "()V")
    static let offsetLocation = Java.method(motionEvent, "offsetLocation", "(FF)V")
    static let getLocationOnScreen = Java.method(JavaAPI.view, "getLocationOnScreen", "([I)V")
    static let dispatchTouchEvent = Java.method(JavaAPI.view, "dispatchTouchEvent", "(Landroid/view/MotionEvent;)Z")
    static let getTranslationX = Java.method(JavaAPI.view, "getTranslationX", "()F")
    static let getRotation = Java.method(JavaAPI.view, "getRotation", "()F")
    static let getScaleX = Java.method(JavaAPI.view, "getScaleX", "()F")
    static let getScaleY = Java.method(JavaAPI.view, "getScaleY", "()F")
    static let getPivotX = Java.method(JavaAPI.view, "getPivotX", "()F")
    static let getMatrix = Java.method(JavaAPI.view, "getMatrix", "()Landroid/graphics/Matrix;")
    static let matrix = Java.findClass("android/graphics/Matrix")
    static let mapPoints = Java.method(matrix, "mapPoints", "([F)V")
    static let keyEvent = Java.findClass("android/view/KeyEvent")
    static let newKeyEvent = Java.method(keyEvent, "<init>", "(II)V")
    static let newHeldKeyEvent = Java.method(keyEvent, "<init>", "(JJIIII)V")
    static let dispatchKeyEvent = Java.method(JavaAPI.view, "dispatchKeyEvent", "(Landroid/view/KeyEvent;)Z")
    static let getChildAt = Java.method(JavaAPI.viewGroup, "getChildAt", "(I)Landroid/view/View;")
    static let getClipToOutline = Java.method(JavaAPI.view, "getClipToOutline", "()Z")
    static let getLayoutDirection = Java.method(JavaAPI.view, "getLayoutDirection", "()I")
    static let getBackground = Java.method(JavaAPI.view, "getBackground", "()Landroid/graphics/drawable/Drawable;")
    static let getColor = Java.method(Java.findClass("android/graphics/drawable/ColorDrawable"), "getColor", "()I")
    static let drawable = Java.findClass("android/graphics/drawable/Drawable")
    static let getCurrent = Java.method(drawable, "getCurrent", "()Landroid/graphics/drawable/Drawable;")
    static let setActivated = Java.method(JavaAPI.view, "setActivated", "(Z)V")
    static let getOutline = Java.method(drawable, "getOutline", "(Landroid/graphics/Outline;)V")
    static let outline = Java.findClass("android/graphics/Outline")
    static let newOutline = Java.method(outline, "<init>", "()V")
    static let getRadius = Java.method(outline, "getRadius", "()F")
    static let getOutlineAlpha = Java.method(outline, "getAlpha", "()F")
    static let setOutlineAlpha = Java.method(outline, "setAlpha", "(F)V")
    static let bitmap = Java.findClass("android/graphics/Bitmap")
    static let bitmapConfig = Java.findClass("android/graphics/Bitmap$Config")
    static let createBitmap = Java.staticMethod(
        bitmap, "createBitmap", "(IILandroid/graphics/Bitmap$Config;)Landroid/graphics/Bitmap;")
    static let getPixel = Java.method(bitmap, "getPixel", "(II)I")
    static let canvas = Java.findClass("android/graphics/Canvas")
    static let newCanvas = Java.method(canvas, "<init>", "(Landroid/graphics/Bitmap;)V")
    static let draw = Java.method(JavaAPI.view, "draw", "(Landroid/graphics/Canvas;)V")
    static let isPressed = Java.method(JavaAPI.view, "isPressed", "()Z")
    static let setTranslationZ = Java.method(JavaAPI.view, "setTranslationZ", "(F)V")
    static let getZ = Java.method(JavaAPI.view, "getZ", "()F")
    static let isClickable = Java.method(JavaAPI.view, "isClickable", "()Z")
    static let isEnabled = Java.method(JavaAPI.view, "isEnabled", "()Z")
    static let getContentDescription = Java.method(JavaAPI.view, "getContentDescription", "()Ljava/lang/CharSequence;")
    static let getLetterSpacing = Java.method(JavaAPI.textView, "getLetterSpacing", "()F")
    static let getLineCount = Java.method(JavaAPI.textView, "getLineCount", "()I")
    static let getVisibility = Java.method(JavaAPI.view, "getVisibility", "()I")
    static let getNavigationIcon = Java.method(
        Java.findClass("android/widget/Toolbar"), "getNavigationIcon", "()Landroid/graphics/drawable/Drawable;")

    /// An empty root, as an activity's content is.
    static func root() -> JavaObject {
        Java.new(frameLayout, newFrameLayout, .object(TestContext.context.reference))
    }
}

extension AndroidRuntime {
    /// A host running the application whose only window shows what `page` builds, at two pixels a point,
    /// on `clock` where one is given.
    static func running(
        clock: DriverClock? = nil, reducesMotion: Bool = false, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> AndroidRuntime {
        Renderer.shared.setApplication(OneWindowApplication(page: page))
        let host = bare(clock: clock, reducesMotion: reducesMotion)
        AndroidKeptValues.writeScenes("", context: TestContext.context.reference)  // no scenes an earlier test kept
        host.start()
        return host
    }

    /// A host with no application yet, whose tree takes what a test applies, at two pixels a point.
    static func bare(clock: DriverClock? = nil, reducesMotion: Bool = false) -> AndroidRuntime {
        // Whatever an earlier test left asked is dismissed, as an activity finishing dismisses it.
        endActs()
        let host = AndroidRuntime(
            context: TestContext.context, root: TestJava.root(), density: 2,
            clock: clock.map { clock in { clock.now } }, reducesMotion: { reducesMotion })
        AndroidRuntime.shared = host
        return host
    }

    /// Ends the host: what it asked is dismissed, the keyboard and the focus let go, no presenter answers for it,
    /// its tree leaves and its frames stop being held.
    func finish() {
        stopWatchingFocus()
        Java.callStatic(AndroidDriver.dialogs, AndroidDriver.dismissAll)
        AndroidRuntime.endActs()
        _ = Java.callStaticBool(JavaAPI.environment, JavaAPI.hideKeyboard, .object(root.reference))
        Java.call(root.reference, AndroidDriver.clearFocus)
        runtime.toolkit = nil
        runtime.tree.root?.leave()
        frameClock.held = false
        if AndroidRuntime.shared === self { AndroidRuntime.shared = nil }
    }

    /// Applies `patch` as one message, as a render does: complete where it describes another root than the one
    /// standing, a change of that root otherwise.
    func apply(_ patch: HostPatch) {
        runtime.intake.take(patch, generation: runtime.intake.baseline &+ 1) {
            runtime.tree.apply($0, complete: !runtime.tree.holdsRoot(of: $0))
        }
    }

    /// The view of the element keyed `id`.
    func view(id: ElementID) -> AndroidView? {
        (runtime.tree.root?.first(id: id)?.native as? AndroidElement)?.view
    }

    /// One display frame at the clock's time, as the choreographer gives one.
    func frame() {
        runtime.displayCycle.frame(now: frameClock.now())
    }

    /// Pumps until `done` holds: a handler resumed on the pool comes back to the UI thread's queue.
    func settle(until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            usleep(10_000)
            runtime.pump.turn()
        }
    }

    /// Measures and places the root at `width` by `height` pixels, as a window does.
    func layOut(width: Int32 = 1080, height: Int32 = 1920) {
        Java.call(
            root.reference, JavaAPI.measure,
            .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, width)),
            .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, height)))
        Java.call(root.reference, JavaAPI.layout, .int(0), .int(0), .int(width), .int(height))
    }

    /// Android is about to draw the root's window, as its traversal tells before each frame drawn.
    func drawn() {
        Java.frame {
            let observer = Java.callObject(root.reference, JavaAPI.getViewTreeObserver)
            _ = observer.map { Java.callBool($0, Self.dispatchOnPreDraw) }
        }
    }

    @MainActor private static let dispatchOnPreDraw = Java.method(
        Java.findClass("android/view/ViewTreeObserver"), "dispatchOnPreDraw", "()Z")

    /// Every view of `type` in the mounted tree, depth first.
    func views<Native: AndroidView>(_ type: Native.Type) -> [Native] {
        guard let root = runtime.tree.root else { return [] }
        return Self.views(type, in: root)
    }

    private static func views<Native: AndroidView>(_ type: Native.Type, in element: MountedElement) -> [Native] {
        let own = ((element.native as? AndroidElement)?.view as? Native).map { [$0] } ?? []
        return own + element.children.flatMap { views(type, in: $0) }
    }
}

extension AndroidView {
    /// Where the view stands in its parent, and its size, in pixels - the view its parent holds.
    var frame: (x: Int32, y: Int32, width: Int32, height: Int32) {
        (
            Java.callInt(outermost, TestJava.getLeft), Java.callInt(outermost, TestJava.getTop),
            Java.callInt(outermost, TestJava.getWidth), Java.callInt(outermost, TestJava.getHeight)
        )
    }

    /// Measures and places the view at `width` by `height` pixels, as its parent's layout pass does.
    func layOut(width: Int32, height: Int32) {
        _ = measure(
            width: AndroidViewConstants.spec(AndroidViewConstants.exactly, width),
            height: AndroidViewConstants.spec(AndroidViewConstants.exactly, height))
        Java.call(reference, JavaAPI.layout, .int(0), .int(0), .int(width), .int(height))
    }

    /// Clicks the view as the user does: its listener runs.
    func click() {
        _ = Java.callBool(reference, JavaAPI.performClick)
    }

    /// Puts a finger down at `x`, `y` pixels of the view, moves it there, or lifts it there, `at` milliseconds
    /// into the touch, as the user does: the touch stands at its point of the screen, and of the view.
    func touch(_ action: Int32, x: Float, y: Float, at time: Int64 = 0) {
        let corner = Java.ints([0, 0])
        Java.call(reference, TestJava.getLocationOnScreen, .object(corner))
        let onScreen = corner.map(Java.intsOf) ?? [0, 0]
        Java.release(local: corner)
        let (left, top) = (Float(onScreen[0]), Float(onScreen[1]))
        let event = Java.callStaticObject(
            TestJava.motionEvent, TestJava.obtain, .long(0), .long(time), .int(action), .float(x + left),
            .float(y + top), .int(0))
        Java.call(event!, TestJava.offsetLocation, .float(-left), .float(-top))
        _ = Java.callBool(reference, TestJava.dispatchTouchEvent, .object(event))
        Java.call(event!, TestJava.recycle)
        Java.release(local: event)
    }

    /// Whether the view takes a finger put down at `x`, `y` pixels of it: one it does not goes on to whatever
    /// is behind it.
    func touched(x: Float, y: Float) -> Bool {
        let event = Java.callStaticObject(
            TestJava.motionEvent, TestJava.obtain, .long(0), .long(0), .int(0), .float(x), .float(y), .int(0))
        let taken = Java.callBool(reference, TestJava.dispatchTouchEvent, .object(event))
        Java.call(event!, TestJava.recycle)
        Java.release(local: event)
        return taken
    }

    /// Drags a finger across the view's middle, from `start` to `end` of its width, as the user does.
    func drag(from start: Double, to end: Double) {
        let (_, _, width, height) = frame
        let y = Float(height) / 2
        func x(_ fraction: Double) -> Float { Float(Double(width) * fraction) }

        // MotionEvent's ACTION_DOWN, ACTION_MOVE and ACTION_UP, each a little after the one before.
        for (time, action, fraction) in [(0, 0, start), (50, 2, (start + end) / 2), (100, 2, end), (150, 1, end)] {
            let event = Java.callStaticObject(
                TestJava.motionEvent, TestJava.obtain,
                .long(0), .long(Int64(time)), .int(Int32(action)), .float(x(fraction)), .float(y), .int(0))
            _ = Java.callBool(reference, TestJava.dispatchTouchEvent, .object(event))
            Java.call(event!, TestJava.recycle)
            Java.release(local: event)
        }
    }

    /// Where the view's drawing puts `points`, in pixels of its own frame: its transforms applied.
    func drawn(_ points: [(Float, Float)]) -> [(Float, Float)] {
        let flat = points.flatMap { [$0.0, $0.1] }
        let array = Java.jni.NewFloatArray(Java.env, jsize(flat.count))
        flat.withUnsafeBufferPointer { Java.jni.SetFloatArrayRegion(Java.env, array, 0, jsize(flat.count), $0.baseAddress) }
        let matrix = Java.callObject(reference, TestJava.getMatrix)
        Java.call(matrix!, TestJava.mapPoints, .object(array))

        var mapped = [Float](repeating: 0, count: flat.count)
        mapped.withUnsafeMutableBufferPointer { Java.jni.GetFloatArrayRegion(Java.env, array, 0, jsize(flat.count), $0.baseAddress) }
        Java.release(local: matrix)
        Java.release(local: array)
        return stride(from: 0, to: mapped.count, by: 2).map { (mapped[$0], mapped[$0 + 1]) }
    }

    /// What the view draws at each of `points`, in pixels of its own frame, as ARGB.
    func pixels(at points: [(x: Int32, y: Int32)]) -> [UInt32] {
        let (_, _, width, height) = frame
        let config = Java.staticObject(TestJava.bitmapConfig, "ARGB_8888", "Landroid/graphics/Bitmap$Config;")
        return Java.frame {
            let bitmap = withExtendedLifetime(config) {
                Java.callStaticObject(
                    TestJava.bitmap, TestJava.createBitmap, .int(width), .int(height), .object(config.reference))!
            }
            let canvas = Java.new(TestJava.canvas, TestJava.newCanvas, .object(bitmap))
            withExtendedLifetime(canvas) { Java.call(reference, TestJava.draw, .object(canvas.reference)) }
            return points.map { UInt32(bitPattern: Java.callInt(bitmap, TestJava.getPixel, .int($0.x), .int($0.y))) }
        }
    }

    /// The pixels of the bitmap an image view holds; nil while it holds none.
    var bitmapSize: (width: Int32, height: Int32)? {
        Java.frame {
            guard let drawable = Java.callObject(reference, TestJava.getDrawable),
                let bitmap = Java.callObject(drawable, TestJava.getBitmap)
            else { return nil }
            return (Java.callInt(bitmap, JavaAPI.bitmapWidth), Java.callInt(bitmap, JavaAPI.bitmapHeight))
        }
    }

    /// The radius of the outline the view's background gives it, in pixels.
    var outlineRadius: Float {
        Java.frame {
            let outline = Java.new(TestJava.outline, TestJava.newOutline)
            let background = Java.callObject(reference, TestJava.getBackground)!
            return withExtendedLifetime(outline) {
                Java.call(background, TestJava.getOutline, .object(outline.reference))
                return Java.callFloat(outline.reference, TestJava.getRadius)
            }
        }
    }

    /// How opaque the outline the view's background gives it is, which is how dark its shadow falls: asked as the
    /// view asks it, from an outline at 1.
    var outlineAlpha: Float {
        Java.frame {
            let outline = Java.new(TestJava.outline, TestJava.newOutline)
            let background = Java.callObject(reference, TestJava.getBackground)!
            return withExtendedLifetime(outline) {
                Java.call(outline.reference, TestJava.setOutlineAlpha, .float(1))
                Java.call(background, TestJava.getOutline, .object(outline.reference))
                return Java.callFloat(outline.reference, TestJava.getOutlineAlpha)
            }
        }
    }

    /// Whether the group holds exactly `views`, in this order - the one it draws them in.
    func holds(inOrder views: [AndroidView]) -> Bool {
        guard Java.callInt(reference, TestJava.getChildCount) == views.count else { return false }

        return views.enumerated().allSatisfy { index, view in
            let child = Java.callObject(reference, TestJava.getChildAt, .int(Int32(index)))
            defer { Java.release(local: child) }
            return Java.jni.IsSameObject(Java.env, child, view.reference) != 0
        }
    }

    /// Presses and lets go of the hardware key `code`, as a keyboard does.
    func press(key code: Int32) {
        for action: Int32 in [0, 1] {
            let event = Java.new(TestJava.keyEvent, TestJava.newKeyEvent, .int(action), .int(code))
            withExtendedLifetime(event) {
                _ = Java.callBool(reference, TestJava.dispatchKeyEvent, .object(event.reference))
            }
        }
    }
}

extension AndroidTextInputView {
    /// Types `text` at the caret, as a keyboard does.
    func type(_ text: String) {
        let editable = Java.callObject(reference, JavaAPI.getText)!
        let words = Java.string(text)
        let caret = Java.callInt(reference, JavaAPI.getSelectionStart)
        Java.release(local: Java.callObject(editable, TestJava.insert, .int(caret), .object(words)))
        Java.release(local: words)
        Java.release(local: editable)
    }

    /// Where the caret stands, in UTF-16 units.
    var caret: Int32 { Java.callInt(reference, JavaAPI.getSelectionStart) }
}

/// The pictures a bar and a row of tabs stand at: `TestPictures.java`.
@MainActor
enum TestPictures {
    private static let owner = Java.findClass("stateui/android/test/TestPictures")
    private static let tabSizes = Java.staticMethod(owner, "tabs", "(Landroid/view/ViewGroup;)Ljava/lang/String;")
    private static let menuSizes = Java.staticMethod(owner, "menu", "(Landroid/view/Menu;)Ljava/lang/String;")
    private static let inPixels = Java.staticMethod(owner, "pixels", "(Landroid/content/Context;F)I")

    /// Each tab's picture as "width x height" pixels.
    static func tabs(_ row: AndroidView) -> String {
        Java.frame { Java.callStaticObject(owner, tabSizes, .object(row.reference)).map { Java.text($0) } ?? "" }
    }

    /// Each menu item's picture as "width x height" pixels.
    static func menu(_ menu: JavaObject) -> String {
        Java.frame { Java.callStaticObject(owner, menuSizes, .object(menu.reference)).map { Java.text($0) } ?? "" }
    }

    /// `points` density-independent pixels, in this device's pixels.
    static func pixels(_ points: Float) -> Int {
        Int(Java.callStaticInt(owner, inPixels, .object(TestContext.context.reference), .float(points)))
    }
}

/// The files the suite and the stateui tool hand each other in the test APK's own files directory, the tool by
/// `run-as`: what a run proved, and the marks recorded before it (`recorded`).
@MainActor
enum TestFiles {
    /// The test APK's files directory.
    static var directory: String? {
        Java.frame {
            guard let files = Java.callObject(TestContext.context.reference, TestJava.getFilesDir) else { return nil }
            return Java.text(Java.callObject(files, TestJava.getAbsolutePath))
        }
    }

    /// Writes `text` whole to `path` under the files directory, making its folders.
    static func write(_ text: String, to path: String) throws {
        guard let directory else { throw Unwritable(path: path) }
        var folder = directory
        for part in path.split(separator: "/").dropLast() {
            folder += "/\(part)"
            mkdir(folder, 0o755)
        }
        let target = "\(directory)/\(path)"
        guard let file = fopen(target, "wb") else { throw Unwritable(path: target) }
        defer { fclose(file) }
        let bytes = Array(text.utf8)
        guard fwrite(bytes, 1, bytes.count, file) == bytes.count else { throw Unwritable(path: target) }
    }

    /// The text of `path` under the files directory; nil where there is no such file.
    static func read(_ path: String) -> String? {
        guard let directory, let file = fopen("\(directory)/\(path)", "rb") else { return nil }
        defer { fclose(file) }
        var bytes: [UInt8] = []
        var part = [UInt8](repeating: 0, count: 16_384)
        while case let count = fread(&part, 1, part.count, file), count > 0 { bytes += part[..<count] }
        return String(decoding: bytes, as: UTF8.self)
    }

    private struct Unwritable: Error {
        let path: String
    }
}
