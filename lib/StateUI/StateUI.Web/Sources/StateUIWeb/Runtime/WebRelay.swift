// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWeb

/// The JavaScript relay beneath the host, in Swift's words: an element is the number the relay keeps it under,
/// words cross as UTF-8, and the page calls a listener back by its number.
/// Design: docs/design/platforms/web/runtime.md#the-relay
@MainActor
enum WebRelay {
    /// What each listener runs, by its number.
    private static var listeners: [Int32: () -> Void] = [:]
    private static var nextListener: Int32 = 1

    /// What a display frame runs, at its time.
    static var onFrame: ((Double) -> Void)?

    /// What runs as every outermost call from the page ends: the turn the browser's event loop asks for.
    static var afterEntry: () -> Void = {}

    /// Hands the page the two functions it calls Swift through.
    static func start() {
        handOver()
        nameKeys()
    }

    /// Tells the relay the page's name of each key writing no character, by its number: Swift's names alone.
    private static func nameKeys() {
        let named = WebShortcuts.names.sorted { $0.key.rawValue < $1.key.rawValue }
        let numbers = named.map { Double($0.key.rawValue) }
        utf8(named.map(\.value).joined(separator: "\u{0}")) { text, length in
            numbers.withUnsafeBufferPointer { stateui_web_name_keys($0.baseAddress, Int32(numbers.count), text, length) }
        }
    }

    /// Hands them over from a nonisolated function: a closure written in a `@MainActor` one is MainActor's.
    private nonisolated static func handOver() {
        stateui_web_start(
            { listener in MainActor.assumeIsolated { WebRelay.heard(listener) } },
            { time in MainActor.assumeIsolated { WebRelay.frame(at: time) } })
    }

    /// How many calls from the page stand open.
    private static var open = 0

    /// Runs `body` as a call from the page, and what runs after every call as the outermost ends. A call the
    /// browser makes inside another - a frame's document loading as its element is put in the page - is a part
    /// of the outer one, and so is one made while that ends.
    /// Design: docs/design/platforms/web/runtime.md#the-relay
    static func entry(_ body: () -> Void) {
        open += 1
        defer { open -= 1 }
        body()
        if open == 1 { afterEntry() }
    }

    private static func heard(_ listener: Int32) {
        entry { listeners[listener]?() }
    }

    private static func frame(at time: Double) {
        entry { onFrame?(time) }
    }

    /// A listener for `action`, under a number the page calls it by until `forget`.
    static func listener(_ action: @escaping () -> Void) -> Int32 {
        let number = nextListener
        nextListener += 1
        listeners[number] = action
        return number
    }

    /// How many listeners the page can call now: what a test counts to see nothing outlived its view.
    static var listenerCount: Int { listeners.count }

    /// Lets go of the listener `number`, and the relay of whatever it hung for it.
    static func forget(_ number: Int32) {
        listeners[number] = nil
        stateui_web_forget(number)
    }

    /// A listener for `action`, let go of as the page calls it.
    static func once(_ action: @escaping () -> Void) -> Int32 {
        let number = nextListener
        nextListener += 1
        listeners[number] = { [number] in
            listeners[number] = nil
            action()
        }
        return number
    }

    static var body: Int32 { stateui_web_body() }

    static func create(_ tag: String) -> Int32 {
        utf8(tag) { stateui_web_create($0, $1) }
    }

    /// Makes an element of SVG's - `svg`, `path` - and answers its number.
    static func createVector(_ tag: String) -> Int32 {
        utf8(tag) { stateui_web_create_vector($0, $1) }
    }

    /// An SVG shape's bounds in its own space, before any transform.
    static func shapeBounds(of element: Int32) -> Rect {
        let read = numbers(4) { stateui_web_read_shape_bounds(element, $0) }
        return Rect(x: read[0], y: read[1], width: read[2], height: read[3])
    }

    static func beginMove(_ element: Int32) -> Bool { stateui_web_begin_move(element) != 0 }
    static func finishMove(_ element: Int32, available: Bool) { stateui_web_finish_move(element, available ? 1 : 0) }

    static func release(_ element: Int32) {
        stateui_web_release(element)
    }

    static func insert(_ child: Int32, into parent: Int32, at index: Int) {
        stateui_web_insert(parent, child, Int32(index))
    }

    static func detach(_ element: Int32) {
        stateui_web_detach(element)
    }

    /// Stands the element out of its layout's flow where it is drawn, deaf and met by no assistive technology.
    static func standOut(_ element: Int32) {
        stateui_web_stand_out(element)
    }

    static func setText(_ element: Int32, _ text: String) {
        utf8(text) { stateui_web_set_text(element, $0, $1) }
    }

    /// Sets an attribute, or takes it away for nil.
    static func setAttribute(_ element: Int32, _ name: String, _ value: String?) {
        utf8(name) { name, nameLength in
            guard let value else { return stateui_web_remove_attribute(element, name, nameLength) }
            utf8(value) { stateui_web_set_attribute(element, name, nameLength, $0, $1) }
        }
    }

    /// Sets a CSS property of the element's own style, or takes it away for nil.
    static func setStyle(_ element: Int32, _ name: String, _ value: String?) {
        utf8(name) { name, nameLength in
            utf8(value ?? "") { stateui_web_set_style(element, name, nameLength, $0, $1) }
        }
    }

    static func setValue(_ element: Int32, _ text: String) {
        utf8(text) { stateui_web_set_value(element, $0, $1) }
    }

    /// The words of a field the user types in, as words the user did not type: its undo steps go with the words.
    static func setWords(_ element: Int32, _ text: String) {
        utf8(text) { stateui_web_set_words(element, $0, $1) }
    }

    static func setFlag(_ element: Int32, _ name: String, _ on: Bool) {
        utf8(name) { stateui_web_set_flag(element, $0, $1, on ? 1 : 0) }
    }

    static func flag(of element: Int32, _ name: String) -> Bool {
        utf8(name) { stateui_web_read_flag(element, $0, $1) != 0 }
    }

    static func setNumber(_ element: Int32, _ name: String, _ value: Double) {
        utf8(name) { stateui_web_set_number(element, $0, $1, value) }
    }

    static func number(of element: Int32, _ name: String) -> Double {
        utf8(name) { stateui_web_read_number(element, $0, $1) }
    }

    /// Selects `length` UTF-16 units of a field's words from `start`.
    static func select(_ element: Int32, from start: Int, length: Int) {
        stateui_web_select(element, Int32(start), Int32(length))
    }

    static func value(of element: Int32) -> String {
        copyRead(length: stateui_web_read_value(element))
    }

    static func listen(_ element: Int32, _ event: String, _ listener: Int32) {
        utf8(event) { stateui_web_listen(element, $0, $1, listener) }
    }

    /// Calls `listener` whenever the relay hears `kind` on the element.
    static func hear(_ element: Int32, _ kind: WebListenerKind, _ listener: Int32) {
        stateui_web_hear(element, kind.rawValue, listener)
    }

    /// Calls `listener` as the user asks for the element's menu: a right click, or a finger held still.
    static func listenForMenu(_ element: Int32, _ listener: Int32) {
        stateui_web_listen_menu(element, HandReading.longPress, WebPress.finger, listener)
    }

    /// Calls `listener` as the user long-presses the element - `time` milliseconds, no farther than a drag's
    /// distance.
    static func listenForLongPress(_ element: Int32, _ time: Double, _ listener: Int32) {
        stateui_web_listen_long_press(element, time, WebPress.finger, WebPress.pointer, listener)
    }

    /// Makes the element's long press wait `time` milliseconds.
    static func waitForLongPress(_ element: Int32, _ time: Double) {
        stateui_web_long_press_time(element, time)
    }

    /// The number at `index` of the event being heard - what a listener of its kind is told.
    static func eventNumber(_ index: Int) -> Double { stateui_web_event_number(Int32(index)) }

    /// How many clicks the event being heard counts.
    static var eventClicks: Int { Int(stateui_web_event_number(0)) }

    /// The press being heard: its phase, where it stands from the element's top left corner, the element's size, and
    /// whether a finger presses.
    static var eventPress: (phase: GesturePhase, at: Point, size: Size, byFinger: Bool) {
        (GesturePhase(rawValue: Int32(stateui_web_event_number(0))) ?? .cancelled,
         Point(x: stateui_web_event_number(1), y: stateui_web_event_number(2)),
         Size(width: stateui_web_event_number(3), height: stateui_web_event_number(4)),
         stateui_web_event_number(5) != 0)
    }

    /// Where the pointer of the event being heard is, from the listening element's top left corner.
    static var eventPoint: Point { Point(x: stateui_web_event_number(1), y: stateui_web_event_number(2)) }

    /// The pointer of the event being heard: its number, where it is on the page, its kind and its button.
    static var eventPointer: (id: Int, at: Point, kind: WebPress.Pointer, button: Int) {
        (Int(stateui_web_event_number(3)), Point(x: stateui_web_event_number(4), y: stateui_web_event_number(5)),
         WebPress.Pointer(rawValue: Int32(stateui_web_event_number(6))) ?? .mouse, Int(stateui_web_event_number(7)))
    }

    /// The wheel's turn down of the event being heard, and whether a key made it a pinch.
    static var eventWheel: (down: Double, pinches: Bool) {
        (stateui_web_event_number(8), stateui_web_event_number(9) != 0)
    }

    /// The scale of the gesture being heard, from 1 as it began.
    static var eventScale: Double { stateui_web_event_number(10) }

    /// How far the gesture being heard has turned since it began, in degrees clockwise.
    static var eventRotation: Double { stateui_web_event_number(19) }

    /// Whether ⌥/Alt was held as the event being heard happened.
    static var eventAlt: Bool { stateui_web_event_number(20) != 0 }

    /// Whether an input method was composing the words as the event being heard happened.
    static var eventComposing: Bool { stateui_web_event_number(21) != 0 }

    /// Whether the event being heard happened to the listening element itself, not to one inside it.
    static var eventIsOwn: Bool { stateui_web_event_number(22) != 0 }

    /// Whether another element than the listening one holds the pointer of the event being heard now.
    static var eventPointerHeldElsewhere: Bool { stateui_web_event_number(23) != 0 }

    /// The size of the element hearing the event.
    static var eventSize: Size {
        Size(width: stateui_web_event_number(11), height: stateui_web_event_number(12))
    }

    /// Whether the click being heard fell on a label beside its control, which the browser clicks next.
    static var eventPassesToControl: Bool { stateui_web_event_number(13) != 0 }

    /// The wheel's turn across and down of the event being heard, in pixels.
    static var eventScroll: Point { Point(x: stateui_web_event_number(14), y: stateui_web_event_number(15)) }

    /// When the event being heard happened, in the page's milliseconds - the frame clock's own.
    static var eventTime: Double { stateui_web_event_number(16) }

    /// The notches of the wheel the event being heard turned, a notch an event across and down, the way they move
    /// what is under the hand - where the browser measures the wheel in lines or pages; nil where in pixels.
    static var eventNotches: Point? {
        guard stateui_web_event_number(17) != 0 else { return nil }

        func notch(_ turn: Double) -> Double { turn > 0 ? -1 : turn < 0 ? 1 : 0 }
        return Point(x: notch(stateui_web_event_number(18)), y: notch(stateui_web_event_number(8)))
    }

    /// Calls `listener` as `element` comes near the view of the scroller `root`, and as it goes away - the scroller's
    /// one listener, once for every element a frame saw (`eventNearness`).
    static func watchNearness(_ element: Int32, of root: Int32, _ listener: Int32) {
        stateui_web_watch_nearness(element, root, listener)
    }

    /// The elements the nearness being heard is of, each with whether it came near.
    static var eventNearness: [(element: Int32, near: Bool)] {
        (0..<Int(stateui_web_event_number(0))).map { index in
            (Int32(stateui_web_event_number(Int32(1 + 2 * index))), stateui_web_event_number(Int32(2 + 2 * index)) != 0)
        }
    }

    /// Puts one entry of the page's own on the browser's history.
    static func pushHistory() {
        stateui_web_push_history()
    }

    /// Goes back over the page's own entry of the browser's history, where it stands on it - never off the site from
    /// an entry the page did not put there; whether it went.
    @discardableResult
    static func backHistory() -> Bool {
        stateui_web_back_history() != 0
    }

    /// What the page stands as: whether its tab shows, and whether it holds the keyboard.
    static var pageState: (shown: Bool, focused: Bool) {
        let state = stateui_web_page_state()
        return (state & 1 != 0, state & 2 != 0)
    }

    /// Calls `changed` as the page's tab shows or hides or the page takes or loses the keyboard, and `leaving` as
    /// the browser leaves the page.
    static func listenToPage(changed: Int32, leaving: Int32) {
        stateui_web_listen_page(changed, leaving)
    }

    /// Calls `listener` as the page starts and each time the fragment of its address changes.
    static func listenForLinks(_ listener: Int32) {
        stateui_web_listen_links(listener)
    }

    /// Calls `listener` each time the focus comes into an element of the page.
    static func listenToFocus(_ listener: Int32) {
        stateui_web_listen_focus(listener)
    }

    /// The page's address where it carries a fragment - a link into the application; empty otherwise.
    /// The application's `stateui.json` beside the page; empty where none stands there.
    static var applicationFile: [UInt8] {
        Array(copyRead(length: stateui_web_application_file()).utf8)
    }

    static var pageLink: String {
        copyRead(length: stateui_web_page_link())
    }

    /// Calls `listener` whenever the browser's history moves.
    static func listenToHistory(_ listener: Int32) {
        stateui_web_listen_history(listener)
    }

    /// Calls the act `name` of the application's scripts with `words`; `listener` hears its promise settle.
    static func callScript(_ name: String, _ words: String, _ listener: Int32) {
        utf8(name) { name, length in utf8(words) { stateui_web_call_script(name, length, $0, $1, listener) } }
    }

    /// What the scripts' act gave, or why it broke, or what they told.
    static var scriptWords: String { copyRead(length: stateui_web_script_words()) }

    /// Whether the scripts' act being heard kept its promise.
    static var scriptKept: Bool { stateui_web_event_number(0) != 0 }

    /// Calls `listener` each time the application's scripts tell `name`.
    static func listenToScript(_ name: String, _ listener: Int32) {
        utf8(name) { stateui_web_listen_script($0, $1, listener) }
    }

    /// Calls `element`'s own method `name`.
    static func callMethod(_ element: Int32, _ name: String) {
        utf8(name) { stateui_web_call_method(element, $0, $1) }
    }

    /// The number the event being heard carries in its `detail` - a custom element's, or a click's count.
    static var eventDetail: Double { stateui_web_event_number(0) }

    /// The words the event being heard carries in its `detail` - a custom element's own.
    static var eventWords: String { copyRead(length: stateui_web_event_words()) }

    /// The `<iframe>` `element` shows `source`: the address made for a document written in place; nil for an
    /// address shown.
    @discardableResult
    static func showInIFrame(_ element: Int32, _ source: WebViewSource) -> String? {
        switch source {
        case .address(let address):
            utf8(address) { _ = stateui_web_iframe_show(element, IFrameSource.address.rawValue, $0, $1) }
            return nil
        case .html(let words, let base):
            let length = utf8(WebDocumentAddress.document(words, base: base)) {
                stateui_web_iframe_show(element, IFrameSource.document.rawValue, $0, $1)
            }
            return copyRead(length: length)
        }
    }

    /// What the page can know of the frame's document: whether it is of the page's own site, and its history.
    static func iFrameState(_ element: Int32) -> (reachable: Bool, back: Bool, forward: Bool) {
        let state = stateui_web_iframe_state(element)
        return (state & 1 != 0, state & 2 != 0, state & 4 != 0)
    }

    /// The frame's document's address where it is of the page's own site; "" where not.
    static func iFrameAddress(_ element: Int32) -> String {
        copyRead(length: stateui_web_iframe_address(element))
    }

    /// A step of the frame's own; whether it could take it.
    static func iFrameStep(_ element: Int32, _ step: IFrameStep) -> Bool {
        stateui_web_iframe_step(element, step.rawValue) != 0
    }

    /// What a frame is given to show: an address, or a document written in place.
    enum IFrameSource: Int32 {
        case address = 0
        case document
    }

    /// A step of a frame's own: back, forward, or the page again.
    enum IFrameStep: Int32 {
        case back = 0
        case forward
        case reload
    }

    /// The JSON a script run in the frame's document answers; nil where it could not run.
    static func evaluateInIFrame(_ element: Int32, _ script: String) -> String? {
        let length = utf8(script) { stateui_web_iframe_evaluate(element, $0, $1) }
        return length < 0 ? nil : copyRead(length: length)
    }

    /// Shows the popover `element` under `anchor`, or beside it, else at `point` in the window.
    static func showPopover(
        _ element: Int32, under anchor: Int32 = 0, at point: Point = Point(x: 0, y: 0), beside: Bool = false
    ) {
        stateui_web_show_popover(element, anchor, point.x, point.y, beside ? 1 : 0)
    }

    static func hidePopover(_ element: Int32) {
        stateui_web_hide_popover(element)
    }

    /// Shows the `<dialog>` `element` over the page, modal; `closeModal` closes it.
    static func showModal(_ element: Int32) {
        stateui_web_show_modal(element)
    }

    static func closeModal(_ element: Int32) {
        stateui_web_close_modal(element)
    }

    /// Scrolls `element` into view, standing as `alignment` (`ScrollAlignment`'s number) says.
    static func scrollIntoView(_ element: Int32, alignment: Int32) {
        stateui_web_scroll_into_view(element, alignment)
    }

    /// The pointer of the event being heard goes on telling `element` until it lets go.
    static func capturePointer(_ element: Int32) {
        stateui_web_capture_pointer(element)
    }

    /// The pointer of the press being heard goes on telling `element` until it lets go, unless the press went down
    /// on a control inside it, whose press it is.
    static func capturePress(_ element: Int32) {
        stateui_web_capture_press(element)
    }

    /// Whether the page stands on one of Apple's platforms, whose shortcuts Command takes.
    static var onApple: Bool { stateui_web_apple() != 0 }

    /// Whether the page is as narrow as a phone's, where a sheet stands from the bottom and a stack slides.
    static var narrowPage: Bool { stateui_web_narrow_page() != 0 }

    /// Whether what the event being heard happened on, up to `element`, scrolls up and down.
    static func eventScrollsUnder(_ element: Int32) -> Bool { stateui_web_scrolls_under(element) != 0 }

    /// Calls `done` once `element`'s animations have run - soon, where nothing moves it.
    static func afterMotion(_ element: Int32, _ done: @escaping () -> Void) -> Int32 {
        let listener = once(done)
        stateui_web_after_motion(element, listener)
        return listener
    }

    /// The event being heard no longer does what the page would do with it.
    static func takeEvent() {
        stateui_web_take_event()
    }

    static func observeSize(_ element: Int32, _ listener: Int32) {
        stateui_web_observe_size(element, listener)
    }

    /// Whether the browser lays `element` out: it stands in the page, and in no element shown as nothing.
    static func isLaidOut(_ element: Int32) -> Bool {
        stateui_web_is_laid_out(element) != 0
    }

    /// Whether the popover `element` stands in the page closed.
    static func isClosedPopover(_ element: Int32) -> Bool {
        stateui_web_is_closed_popover(element) != 0
    }

    /// Whether the press under way took down the popover `element`, or the one standing by it.
    /// Design: docs/design/platforms/web/pages.md#pressed-again
    static func pressClosed(_ element: Int32) -> Bool {
        stateui_web_press_closed(element) != 0
    }

    /// Has the page tell once more, a task later, that the popover `element` closed.
    static func tellClosed(_ element: Int32) {
        stateui_web_tell_closed(element)
    }

    /// Whether the style sheet stands `element` over its siblings, out of its parent's flow.
    static func standsOver(_ element: Int32) -> Bool {
        stateui_web_stands_over(element) != 0
    }

    /// Whether a bar's buttons and title stand over one another or beyond its edges.
    static func crowded(_ element: Int32) -> Bool {
        stateui_web_crowded(element) != 0
    }

    /// Moves the element from `dx`, `dy` points off its place to it, on the sidebar's slide.
    static func slide(_ element: Int32, from dx: Double, _ dy: Double) {
        stateui_web_slide_from(element, dx, dy)
    }

    /// The element's box on the page, from the page's top left.
    static func box(of element: Int32) -> Rect {
        let read = numbers(4) { stateui_web_read_box(element, $0) }
        return Rect(x: read[0], y: read[1], width: read[2], height: read[3])
    }

    /// The element's size in its layout, before any transform.
    static func size(of element: Int32) -> Size {
        let read = numbers(2) { stateui_web_read_size(element, $0) }
        return Size(width: read[0], height: read[1])
    }

    /// The element's own size offered `width` and `height`, each nil for all its content takes: what a layout's
    /// program asks of a view, and an inset of a band standing along a side.
    static func fitting(_ element: Int32, width: Double?, height: Double? = nil) -> Size {
        let read = numbers(2) { stateui_web_read_fitting(element, width ?? .nan, height ?? .nan, $0) }
        return Size(width: read[0], height: read[1])
    }

    /// Where each child stands in its layout, before any transform, by `(layout, child)` pairs; nil for a child laid
    /// out nowhere, and a layout's own size for a pair of it with itself.
    static func places(_ pairs: [(layout: Int32, child: Int32)]) -> [Rect?] {
        guard !pairs.isEmpty else { return [] }
        let flat = pairs.flatMap { [$0.layout, $0.child] }
        let read = flat.withUnsafeBufferPointer { list in
            numbers(pairs.count * 4) { stateui_web_read_places(list.baseAddress, Int32(pairs.count), $0) }
        }
        return (0..<pairs.count).map { index in
            let at = index * 4
            guard !read[at].isNaN else { return nil }
            return Rect(x: read[at], y: read[at + 1], width: read[at + 2], height: read[at + 3])
        }
    }

    /// How far the element is scrolled.
    static func scroll(of element: Int32) -> Point {
        let read = numbers(2) { stateui_web_read_scroll(element, $0) }
        return Point(x: read[0], y: read[1])
    }

    static func scroll(_ element: Int32, to point: Point) {
        stateui_web_scroll_to(element, point.x, point.y)
    }

    /// `count` numbers the relay writes.
    private static func numbers(_ count: Int, _ read: (UnsafeMutablePointer<Double>) -> Void) -> [Double] {
        [Double](unsafeUninitializedCapacity: count) { buffer, written in
            read(buffer.baseAddress!)
            written = count
        }
    }

    /// The page wears `color` under its window, and keeps it for its next start, under the system's light or dark;
    /// nil wears and keeps none.
    static func keepPageColor(_ color: String?) {
        utf8(color ?? "") { stateui_web_keep_page_color($0, $1) }
    }

    static func setTitle(_ title: String) {
        utf8(title) { stateui_web_set_title($0, $1) }
    }

    /// The site's name the page's head gives, its `application-name`; "" where it gives none.
    static var siteName: String { copyRead(length: stateui_web_site_name()) }

    static func requestFrame() {
        stateui_web_request_frame()
    }

    /// Asks the page to call once more after `milliseconds`, in place of the call asked for before.
    static func wake(after milliseconds: Double) {
        stateui_web_wake_after(milliseconds)
    }

    static var now: Double { stateui_web_now() }

    static var prefersDark: Bool { stateui_web_prefers_dark() != 0 }

    /// The accent the page draws its controls in, as ARGB.
    static var accentColor: UInt32 { UInt32(bitPattern: stateui_web_accent_color()) }

    /// The color the page writes words in where none is given, as ARGB (`Color.text`).
    static var wordsColor: UInt32 { UInt32(bitPattern: stateui_web_words_color()) }

    /// Draws the page's controls in `argb`, the host's own accent again where nil.
    static func useAccentColor(_ argb: UInt32?) {
        stateui_web_use_accent_color(Int32(bitPattern: argb ?? 0), argb == nil ? 0 : 1)
    }

    /// Shows the page in `theme`: the root's color scheme, which the browser's controls and the host's colors
    /// follow; none for the system's.
    static func useTheme(_ theme: Theme?) {
        // The relay takes the theme's number, 0 for the system's.
        stateui_web_use_theme(theme?.rawValue ?? 0)
    }

    /// Draws a canvas's `numbers` and `words` (WebCanvasDrawing) on the `<canvas>` element.
    static func drawCanvas(_ element: Int32, _ numbers: [Double], words: [String]) {
        utf8(words.joined(separator: "\u{0}")) { text, length in
            numbers.withUnsafeBufferPointer {
                stateui_web_draw_canvas(element, $0.baseAddress, Int32(numbers.count), text, length)
            }
        }
    }

    /// The local day and time of day.
    static var localDateTime: LocalDateTime {
        let read = numbers(7) { stateui_web_local_date_time($0) }.map { Int($0) }
        return LocalDateTime(
            date: LocalDate(year: read[0], month: read[1], day: read[2]),
            time: LocalTime(hour: read[3], minute: read[4], second: read[5], millisecond: read[6]))
    }

    /// The device's clock: how many seconds its zone stands from UTC at a second since 1970. The browser's time field
    /// sets the second where its time has one.
    static let clock = HostLocalClock(setsSeconds: true) { second in
        let offset = stateui_web_utc_offset_at(Double(second))
        return offset.isFinite ? Int(offset) : nil
    }

    /// How far `zone` - the local one where nil - is from UTC at noon on `day` - now where nil - in minutes; nil
    /// for a zone the browser does not know.
    static func utcOffset(of zone: String?, on day: LocalDate?) -> Int? {
        let minutes = utf8(zone ?? "") {
            stateui_web_utc_offset($0, $1, Int32(day?.year ?? 0), Int32(day?.month ?? 0), Int32(day?.day ?? 0))
        }
        return minutes.isFinite ? Int(minutes) : nil
    }

    /// Tells a screen reader `words`.
    static func announce(_ words: String) {
        utf8(words) { stateui_web_announce($0, $1) }
    }

    /// Offers `text` and `address` - each where given - to the browser's share sheet, `listener` told once it answers:
    /// event 1 and "1" shared or "0" cancelled, or 0 and why not, read by `file_words`.
    static func share(text: String?, address: String?, _ listener: Int32) {
        utf8(text ?? "") { words, wordsLength in
            utf8(address ?? "") { shared, sharedLength in
                stateui_web_share(words, text == nil ? -1 : wordsLength, shared, address == nil ? -1 : sharedLength, listener)
            }
        }
    }

    /// Puts `words` on the browser's clipboard, where the page may write it.
    static func writeClipboard(_ words: String, _ listener: Int32) {
        utf8(words) { stateui_web_clipboard_write($0, $1, listener) }
    }

    /// Reads the browser's clipboard, `listener` told once it answers: event 1 and its words, or 0 and why not, both
    /// read by `file_words`.
    static func readClipboard(_ listener: Int32) {
        stateui_web_clipboard_read(listener)
    }

    /// Takes the focus off the field holding it; whether one held it.
    static func blurField() -> Bool { stateui_web_blur_field() != 0 }

    /// Puts the focus on `element` or the first in it that takes it; whether it holds it.
    static func focus(_ element: Int32) -> Bool { stateui_web_focus(element) != 0 }

    /// Does an Edit menu's own entry to the field the user last typed into, which takes the focus back.
    /// Design: docs/design/platforms/web/pages.md#the-edit-menu
    static func edit(_ command: EditCommand) {
        stateui_web_edit(Int32(EditCommand.allCases.firstIndex(of: command) ?? 0))
    }

    static func unfocus(_ element: Int32) {
        stateui_web_unfocus(element)
    }

    /// Whether `element`, or one in it, holds the focus.
    static func holdsFocus(_ element: Int32) -> Bool { stateui_web_holds_focus(element) != 0 }

    /// What the browser keeps under `key` for the page's site; "" for nothing.
    static func stored(_ key: String) -> String {
        copyRead(length: utf8(key) { stateui_web_stored($0, $1) })
    }

    /// The files the page says the application's `Images` hold; nil where the page says none - one the `stateui`
    /// tool did not write.
    /// Design: docs/design/platforms/web/controls.md#pictures
    static let pictures: Set<String>? = {
        let length = stateui_web_pictures()
        guard length >= 0 else { return nil }
        return Set(copyRead(length: length).split(separator: "\n").map(String.init))
    }()

    /// Keeps `words` under `key` for the page's site; whether the browser could.
    static func store(_ words: String, under key: String) -> Bool {
        utf8(key) { key, keyLength in utf8(words) { stateui_web_store(key, keyLength, $0, $1) != 0 } }
    }

    /// The screen's smallest width where its user points by touch; 0 where by a mouse or a pen.
    static var touchScreen: Double { stateui_web_touch_screen() }

    /// The visible part of the page against the page's own viewport: the viewport's height, the visible part's top in
    /// it, its height and its scale (`WebKeyboardPlace`).
    static var viewport: (layout: Double, top: Double, visible: Double, scale: Double) {
        (stateui_web_viewport_part(0), stateui_web_viewport_part(1), stateui_web_viewport_part(2),
         stateui_web_viewport_part(3))
    }

    /// Calls `listener` whenever the visible part of the page moves or changes its size.
    static func listenToViewport(_ listener: Int32) {
        stateui_web_listen_viewport(listener)
    }

    /// Has the foot of the page's safe area keep clear of a keyboard `height` CSS pixels tall.
    static func useKeyboard(_ height: Double) {
        stateui_web_use_keyboard(height)
    }

    /// Whether the user asked for less motion.
    static var reducesMotion: Bool { stateui_web_reduces_motion() != 0 }

    /// Whether the user asked for more contrast.
    static var prefersMoreContrast: Bool { stateui_web_prefers_more_contrast() != 0 }

    /// Calls `listener` whenever less motion or more contrast is asked for, or no longer.
    static func listenToAccessibility(_ listener: Int32) {
        stateui_web_listen_accessibility(listener)
    }

    /// Calls `listener` whenever the browser's font size changes.
    static func listenToTextSize(_ listener: Int32) {
        stateui_web_listen_text_size(listener)
    }

    static func listenToAppearance(_ listener: Int32) {
        stateui_web_listen_appearance(listener)
    }

    /// The user's locale as the browser has it, word by word (`WebEnvironment.locale`).
    static var localeWords: [String] {
        copyRead(length: stateui_web_locale_words()).split(separator: "\u{0}", omittingEmptySubsequences: false)
            .map(String.init)
    }

    /// Calls `listener` whenever the user's languages change.
    static func listenToLocale(_ listener: Int32) {
        stateui_web_listen_locale(listener)
    }

    /// Calls `listener` whenever the screen's density turns - a window moved to another screen, the page zoomed.
    static func listenToDensity(_ listener: Int32) {
        stateui_web_listen_density(listener)
    }

    /// The words the relay read last, `length` bytes of UTF-8.
    static func copyRead(length: Int32) -> String {
        guard length > 0 else { return "" }
        let bytes = [UInt8](unsafeUninitializedCapacity: Int(length)) { buffer, count in
            buffer.withMemoryRebound(to: CChar.self) { stateui_web_copy_read($0.baseAddress) }
            count = Int(length)
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// `text` as the relay reads words: its UTF-8 and their length.
    static func utf8<Result>(_ text: String, _ body: (UnsafePointer<CChar>?, Int32) -> Result) -> Result {
        var text = text
        return text.withUTF8 { bytes in
            bytes.withMemoryRebound(to: CChar.self) { body($0.baseAddress, Int32($0.count)) }
        }
    }
}
