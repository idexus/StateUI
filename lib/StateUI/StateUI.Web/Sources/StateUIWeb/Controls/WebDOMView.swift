// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view of the Web host: one DOM element the relay keeps, made with the view and let go of when its element
/// leaves the tree, with every listener hung on it.
/// Design: docs/design/platforms/web/controls.md#a-view
@MainActor
class WebDOMView {
    /// The relay's number for the DOM element.
    let node: Int32

    /// When the view was made among every view of the page - the order the display's frames serve them in, kept on
    /// this side so no relay's numbering decides it.
    let serial: Int64

    /// How many views are alive, for the tally.
    private(set) static var liveCount = 0

    #if DEBUG
    /// Each view alive: its class, its element's tag and its classes - what a test names a view that
    /// outlived its element by.
    private(set) static var liveKinds: [ObjectIdentifier: String] = [:]
    #endif

    /// The listeners hung on the element, let go of with it.
    private var listeners: [Int32] = []
    private var offered = DragAndDropOffer.none
    private var dragListener: Int32?

    /// Whether the element provides a value for its local drop surface.
    private(set) var carriesPart = false

    /// What hears a part's drag: the browser's own, or a driver telling its way.
    private var partHeard: (@MainActor (HeardInput) -> Void)?

    /// A part's drag at `phase`, `x` across and `y` down from where it began, `from`, in the view's points.
    func partDragged(_ phase: GesturePhase, x: Double, y: Double, from: Point) {
        partHeard?(.drag(phase, x: x, y: y, from: from))
    }

    /// What runs as the element's size changes, every one, by the number it is followed under: its box drawn again,
    /// its drawing, its frame read, a scroller's waiting offset moved to, a bar's edge.
    private var sizeFollowers: [(number: Int, action: @MainActor () -> Void)] = []
    private var followedSizes = 0

    /// The CSS properties this view's element holds, by name, so a value is sent only when it changes.
    private var styles: [String: String] = [:]

    /// The layout this view stands in, which writes its place.
    weak var placingLayout: WebLayoutView?

    /// Whether a layout has written the view's place, this one or one before.
    var stoodInALayout = false

    /// Where the browser lays the view out in its layout, as last read; nil before, or where it lays it out nowhere.
    var slot: Rect?

    /// How far past its frame the view's element reaches on each side - the box the browser lays out being the
    /// frame and this much more; nothing but for a picture filling its room.
    var reach: Double { 0 }

    /// The view's frame in the box the browser laid its element out in.
    func frame(laidOut box: Rect?) -> Rect? {
        guard let box, reach != 0 else { return box }
        return Rect(x: box.x + reach, y: box.y + reach, width: box.width - 2 * reach, height: box.height - 2 * reach)
    }

    /// Where the view is drawn while its place travels; nil at its slot.
    var traveling: Rect?

    /// Where the view's place travels (`PlacedView`); nothing of most views' follows it.
    func travels(to destination: Rect?) {}

    /// What `read` reads of the view with its words standing by themselves, out of the frame they stand in while
    /// its box travels - their own measure; most views stand theirs in none.
    func withOwnWords<Read>(_ read: () -> Read) -> Read { read() }

    /// The frame the view's words stand in while its box travels, in its own coordinates (`PlacedView`); most views lay
    /// out no words of their own and stand none. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: Rect? {
        get { nil }
        set {}
    }

    /// Whether the view stands its words in the frame the host layer gives it while its box travels.
    var takesWordsFrame: Bool { false }

    /// The place a layout's run last stood the view at; nil while no run places it.
    var placedByRun: HostPlacement?

    /// Whether the run last stood the view from its layout's right edge, the run standing right to left.
    var placedFromRight = false
    /// Whether an inset chain stands the view at an absolute box of its place.
    var standsByChain = false

    /// Whether the view stands where a split's panel placed it.
    var standsInAPane = false

    /// Whether the view stands in its area of a ZStack, out of any flow.
    var standsInAnArea = false

    /// How far the view is drawn from where the browser lays it out while its place travels.
    var travelOffset: (x: Double, y: Double)?

    /// The CSS properties written over its layout's while its place travels, whose own values the cache keeps.
    var overridden: Set<String> = []

    /// The size its box stands at in its layout's flow while the room around it travels by itself, written over its
    /// own; nil while it is not bound. Design: docs/design/platforms/web/pages.md#a-sidebar-sliding-beside-words
    var boundBox: Size? {
        didSet { if boundBox != oldValue { writePlace() } }
    }

    /// The direction the view writes in, which its logical sides follow.
    private(set) var isRightToLeft = false

    /// Whether the view shows, and the opacity it stands at - what the host layer's fades read.
    private(set) var isShown = true
    private(set) var opacity = 1.0

    /// The box the view paints of its own, and whether its size is followed for a gradient in it.
    private var box = WebBox()
    private var followsSize = false

    /// The CSS variables written as a box's background, by name, and whether the view's size is followed for a
    /// gradient in one.
    private var backgrounds: [String: WebBox] = [:]
    private var backgroundsFollowSize = false

    init(tag: String) {
        node = WebRelay.create(tag)
        serial = HostNumbers.next()
        made(tag)
    }

    /// A view of an element made already - an application's control's - which it lets go of as its own.
    init(adopting node: Int32) {
        self.node = node
        serial = HostNumbers.next()
        made("adopted")
    }

    /// A view of one of SVG's elements.
    init(vector tag: String) {
        node = WebRelay.createVector(tag)
        serial = HostNumbers.next()
        made(tag)
    }

    /// Counts the view made - named, in a debug build, by its class and its element's tag - and marks a control of
    /// the browser's own, whose presses are its own: a press begun in one is no press of a view around it.
    private func made(_ tag: String) {
        Self.liveCount += 1
        if isControl { attribute("data-control", "") }
        #if DEBUG
        Self.liveKinds[ObjectIdentifier(self)] = "\(type(of: self)) <\(tag)>"
        #endif
    }

    /// Whether the element has been let go of: its number names no element any more.
    private(set) var isReleased = false

    /// Takes the element off the page and lets go of it and of everything hung on it, once.
    func release() {
        guard !isReleased else { return }
        isReleased = true
        for listener in listeners { WebRelay.forget(listener) }
        listeners = []
        WebRelay.release(node)
        Self.liveCount -= 1
        #if DEBUG
        Self.liveKinds.removeValue(forKey: ObjectIdentifier(self))
        #endif
    }

    /// What the element's drag carries and whether it takes drops, as last told; `action` hears each drag.
    /// Design: docs/design/platforms/web/input.md#a-drag-between-views
    func offerDrag(_ offered: DragAndDropOffer, carriesPart: Bool = false,
                   _ action: @escaping @MainActor (HeardInput) -> Void) {
        guard offered != self.offered || carriesPart != self.carriesPart else { return }
        self.offered = offered
        self.carriesPart = carriesPart
        partHeard = carriesPart ? action : nil
        if let told = dragListener {
            WebRelay.forget(told)
            listeners.removeAll { $0 == told }
        }
        let listener = WebRelay.listener { if let heard = WebRelay.dragHeard { action(heard) } }
        dragListener = listener
        listeners.append(listener)
        WebRelay.offerDrag(node, offered, part: carriesPart, listener)
    }

    /// Runs `action` whenever the element's size changes, until `stopFollowingSize` with the number it answers: one
    /// observer of the page's carries every follower, and goes with the element.
    /// Design: docs/design/platforms/web/layout.md#where-a-view-stands
    @discardableResult
    func followSize(_ action: @escaping @MainActor () -> Void) -> Int {
        if followedSizes == 0 {
            WebRelay.observeSize(node, held(WebRelay.listener { [weak self] in
                for follower in self?.sizeFollowers ?? [] { follower.action() }
            }))
        }
        followedSizes += 1
        sizeFollowers.append((followedSizes, action))
        return followedSizes
    }

    /// How many follow the element's size.
    var sizeFollowerCount: Int { sizeFollowers.count }

    /// Stops running what `followSize` answered `number` for.
    func stopFollowingSize(_ number: Int) {
        sizeFollowers.removeAll { $0.number == number }
    }

    /// A listener the element lets go of as it leaves.
    func held(_ listener: Int32) -> Int32 {
        listeners.append(listener)
        return listener
    }

    /// Runs `action` whenever the element hears `event`.
    func listen(_ event: String, _ action: @escaping @MainActor () -> Void) {
        let listener = WebRelay.listener(action)
        listeners.append(listener)
        WebRelay.listen(node, event, listener)
    }

    /// Runs `action` whenever the relay hears `kind` on the element.
    func hear(_ kind: WebListenerKind, _ action: @escaping @MainActor () -> Void) {
        let listener = WebRelay.listener(action)
        listeners.append(listener)
        WebRelay.hear(node, kind, listener)
    }

    /// Follows a press on the element as a button takes it: `action` hears each phase, where the press stands, the
    /// element's size and whether a finger presses (`WebRelay.eventPress`).
    /// Design: docs/design/platforms/web/input.md#taps
    func hearPress(_ action: @escaping @MainActor (GesturePhase, Point, Size, Bool) -> Void) {
        hear(.press) {
            let press = WebRelay.eventPress
            action(press.phase, press.at, press.size, press.byFinger)
        }
    }

    /// Runs `action` whenever the user asks for the element's menu: a right click, or a finger held still.
    func listenForMenu(_ action: @escaping @MainActor () -> Void) {
        let listener = WebRelay.listener(action)
        listeners.append(listener)
        WebRelay.listenForMenu(node, listener)
    }

    /// How long the user holds the element down still before it is held, in milliseconds.
    var longPressTime = HandReading.longPress {
        didSet { if longPressTime != oldValue { WebRelay.waitForLongPress(node, longPressTime) } }
    }

    /// Runs `action` whenever the user holds the element down still for `longPressTime`: its release is then no click.
    /// Design: docs/design/platforms/web/input.md#a-long-press
    func listenForLongPress(_ action: @escaping @MainActor () -> Void) {
        let listener = WebRelay.listener(action)
        listeners.append(listener)
        WebRelay.listenForLongPress(node, longPressTime, listener)
    }

    /// Says when a pointer takes hold of the element, and once when it lets go - lifted, called off, or gone off it.
    func listenForHolding(pressed: @escaping @MainActor () -> Void, released: @escaping @MainActor () -> Void) {
        var holding = false
        listen("pointerdown") {
            holding = true
            pressed()
        }
        for event in ["pointerup", "pointercancel", "pointerleave"] {
            listen(event) {
                guard holding else { return }
                holding = false
                released()
            }
        }
    }

    /// Sets a CSS property, or takes it away for nil; one written over while a place travels waits for it to land.
    func style(_ name: String, _ value: String?) {
        guard styles[name] != value else { return }
        styles[name] = value
        if !overridden.contains(name) { WebRelay.setStyle(node, name, value) }
        // The width the layout gives the view - no more than its most - else its most, which a field's padding
        // yields to.
        // Design: docs/design/platforms/web/look.md#a-fields-padding
        if name == "width" || name == "max-width" {
            let most = styles["max-width"]
            let width = styles["width"].map { width in most.map { "min(\(width), \($0))" } ?? width } ?? most
            WebRelay.setStyle(node, "--stateui-width", width)
        }
    }

    /// The value of a CSS property as the view's own say keeps it.
    func styled(_ name: String) -> String? {
        styles[name]
    }

    /// Whether the user selects the view's words, as the view says it - a text's "text" or "none"; nil for the
    /// page's own.
    var ownSelection: String? {
        didSet { showSelection() }
    }

    /// The touch the page keeps over the view while the hand is the view's - a press dragged, two fingers, a layout's
    /// hand - which selects nothing then; nil where the hand is the page's.
    /// Design: docs/design/platforms/web/input.md#a-press-dragged-and-a-pinch
    var handTouch: String? {
        didSet {
            style("touch-action", handTouch)
            showSelection()
        }
    }

    private func showSelection() {
        let selection = handTouch == nil ? ownSelection : "none"
        style("user-select", selection)
        style("-webkit-user-select", selection)
    }

    /// What the element is drawn over, under its whole box: a color, or a brush's first color; nil for the
    /// browser's own. A field's box is its field, the picture the page's look draws in it kept.
    /// Design: docs/design/platforms/web/look.md#a-views-background
    func setBackground(_ value: MemberValue?) {
        style("background-color", WebCSS.fill(HostMaterial(value).painted))
    }

    /// The language the view says its words, and those of the views in it, are written in; nil where it holds its
    /// parent's.
    private(set) var language: LanguageTag?

    /// Says the view's words are written in `language`, on its `lang`; nil holds its parent's.
    func setLanguage(_ language: LanguageTag?) {
        guard language != self.language else { return }
        self.language = language
        attribute("lang", language?.identifier)
    }

    /// Sets an attribute, or takes it away for nil.
    func attribute(_ name: String, _ value: String?) {
        #if DEBUG
        if name == "class", let value, let kind = Self.liveKinds[ObjectIdentifier(self)] {
            Self.liveKinds[ObjectIdentifier(self)] = String(kind.prefix { $0 != "." }) + "." + value
        }
        #endif
        WebRelay.setAttribute(node, name, value)
    }

    /// Takes `opacity` as the author's, drawn under the opacity of the run placing the view, where one does.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    func setOpacity(_ opacity: Double) {
        self.opacity = opacity
        let drawn = opacity * (placedByRun?.drawnOpacity ?? 1)
        style("opacity", drawn >= 1 ? nil : WebCSS.number(max(0, drawn)))
    }

    /// Whether the view takes input; a form control grays itself.
    func setEnabled(_ enabled: Bool) {
        attribute("aria-disabled", enabled ? nil : "true")
    }

    /// Whether the view and everything in it let a press go to what stands behind them.
    func setIgnoresInput(_ ignores: Bool) {
        attribute("data-ignores-input", ignores ? "" : nil)
    }

    /// Whether the view shows; a hidden one takes no room, so its layout's places are read before it goes or comes.
    func setShown(_ shown: Bool) {
        if shown != isShown, let layout = placingLayout {
            layout.placing?.beforeChange(along: Array(sequence(first: layout, next: { $0.placingLayout })))
        }
        isShown = shown
        attribute("hidden", shown ? nil : "")
    }

    /// Whether the view stands only to be measured: its box kept, so the browser measures it, and neither drawn,
    /// reached, focused nor read by assistive technology.
    func setMeasuredOnly(_ only: Bool) {
        attribute("data-measured-only", only ? "" : nil)
    }

    /// How the view is drawn over its place, its own say.
    private(set) var ownDrawing = HostDrawingTransform.identity

    /// The matrix last written, with the transform and size it was written for.
    private var writtenMatrix: (transform: HostDrawingTransform, width: Double, height: Double, text: String)?

    /// How the layout placing the view by a run draws it, the size the run gives it and where its place stands
    /// in the layout; nil while it stands in its own place.
    private(set) var placedDrawing: HostDrawingTransform?
    private(set) var placedSize: Size?
    private(set) var placedAt: Point?

    /// Draws the view as the run placing it says, at the size the run gives it and moved to where its place stands
    /// - written again whenever any of them changes, as the matrix turns and scales the view about a pivot of that
    /// size; nil for none.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    func drawInRun(_ drawing: HostDrawingTransform?, size: Size?, at origin: Point? = nil) {
        guard drawing != placedDrawing || size != placedSize || origin != placedAt else { return }
        placedDrawing = drawing
        placedSize = size
        placedAt = origin
        writeTransform()
    }

    /// How the view is drawn over its place: moved, turned, scaled about its pivot, as the host layer's matrix says -
    /// under the run that places it, where one does.
    /// Design: docs/design/platforms/web/controls.md#drawn-over-its-place
    func setTransform(_ transform: HostDrawingTransform) {
        ownDrawing = transform
        writeTransform()
    }

    /// How much larger the view draws what it shows about its middle, inside its own transform, its place as laid
    /// out: an icon image's canvas, its live area filling its square (`WebImageView`); 1 for none.
    var innerScale = 1.0 {
        didSet { if innerScale != oldValue { writeTransform() } }
    }

    /// The view's drawing: moved to where a run places it and where its place travels, then as its transform says,
    /// for its size as drawn - what it shows scaled about its middle by `innerScale` within.
    func writeTransform(size drawn: Size? = nil) {
        let transform = ownDrawing.under(placedDrawing)
        let shifts = [placedAt.map { ($0.x, $0.y) }, travelOffset.map { ($0.x, $0.y) }].compactMap { $0 }
        let moved = shifts.isEmpty ? nil : shifts.map {
            "translate(\(WebCSS.signedPixels($0.0)), \(WebCSS.signedPixels($0.1)))"
        }.joined(separator: " ")
        let inner = innerScale == 1 ? nil : "scale(\(WebCSS.number(innerScale)))"
        guard !transform.isIdentity else {
            // About the view's middle, the origin's own: a move written before it stays as it is.
            let written = [moved, inner].compactMap { $0 }
            style("transform", written.isEmpty ? nil : written.joined(separator: " "))
            return style("transform-origin", nil)
        }
        let size = drawn ?? placedSize ?? WebRelay.size(of: node)
        style("transform-origin", "0 0")
        let matrix = matrix(of: transform, width: size.width, height: size.height)
        let middle = (WebCSS.signedPixels(size.width / 2), WebCSS.signedPixels(size.height / 2))
        let within = inner.map {
            " translate(\(middle.0), \(middle.1)) \($0) translate(-\(middle.0), -\(middle.1))"
        } ?? ""
        style("transform", (moved.map { $0 + " " + matrix } ?? matrix) + within)
    }

    /// The matrix as CSS, written again only for another transform or size: a run moving a view on writes its move
    /// alone again.
    /// Design: docs/design/platforms/web/controls.md#drawn-over-its-place
    private func matrix(of transform: HostDrawingTransform, width: Double, height: Double) -> String {
        if let written = writtenMatrix, written.transform == transform, written.width == width,
           written.height == height {
            return written.text
        }
        let m = transform.matrix(width: width, height: height)
        let values = [m.m11, m.m12, m.m13, m.m14, m.m21, m.m22, m.m23, m.m24,
                      m.m31, m.m32, m.m33, m.m34, m.m41, m.m42, m.m43, m.m44]
        let text = "matrix3d(" + values.map(WebCSS.number).joined(separator: ", ") + ")"
        writtenMatrix = (transform, width, height, text)
        return text
    }

    /// What assistive technology meets of the view: its name and what it does, its level as a heading, whether it
    /// is met at all, and the identifier a driver finds it by.
    /// Design: docs/design/platforms/web/controls.md#what-assistive-technology-meets
    func setAccessibility(_ description: AccessibilityDescription) {
        attribute("data-identifier", description.identifier)
        // An element left out alone says nothing of its own: ARIA meets one with words whatever its role says.
        let says = description.presence != .hidden
        named.attribute("aria-label", says && description.label?.isEmpty == false ? description.label : nil)
        named.attribute("aria-description", says && description.hint?.isEmpty == false ? description.hint : nil)
        spoken = (description.headingLevel > 0, !says, description.role)
        writeRole()
        attribute("aria-valuetext", says ? description.value : nil)
        roleBearer.attribute("aria-level", spoken.heading && says ? String(description.headingLevel) : nil)
        let whole = description.presence == .hiddenWithContents || (!says && holdsItsOwn)
        attribute("aria-hidden", whole ? "true" : nil)
    }

    /// Whether all the view's element holds is its own, no element of the tree standing in it - a control of the
    /// browser's own, a view named through an element of its own: left out alone, it is hidden whole, as the browser
    /// meets a control, or a view saying a state of its own, whatever role it is given.
    var holdsItsOwn: Bool { isControl || named !== self }

    /// The element assistive technology names the view by: its own, or the browser's control it stands around.
    var named: WebDOMView { self }

    /// The element the view's role stands on: its own, or the browser's button a split stands around.
    var roleBearer: WebDOMView { self }

    /// Whether the view is a control of the browser's own, which takes taps, the keyboard and a role of itself.
    var isControl: Bool { false }

    /// The role the view plays where nothing says otherwise: a container the user taps is a button.
    var role: String? {
        isTapped ? "button" : nil
    }

    /// Whether the user taps the view though it is no control of the browser's own.
    var isTapped = false {
        didSet {
            guard isTapped != oldValue else { return }
            attribute("data-taps", isTapped ? "" : nil)
            attribute("tabindex", isTapped ? "0" : nil)
            writeRole()
        }
    }

    /// Whether assistive technology meets the view as a heading, whether it skips it, and the kind it said, as its
    /// words last said.
    private var spoken: (heading: Bool, skipped: Bool, kind: AccessibilityRole?) = (false, false, nil)

    /// The one writer of the view's role, from all it is: skipped, else a heading, else the kind it says, else its
    /// own (`role`) - a container the user taps a button.
    func writeRole() {
        roleBearer.attribute("role", spoken.skipped ? "none" : spoken.heading ? "heading" : spoken.kind.map(Self.role) ?? role)
    }

    /// The document's role for a kind the view says it is.
    static func role(_ kind: AccessibilityRole) -> String {
        switch kind {
        case .button: "button"
        case .toggle: "switch"
        case .adjustable: "slider"
        case .link: "link"
        case .image: "img"
        case .text: "paragraph"
        }
    }

    /// The direction the view lays out and writes in.
    func setDirection(_ direction: LayoutDirection) {
        isRightToLeft = direction == .rightToLeft
        attribute("dir", isRightToLeft ? "rtl" : "ltr")
    }

    /// Paints the view's own box - its fill, its outline, its shape - again as its size changes where a gradient is in it.
    /// Design: docs/design/platforms/web/drawing.md#a-brush-on-a-box
    func setBox(_ box: WebBox) {
        self.box = box
        if box.followsSize, !followsSize {
            followsSize = true
            followSize { [weak self] in self?.writeBox() }
        }
        writeBox()
    }

    /// The view's box as it stands.
    var paintedBox: WebBox { box }

    /// Writes the CSS variable `name` as `box`'s background over the view - a gradient's for the view's size, again
    /// as the size changes; nil takes it away.
    /// Design: docs/design/platforms/web/drawing.md#a-brush-on-a-box
    func styleBackground(_ name: String, _ box: WebBox?) {
        backgrounds[name] = box
        if box?.followsSize == true, !backgroundsFollowSize {
            backgroundsFollowSize = true
            followSize { [weak self] in
                guard let self else { return }
                for name in backgrounds.keys.sorted() { writeBackground(name) }
            }
        }
        writeBackground(name)
    }

    private func writeBackground(_ name: String) {
        guard let box = backgrounds[name] else { return style(name, nil) }
        let size = box.followsSize ? WebRelay.size(of: node) : Size(width: 0, height: 0)
        style(name, box.styles(size: size).first { $0.0 == "background" }?.1 ?? nil)
    }

    private func writeBox() {
        let size = box.followsSize ? WebRelay.size(of: node) : Size(width: 0, height: 0)
        for (name, value) in box.styles(size: size) { style(name, value) }
    }

    /// The room kept inside the view's edge.
    func setPadding(_ padding: Insets?) {
        for (side, length) in WebCSS.sides(padding) { style("padding-\(side)", length) }
    }
}
