// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import Android
import CStateUIAndroid

/// An `android.view.View` Swift holds, and the number Java calls back with.
/// Design: docs/design/platforms/android/jni.md#a-view-and-its-number
@MainActor
class AndroidView {
    /// The view, held globally until this is released.
    let object: JavaObject

    /// The number the view's Java listeners and layout call back with.
    let number: Int64

    /// Pixels per point, the display's density.
    var density: Double { AndroidRuntime.density }

    private static let live = LiveViews<AndroidView>()

    /// The background the view was made with, often none, read before the first change.
    private var madeBackground: JavaObject??

    /// How the view's own properties move, turn and scale it.
    private var own = HostDrawingTransform.identity

    /// How a placing layout draws the view over the place it gave; nil for none.
    private var placed: HostDrawingTransform?

    /// How opaque the view's own property and a placing layout draw it.
    private var ownOpacity = 1.0
    private var placedOpacity = 1.0

    /// The point the view turns and scales about, as fractions of its size.
    private var pivot = (x: 0.5, y: 0.5)

    /// Takes the next number and holds the view `make` makes, handed that number.
    init(_ make: (_ number: Int64) -> JavaObject) {
        number = Self.live.reserve()
        object = make(number)
        Self.live.hold(self, as: number)
    }

    isolated deinit {
        Self.live.release(number)
    }

    /// The live view a Java callback names; nil once it has left.
    static func find(_ number: Int64) -> AndroidView? {
        live.find(number)
    }

    /// How many views Swift holds - what a test counts to see every one let go.
    static var liveCount: Int { live.count }

    var reference: jobject { object.reference }

    /// The view its parent holds, places, shows and moves: the view itself, or the one it stands in - a list in its
    /// pull to refresh.
    var outermost: jobject { reference }

    /// Hands each of `setters` one listener forwarding what the user does to this view, by its number.
    /// Design: docs/design/platforms/android/jni.md#global-references
    func listen(_ setters: jmethodID...) {
        listen(on: reference, setters)
    }

    /// Hands each of `setters` of `object` - a view this one holds - one listener forwarding to this view.
    func listen(on object: jobject, _ setters: jmethodID...) {
        listen(on: object, setters)
    }

    private func listen(on object: jobject, _ setters: [jmethodID]) {
        for setter in setters { Java.call(object, setter, .object(listener.reference)) }
    }

    /// Lets the view's listener see its touches and its hovering pointer, for the gestures its element listens
    /// for - `hearing`. A view made of parts lets it see what its parts get, before they get it.
    /// Design: docs/design/platforms/android/controls.md#gestures
    func watchTouches(_ hearing: Hearing) {
        listen(JavaAPI.setOnTouchListener, JavaAPI.setOnHoverListener)
    }

    /// The one listener forwarding what the user does to this view, whichever of its interfaces a setter takes.
    private(set) lazy var listener = Java.new(JavaAPI.listener, JavaAPI.newListener, .long(number))

    /// What of the user's input the view's element listens for, as last told to its listener.
    var listening = Listening.nothing

    /// What hears the user's input the view heard.
    var onHeard: ((HeardInput) -> Bool)?

    /// The press the view heard, on its way to a drag by the host layer's rule.
    var press = DragRecognition(distance: .radius(0))

    /// The fingers on the layout the view shows, read as one hand by the host layer's rule.
    var handRecognition = HandRecognition(distance: .radius(0))

    /// The run of taps the view heard, by the host layer's rule, as Android measures its double tap.
    var taps = TapRun(interval: .zero, slop: 0)

    /// Two fingers over a layout they turn, read as the turn between them.
    var fingers = TwoFingers()

    /// What the view offers and takes of a drag between views, as last told to its drag listener.
    var offered = DragAndDropOffer.none

    /// What hears a drag between views the view heard.
    var onDragHeard: ((HeardInput) -> Void)?

    /// Whether the view provides a value for its local drop surface.
    var carriesPart = false
    var takesLocalValues = false

    /// Where the last press went down, in the view: where a part's drag holds it.
    var lastDown: Point?

    /// Where a part's drag began and stands, in the window, and where it was pressed, in the view.
    var partBegan: Point?
    var partAt = Point.zero
    var partFrom = Point.zero

    /// What the view does when it takes the keyboard's focus or loses it; nil where nothing listens.
    private(set) var onFocusChanged: ((Bool) -> Void)?
    private var listensForFocus = false

    /// Makes the view say when it takes the keyboard's focus and loses it, or say nothing for nil.
    func setFocusChanged(_ action: ((Bool) -> Void)?) {
        if action != nil, !listensForFocus {
            listensForFocus = true
            listen(JavaAPI.setOnFocusChangeListener)
        }
        onFocusChanged = action
    }

    // MARK: - What every view takes

    /// Runs `body`, which takes views out of the window and puts them back, and gives the focus back to the view under
    /// this one that held it: Android hands a view taken out's focus to the first view that takes it.
    /// Design: docs/design/platforms/android/controls.md#the-keyboards-focus
    func keepingFocus(_ body: () -> Void) {
        guard let local = Java.callObject(outermost, JavaAPI.findFocus) else { return body() }
        let focused = JavaObject(local)
        body()
        if !Java.callBool(focused.reference, JavaAPI.hasFocus), Java.callBool(focused.reference, JavaAPI.isAttachedToWindow) {
            _ = Java.callBool(focused.reference, JavaAPI.requestFocus)
        }
    }

    func setShown(_ shown: Bool) {
        Java.call(outermost, JavaAPI.setVisibility, .int(shown ? AndroidViewConstants.visible : AndroidViewConstants.gone))
    }

    /// Makes the view and everything in it deaf to touches, which go to whatever stands behind it.
    func setIgnoresInput(_ ignores: Bool) {
        Java.callStatic(JavaAPI.viewGroupHost, JavaAPI.setIgnoresInput, .object(outermost), .bool(ignores))
    }

    /// Whether the view is shown rather than gone.
    var isShown: Bool {
        Java.callInt(outermost, JavaAPI.getVisibility) == AndroidViewConstants.visible
    }

    /// How opaque the view's own property draws it, with a placing layout's opacity over it; written only where
    /// it differs from what was.
    func setOpacity(_ opacity: Double) {
        ownOpacity = opacity
        let alpha = Float(ownOpacity * placedOpacity)
        guard alpha != written.alpha else { return }

        written.alpha = alpha
        Java.call(outermost, JavaAPI.setAlpha, .float(alpha))
    }

    /// How opaque the view's own property draws it.
    var opacity: Double { ownOpacity }

    /// Moves, turns and scales the view where its layout put it, in points and degrees.
    /// Design: docs/design/platforms/android/motion.md#moved-turned-and-scaled
    func setTransform(_ transform: HostDrawingTransform) {
        own = transform
        applyTransform()
    }

    /// How a placing layout draws the view over the place it gave, and how opaque; nil and 1 for as the view says.
    /// Design: docs/design/platforms/android/drawing.md#a-placed-child
    func setPlacedDrawing(_ transform: HostDrawingTransform?, opacity: Double) {
        guard transform != placed || opacity != placedOpacity else { return }

        placed = transform
        placedOpacity = opacity
        applyTransform()
        setOpacity(ownOpacity)
    }

    /// Writes the view's own transform, with a placing layout's over it (`HostDrawingTransform.under`).
    private func applyTransform() {
        let drawn = own.under(placed)
        pivot = (drawn.pivotX, drawn.pivotY)

        // A pivot off the center is in pixels of the size the view was last placed at; at the center, Android's own.
        let size = laidOut.map { (Double($0.right - $0.left), Double($0.bottom - $0.top)) } ?? (0, 0)
        let centered = pivot == (0.5, 0.5)
        let transform = Written.Transform(
            translationX: Float(drawn.translationX * density), translationY: Float(drawn.translationY * density),
            rotation: Float(drawn.rotation), rotationX: Float(drawn.rotationX), rotationY: Float(drawn.rotationY),
            scaleX: Float(drawn.scaleX), scaleY: Float(drawn.scaleY),
            pivotX: centered ? nil : Float(pivot.x * size.0), pivotY: centered ? nil : Float(pivot.y * size.1))
        guard transform != written.transform else { return }

        written.transform = transform
        Java.callStatic(
            JavaAPI.views, JavaAPI.transformView, .object(outermost),
            .float(transform.translationX), .float(transform.translationY), .float(transform.rotation),
            .float(transform.rotationX), .float(transform.rotationY), .float(transform.scaleX), .float(transform.scaleY),
            .float(transform.pivotX ?? .nan), .float(transform.pivotY ?? .nan))
    }

    /// What the host last wrote to the view, so a frame writes only what differs and reads nothing back.
    /// Design: docs/design/platforms/android/jni.md#what-a-frame-writes
    private struct Written {
        struct Transform: Equatable {
            var translationX: Float = 0, translationY: Float = 0
            var rotation: Float = 0, rotationX: Float = 0, rotationY: Float = 0
            var scaleX: Float = 1, scaleY: Float = 1
            var pivotX: Float?, pivotY: Float?
        }

        var alpha: Float = 1
        var transform = Transform()
    }

    private var written = Written()

    /// Where the host last laid the view out, in pixels of its parent; nil until it has, or once another
    /// container places it.
    private var laidOut: (left: Int32, top: Int32, right: Int32, bottom: Int32)?

    func setEnabled(_ enabled: Bool) {
        Java.call(reference, JavaAPI.setEnabled, .bool(enabled))
    }

    /// The words Android shows over the view after a long press, or while a pointer rests on it; nil shows none.
    func setTooltip(_ text: String?) {
        Java.frame { Java.call(reference, JavaAPI.setTooltipText, .object(text.flatMap(Java.string))) }
    }

    /// The view's background: a color, or a brush drawn over its bounds; nil puts back the platform's.
    func setBackground(_ value: MemberValue?) {
        guard let value else { return showBackground(nil) }

        if let argb = Self.argb(value) {
            return showBackground(Java.new(JavaAPI.colorDrawable, JavaAPI.newColorDrawable, .int(argb)))
        }
        let brush = AndroidShapeDrawable()
        brush.setFill(value)
        if let size = placedSize { brush.fit(width: size.width, height: size.height) }
        showBackground(brush.object)
        backgroundBrush = brush
    }

    /// The brush the view's background draws, fitted to each size the view is placed at; nil for a color or none.
    private var backgroundBrush: AndroidShapeDrawable?

    /// Shows `drawable` behind the view; nil puts back the background it was made with.
    func showBackground(_ drawable: JavaObject?) {
        backgroundBrush = nil
        if madeBackground == nil {
            madeBackground = .some(Java.callObject(reference, JavaAPI.getBackground).map(JavaObject.init))
        }
        let shown = drawable ?? madeBackground ?? nil
        withExtendedLifetime(shown) { Java.call(reference, JavaAPI.setBackground, .object(shown?.reference)) }
    }

    /// A finger took hold of the view, or let go of it; a view that listens for it says what that means.
    func held(_ holding: Bool) {}

    /// The user opened the view's list, calendar or clock.
    func opened() {}

    /// The view's list, calendar, clock or popover closed.
    func closed() {}

    /// What assistive technology meets of the view: the name a test finds it by, the words read for it and the
    /// hint after them, its kind and its value - none leaves the view's own - the actions a reader offers on it and
    /// its steps where it is adjustable, told to `heard`, whether it is a heading, and whether it, or it and its
    /// children, are met at all: none, as the view is of itself.
    /// Design: docs/design/platforms/android/controls.md#what-assistive-technology-meets
    func setAccessibility(_ description: AccessibilityDescription, heard: @escaping (HeardInput) -> Bool) {
        readerHeard = heard
        accessibility = description
        writeAccessibility()
    }

    /// The element's words for assistive technology, as it last said them; nil while it said none.
    private(set) var accessibility: AccessibilityDescription?

    /// The words of the view's own road for a screen reader to its menu - a split button's arrow; nil for none.
    var readerArrow: String? { nil }

    /// Puts on the view what assistive technology meets of it: the element's words, as it last said them, and the
    /// view's own road for a reader.
    func writeAccessibility() {
        let description = accessibility
            ?? AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: nil)
        let own = ownPresence ?? Java.callInt(reference, JavaAPI.getImportantForAccessibility)
        ownPresence = own
        // Android numbers a view's presence: met 1, hidden 2, hidden with everything in it 4.
        let presence: Int32 = switch description.presence {
        case .element?: 1
        case .hidden?: 2
        case .hiddenWithContents?: 4
        case nil: own
        }
        Java.frame {
            Java.callStatic(
                JavaAPI.views, JavaAPI.setAccessibility, .object(reference), .long(number),
                .object(description.identifier.flatMap(Java.string)), .object(description.label.flatMap(Java.string)),
                .object(description.hint.flatMap(Java.string)),
                .object(description.role.flatMap(Self.accessibilityClass).flatMap(Java.string)),
                .object(description.value.flatMap(Java.string)), .object(Java.strings(description.actions)),
                .object(readerArrow.flatMap(Java.string)),
                .bool(description.role == .adjustable), .bool(description.headingLevel > 0), .int(presence))
        }
    }

    /// What a screen reader did to the view, told to its element; whether it took it.
    private(set) var readerHeard: ((HeardInput) -> Bool)?

    /// The class TalkBack says a kind by; nil for a link, which Android names no class for.
    /// Design: docs/design/platforms/android/controls.md#what-assistive-technology-meets
    static func accessibilityClass(_ role: AccessibilityRole) -> String? {
        switch role {
        case .button: "android.widget.Button"
        case .toggle: "android.widget.ToggleButton"
        case .adjustable: "android.widget.SeekBar"
        case .link: nil
        case .image: "android.widget.ImageView"
        case .text: "android.widget.TextView"
        }
    }

    /// Whether assistive technology met the view of itself - a text view is met, a layout as Android decides -
    /// read before the element first says.
    private var ownPresence: Int32?

    /// What the view does when its click comes from no touch - a screen reader's, the keyboard's - while it hears
    /// taps; nil where it takes none. A touch's tap is its press, taken as a button takes one.
    private(set) var onTapped: (() -> Void)?

    /// Whether the view's click is its own - a button's, a link's, a switch's turn - which a press on it leaves be; a
    /// plain view's click is only its tap.
    var ownsClick: Bool { false }

    /// Makes the view answer a click that came from no touch with `action`, or answer none for nil.
    func setTapped(_ action: (() -> Void)?) {
        let listening = onTapped != nil
        onTapped = action
        guard (action != nil) != listening, !ownsClick else { return }

        if action != nil {
            listen(JavaAPI.setOnClickListener)
        } else {
            Java.call(reference, JavaAPI.setOnClickListener, .object(nil))
            Java.call(reference, JavaAPI.setClickable, .bool(false))
        }
    }

    /// The user clicked or tapped the view.
    func clicked() {
        onTapped?()
    }

    /// The user chose the entry at `place` among the view's own: a picker's row, a bar's own button.
    func chose(_ place: Int) {}

    /// The user held the view down long - the one place deciding what that does: the view's own (a button's menu),
    /// else its long press - a press held before it became a drag, by the host layer's rule - and its drag; whether it
    /// took it - else Android goes on to its context menu.
    /// Design: docs/design/platforms/android/controls.md#a-long-press
    func longClicked() -> Bool {
        let tookLongPress =
            listening.hearing.contains(.longPresses) && press.longPressed() && onHeard?(.longPress) == true
        return startDrag() || tookLongPress
    }

    /// Whether a long press is the view's to decide: it hears one, it can be dragged, or - a button's menu - holds its
    /// own.
    var takesLongPress: Bool {
        listening.hearing.contains(.longPresses) || offered.words != nil || carriesPart
    }

    /// Hands the view's one long-press listener on, or takes it back, as `takesLongPress` now says - a view that took
    /// a long press of itself, or offers a context menu, still takes one.
    func longPressChanged() {
        guard takesLongPress != listensForLongPress else { return }
        _ = longClickableOfItself
        listensForLongPress = takesLongPress
        if takesLongPress {
            listen(JavaAPI.setOnLongClickListener)
        } else {
            Java.call(reference, JavaAPI.setOnLongClickListener, .object(nil))
            writeLongClickable()
        }
    }

    /// What the view writes into its context menu as the user opens it; nil where it offers none.
    private(set) var onMenuOpening: ((jobject) -> Void)?

    /// What the view does with one of its menu's items chosen, handed its place among them.
    var onMenuChose: ((Int) -> Void)?

    /// Whether the view's one long-press listener is handed on.
    private var listensForLongPress = false

    /// Whether the view takes a long press of itself, read before the host first hands it a listener for one.
    private lazy var longClickableOfItself = Java.callBool(reference, JavaAPI.isLongClickable)

    /// Writes whether the view takes a long press: of itself, for its long press or drag, or for its menu.
    private func writeLongClickable() {
        Java.call(reference, JavaAPI.setLongClickable,
            .bool(longClickableOfItself || listensForLongPress || onMenuOpening != nil))
    }

    /// Makes the view offer a context menu, which `opening` writes as the user asks for it - a long press, a
    /// secondary click - or offer none for nil.
    /// Design: docs/design/platforms/android/menus.md#a-context-menu
    func setMenu(_ opening: ((jobject) -> Void)?) {
        let offering = onMenuOpening != nil
        onMenuOpening = opening
        guard (opening != nil) != offering else { return }

        _ = longClickableOfItself
        if opening != nil {
            listen(JavaAPI.setOnCreateContextMenuListener)
        } else {
            Java.call(reference, JavaAPI.setOnCreateContextMenuListener, .object(nil))
            writeLongClickable()
            onMenuChose = nil
        }
    }

    /// The user asks for the view's context menu, to be written into `menu`.
    func opensMenu(_ menu: jobject) {
        Self.menuOpened = self
        onMenuOpening?(menu)
    }

    /// The view whose context menu Android opened last: leaving, it closes the menu.
    private static weak var menuOpened: AndroidView?

    /// Closes the context menu Android shows for this view, where it opened last: Android leaves it open over the
    /// window when the view goes.
    /// Design: docs/design/platforms/android/menus.md#a-context-menu
    private func closeItsMenu() {
        guard Self.menuOpened === self else { return }
        Self.menuOpened = nil
        let context = AndroidRuntime.context
        guard Java.jni.IsInstanceOf(Java.env, context, JavaAPI.androidActivity) != 0 else { return }
        Java.call(context, JavaAPI.closeContextMenu)
    }

    /// One of the view's menu items was chosen, by its place among them.
    func menuChose(_ item: Int) {
        onMenuChose?(item)
    }

    /// The element left the tree: the view lets go of everything that would call back into it.
    func detach() {
        closeItsMenu()
        onTapped = nil
        onMenuOpening = nil
        onMenuChose = nil
        onHeard = nil
        onFocusChanged = nil
    }

    /// Asks Android to measure and place this view and its ancestors again.
    func requestLayout() {
        Java.call(reference, JavaAPI.requestLayout)
    }

    /// Measures the view for the specs given; its size in pixels.
    func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        let size = Java.callStaticLong(JavaAPI.views, JavaAPI.measureView, .object(outermost), .int(width), .int(height))
        return (Int32(truncatingIfNeeded: size >> 32), Int32(truncatingIfNeeded: size))
    }

    /// Places the view at `place`, in points of its parent: measured there exactly and laid out, in one call.
    func layout(_ place: Rect) {
        // Each edge outward to a whole pixel: never a pixel short of what the view measured, neighbors meeting.
        // Design: docs/design/platforms/android/layout.md#points-and-pixels
        let frame = AndroidPixels.frame(place, density: density)
        let resized = laidOut.map { $0.right - $0.left != frame.right - frame.left || $0.bottom - $0.top != frame.bottom - frame.top }
            ?? true
        laidOut = frame
        Java.callStatic(
            JavaAPI.views, JavaAPI.placeView, .object(outermost),
            .int(frame.left), .int(frame.top), .int(frame.right), .int(frame.bottom))
        if resized, pivot != (0.5, 0.5) { applyTransform() }
        if resized {
            backgroundBrush?.fit(width: frame.right - frame.left, height: frame.bottom - frame.top)
            sized(width: frame.right - frame.left, height: frame.bottom - frame.top)
        }
    }

    /// The view was placed at a new size, in pixels: what it draws to its size is drawn again.
    func sized(width: Int32, height: Int32) {}

    /// Where the view's place travels (`PlacedView`); nothing of most views' follows it.
    func travels(to destination: Rect?) {}

    /// The frame its words stand in while its box travels (`PlacedView`), in points in its own coordinates; nil
    /// standing. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: Rect? {
        didSet { frameWords() }
    }

    /// Whether it stands its words in the frame the host layer gives it; most views lay out none.
    var takesWordsFrame: Bool { false }

    /// Stands its words in their frame, or as it stands; most views lay out none.
    func frameWords() {}

    /// The size the view was last placed at, in pixels; nil before its first place.
    var placedSize: (width: Int32, height: Int32)? {
        laidOut.map { ($0.right - $0.left, $0.bottom - $0.top) }
    }

    /// Whether a layout has placed the view: StateUI's, or Android's giving it a size.
    var isLaidOut: Bool {
        let standing = laidOut == nil ? standingFrame : Rect(x: 0, y: 0, width: 0, height: 0)
        return MountedElement.isLaidOut(placed: laidOut != nil, width: standing.width, height: standing.height)
    }

    /// Hands the view to a container of Android's own, which places it: its place is read from Android from now on.
    func forgetPlace() {
        laidOut = nil
    }

    /// Where the view's top left corner stands in its window, in points - the view its parent holds.
    var cornerInWindow: Point {
        let window = Java.ints([0, 0])
        Java.call(outermost, JavaAPI.getLocationInWindow, .object(window))
        var pixels: [Int32] = [0, 0]
        pixels.withUnsafeMutableBufferPointer { Java.jni.GetIntArrayRegion(Java.env, window, 0, 2, $0.baseAddress) }
        Java.release(local: window)
        return Point(x: Double(pixels[0]) / density, y: Double(pixels[1]) / density)
    }

    /// Pads the view's own content clear of `clearance`, in points: a bar reaching under the system's bars.
    func pad(_ clearance: Clearance) {
        Java.call(
            reference, JavaAPI.setPadding, .int(pixels(clearance.left)), .int(pixels(clearance.top)),
            .int(pixels(clearance.right)), .int(pixels(clearance.bottom)))
    }

    /// `points` in Android's whole pixels; a distance it cannot represent contributes none.
    func pixels(_ points: Double) -> Int32 {
        AndroidPixels.distance(points, density: density)
    }

    /// A color as Android's packed ARGB, the host layer's number as Java's `int`; nil for a value that is no color.
    static func argb(_ value: MemberValue) -> Int32? {
        value.argb.map { Int32(bitPattern: $0) }
    }
}

extension AndroidView {
    /// Where Android has the view in its parent, in points, read from the view itself: what a frame report says.
    var standingFrame: Rect {
        let (left, top) = (Java.callInt(outermost, JavaAPI.getLeft), Java.callInt(outermost, JavaAPI.getTop))
        let (right, bottom) = (Java.callInt(outermost, JavaAPI.getRight), Java.callInt(outermost, JavaAPI.getBottom))
        return Rect(
            x: Double(left) / density, y: Double(top) / density,
            width: Double(Int64(right) - Int64(left)) / density, height: Double(Int64(bottom) - Int64(top)) / density)
    }
}

extension AndroidView: PlacedView {
    /// Where the view stands in its parent, in points - where the host last laid it out, or else where Android
    /// has it; set, it is measured and placed there.
    var placedFrame: Rect {
        get {
            let frame = laidOut ?? (
                left: Java.callInt(reference, JavaAPI.getLeft), top: Java.callInt(reference, JavaAPI.getTop),
                right: Java.callInt(reference, JavaAPI.getRight), bottom: Java.callInt(reference, JavaAPI.getBottom))
            return Rect(
                x: Double(frame.left) / density, y: Double(frame.top) / density,
                width: Double(Int64(frame.right) - Int64(frame.left)) / density,
                height: Double(Int64(frame.bottom) - Int64(frame.top)) / density)
        }
        set {
            layout(newValue)
        }
    }
}
