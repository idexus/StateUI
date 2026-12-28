// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A Button: an `android.widget.Button` whose click reaches Swift through its `StateUIListener`.
@MainActor
final class AndroidButtonView: AndroidTextualView {
    /// The view's click is its own - a button's - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// What the button does when it is clicked.
    var onClicked: (() -> Void)?

    /// What the button does as a finger takes hold of it.
    var onPressed: (() -> Void)?

    /// What the button does as the finger lets go, whether or not it clicked.
    var onReleased: (() -> Void)?

    /// What the button draws itself with: a fill, an outline and its corners, in points.
    private var look = AndroidButtonBox()

    /// The icon, where it stands, how it fills the room, and the picture held for it.
    private var icon = Icon()

    /// Whether a picture is handed to the native button, which draws it.
    var showsPictureForTesting: Bool { icon.picture != nil }

    /// The picture it shows, by its source; nil where it shows none.
    var pictureForTesting: HostPicture? { icon.picture == nil ? nil : icon.source }

    /// Whether the button has words in sight: without them its icon stands alone in the middle.
    private var hasWords = false

    /// The button's words, and whether they stand beside its icon: out of sight, they name it to TalkBack through
    /// the host layer's words (`AccessibilityDescription`).
    private var words = ""
    private var showsWords = true


    /// What the icon was last shown as, so an unchanged one is not sent again.
    private var shownIcon: Icon.Shown?

    /// The pixels added to each side of the padding where the button is placed, standing its icon and its words
    /// together in the middle; not the button's own, so left out of what it measures.
    private var sideRoom: Int32 = 0

    /// The layout holding the button and, over it, its content; nil for a button made for its words.
    /// Design: docs/design/platforms/android/controls.md#a-controls-content
    private(set) var contentHolder: AndroidControlContent?

    /// What a layout places: the holder of a button made for content, else the button.
    override var outermost: jobject { contentHolder?.reference ?? reference }

    /// The form it is made in: Android's `Button`, or a link - Android has no control of its own for one, so a
    /// `TextView` in the theme's link colors, underlined, which a touch and the keyboard choose.
    /// Design: docs/design/platforms/android/controls.md#a-link
    let kind: ButtonKind

    /// `Paint.UNDERLINE_TEXT_FLAG`.
    private static let underline: Int32 = 8

    /// A button in the form `kind` says; `holdsContent` makes it for the views it stands in place of its words.
    init(kind: ButtonKind = .button, holdsContent: Bool = false) {
        self.kind = kind
        super.init { _ in
            guard kind == .link else {
                return Java.new(JavaAPI.button, JavaAPI.newButton, .object(AndroidRuntime.context))
            }
            let link = Java.new(JavaAPI.textView, JavaAPI.newTextView, .object(AndroidRuntime.context))
            // Its words in the theme's link color, dimmed while the link cannot be chosen - the theme's link colors
            // dim nothing - which the view then keeps as its own.
            if let theme = Java.callObject(link.reference, JavaAPI.getLinkTextColors) {
                let argb = Java.callInt(theme, JavaAPI.getDefaultColor)
                Java.release(local: theme)
                let colors = Java.callStaticObject(
                    JavaAPI.views, JavaAPI.textColors, .object(AndroidRuntime.context), .int(argb))
                Java.call(link.reference, JavaAPI.setTextColors, .object(colors))
                Java.release(local: colors)
            }
            return link
        }
        if kind == .link {
            let flags = Java.callInt(reference, JavaAPI.getPaintFlags)
            Java.call(reference, JavaAPI.setPaintFlags, .int(flags | Self.underline))
            Java.call(reference, JavaAPI.setFocusable, .bool(true))
            // In the middle of a taller row, where Android draws the picture beside them; a text view stands words at its top.
            Java.call(
                reference, JavaAPI.setGravity,
                .int(AndroidViewConstants.gravity(across: .start) | AndroidViewConstants.gravity(down: .center)))
        }
        Java.call(reference, JavaAPI.setAllCaps, .bool(false))
        setLeastSize(width: 0, height: 0)

        listen(JavaAPI.setOnClickListener, JavaAPI.setOnTouchListener)
        if holdsContent { contentHolder = AndroidControlContent(face: self) }
    }

    /// The least pixels the button takes, in place of its theme's: a button is its words and its padding.
    /// Design: docs/design/platforms/android/controls.md#a-buttons-size
    func setLeastSize(width: Int32, height: Int32) {
        Java.call(reference, JavaAPI.setMinWidth, .int(width))
        Java.call(reference, JavaAPI.setMinimumWidth, .int(width))
        Java.call(reference, JavaAPI.setMinHeight, .int(height))
        Java.call(reference, JavaAPI.setMinimumHeight, .int(height))
    }

    /// A click is the button's own event - a tap is its press, as any view's; a button whose click opens its menu
    /// opens it, and so does a split button's arrow.
    override func clicked() {
        let at = Java.callFloat(listener.reference, JavaAPI.takeDownX)
        if opening == .click || opening == .arrow && onArrow(at) { showMenu() } else { onClicked?() }
    }

    /// How the button opens its menu, whether it shows the arrow saying its click does, and what its menu writes
    /// into a menu as it opens.
    private(set) var opening = MenuOpening.none
    private(set) var showsArrow = false
    private(set) var writeMenu: ((jobject) -> Void)?

    /// How wide a split button's arrow stands, the arrow's side - Material's arrow fills the middle half of it
    /// across - how far the mark after the words stands from them, and how high the line setting the arrow off, in
    /// points.
    private static let arrowWidth = 32.0
    private static let arrowSide = 18.0
    private static let markGap = 6.0
    private static let lineHeight = 20.0

    /// Gives the button its menu, opened as `opening` says: by a click, an arrow after the words where `showsArrow`;
    /// by a split button's arrow, the click the button's own; or held. Android's Views draw no split button: its
    /// arrow is the button's, at its right edge, set off by a line, and a long press opens its menu too.
    /// Design: docs/design/platforms/android/controls.md#a-buttons-menu
    func setMenu(_ opening: MenuOpening, showsArrow: Bool, _ write: ((jobject) -> Void)?) {
        writeMenu = opening == .none ? nil : write
        let showsArrow = opening == .click && showsArrow
        guard opening != self.opening || showsArrow != self.showsArrow else { return }
        let arrowed = (opening == .arrow) != (self.opening == .arrow)
        self.opening = opening
        if arrowed { writeAccessibility() }
        longPressChanged()
        self.showsArrow = showsArrow
        rightRoom = opening == .arrow ? pixels(Self.arrowWidth)
            : showsArrow ? pixels(Self.arrowSide / 2 + Self.markGap) : 0
        paddingSet()
        shownIcon = nil
        showIcon(room: placedSize)
    }

    override var readerArrow: String? { ButtonMenu.arrowWords(for: opening) }

    /// A screen reader asked for the split's menu by its arrow's action: shown as the arrow shows it, none while the
    /// button takes no press - a disabled branch's; whether it was.
    func arrowAsked() -> Bool {
        guard opening == .arrow, Java.callBool(reference, JavaAPI.isEnabled) else { return false }
        showMenu()
        return true
    }

    /// Whether a finger went down `x` pixels across the button on a split button's arrow.
    private func onArrow(_ x: Float) -> Bool {
        guard x >= 0, let width = placedSize?.width else { return false }
        return x >= Float(width - pixels(Self.arrowWidth))
    }

    /// Whether the button's context menu takes its long press (`ButtonMenu.opensContextMenuHeld`), asked as it comes.
    var opensContextMenuHeld: () -> Bool = { false }

    /// A long press opens a split button's menu, and a held one's - before a drag of it - unless the button's context
    /// menu takes it: then it goes on as any view's, to its drag or Android's context menu.
    override func longClicked() -> Bool {
        if opening == .arrow || opening == .longPress, !opensContextMenuHeld() {
            showMenu()
            return true
        }
        if super.takesLongPress { return super.longClicked() }
        guard opening == .none, onMenuOpening == nil else { return false }
        return enclosingDrag()?.startDrag(heldBy: self) ?? false
    }

    // Android delivers the hold to the clickable child, even when its row supplies the drag.
    var enclosingDrag: () -> AndroidView? = { nil }

    override var takesLongPress: Bool {
        opening == .arrow || opening == .longPress || super.takesLongPress || enclosingDrag() != nil
    }

    /// Shows the button's menu (`popUpMenu`); a test replaces it to see a menu asked for without one popping up.
    static var showsMenu: @MainActor (AndroidButtonView) -> Void = { $0.popUpMenu() }

    private func showMenu() {
        Self.showsMenu(self)
    }

    /// Android's menu popping up at the button, its entries written as it opens.
    private func popUpMenu() {
        guard let writeMenu else { return }
        Java.frame {
            guard let popup = Java.callStaticObject(JavaAPI.menus, JavaAPI.popUpMenu, .object(reference)),
                  let items = Java.callObject(popup, JavaAPI.popupMenuItems)
            else { return }
            writeMenu(items)
            Java.call(popup, JavaAPI.showPopupMenu)
        }
    }

    override func held(_ holding: Bool) {
        (holding ? onPressed : onReleased)?()
    }

    // MARK: - Its look

    /// The button's fill: its look is drawn again with it.
    override func setBackground(_ value: MemberValue?) {
        look.fill = value
        drawLook()
    }

    /// The button's outline and shape, the width in points and one where none is said; no outline, a plain
    /// rectangle and no fill keep the theme's look.
    func setOutline(stroke: MemberValue?, width: Double?, shape: MemberValue?) {
        look.stroke = stroke
        look.lineWidth = width
        look.shape = AndroidShapeDrawable.Shape(container: shape)
        drawLook()
    }

    /// The platform's colored button - its background and words' colors - which the window's main action wears;
    /// nil for the theme's plain one.
    private var colored: (background: JavaObject, words: JavaObject)?

    /// The theme's colors for an error, which a destructive action's words wear; nil for any other.
    private var critical: JavaObject?

    /// What the button stands for (`ButtonRoleLook`): the window's main action wears the platform's colored button,
    /// its background where the button draws no look of its own and its words' colors where none is written; a
    /// destructive one's words stand in the theme's color for an error where none is written. The way out stands
    /// plain.
    /// Design: docs/design/platforms/android/controls.md#a-buttons-look
    func setRole(_ role: ButtonRole?) {
        self.role = role
        // What the tree writes is weighed where the colors are used: these stand only where nothing is written.
        let look = ButtonRoleLook(role, fills: false, colorsWords: false)
        let colors = look.fillsInAccent != (colored != nil)
        let words = look.wordsInCritical != (critical != nil)
        guard colors || words else { return }
        if colors {
            colored = look.fillsInAccent ? Java.frame {
                let context = AndroidRuntime.context
                let background = Java.callStaticObject(JavaAPI.views, JavaAPI.coloredBackground, .object(context))
                let words = Java.callStaticObject(JavaAPI.views, JavaAPI.coloredWords, .object(context))
                return background.flatMap { background in words.map { (JavaObject(background), JavaObject($0)) } }
            } : nil
        }
        if words {
            critical = look.wordsInCritical ? Java.frame {
                Java.callStaticObject(JavaAPI.views, JavaAPI.errorWords, .object(AndroidRuntime.context))
                    .map(JavaObject.init)
            } : nil
        }
        drawLook()
        setTextColor(writtenTextColor)
    }

    /// The role the tree gave the button; nil for none.
    private(set) var role: ButtonRole?

    override var plainWordColors: JavaObject { colored?.words ?? critical ?? super.plainWordColors }

    /// The words' color, which an icon is drawn in too.
    override func setTextColor(_ color: MemberValue?) {
        super.setTextColor(color)
        shownIcon = nil
        showIcon(room: placedSize)
    }

    /// One shape under the platform's pressed ripple, or the theme's background - the colored button's for the
    /// main action - where nothing is said.
    /// Design: docs/design/platforms/android/controls.md#a-buttons-look
    private func drawLook() {
        guard look.paints else {
            look.forget()
            return showBackground(colored?.background)
        }
        showBackground(look.pressable(density: density, size: placedSize))
    }

    // MARK: - Its icon

    /// The picture beside the words `spacing` points away - the platform's gap for nil - or alone where
    /// there are none, filling its room as `aspect` says; in a square `size` points across where one is written.
    func setIcon(
        _ source: HostPicture?, side: IconSide, spacing: Double?, size: Double? = nil, aspect: ContentMode,
        showsWords: Bool
    ) {
        if showsWords != self.showsWords {
            self.showsWords = showsWords
            showWords()
        }
        if source != icon.source {
            letGoOfIcon()
            icon.source = source
            icon.size = source.flatMap(AndroidPictures.size(of:))
            icon.held = source.flatMap { AndroidPictures.take($0, sample: 1) }
        }
        icon.side = side
        icon.spacing = spacing
        icon.box = size
        icon.aspect = aspect
        showIcon(room: placedSize)
    }

    /// The words decide where the icon goes: beside them, or alone in the middle.
    override func setText(_ text: String) {
        words = text
        showWords()
    }

    /// The words' frame writes its padding whole, with no side room: laid out again, the icon takes its room anew.
    override func frameWords() {
        sideRoom = 0
        super.frameWords()
    }

    /// The words in sight where they show, else none: a button holding content stands it in their place, and the
    /// host layer names it by them.
    private var inSight: String {
        guard showsWords, contentHolder == nil else { return "" }
        return words
    }

    private func showWords() {
        let shown = inSight
        super.setText(shown)
        hasWords = !shown.isEmpty
        showIcon(room: placedSize)
    }

    /// An icon standing alone is sized to the room the button is placed in, before it is placed there; a
    /// button only moving keeps it.
    override func layout(_ place: Rect) {
        // A button holding content is placed as its holder, which stands the button and the content in it.
        guard contentHolder == nil else { return super.layout(place) }
        let room = (
            width: AndroidPixels.size(place.width, density: density),
            height: AndroidPixels.size(place.height, density: density))
        if !hasWords, placedSize.map({ $0 != room }) ?? true { showIcon(room: room) }
        standTogether(width: room.width)
        super.layout(place)
    }

    /// Measured as if the side room were not there: as wide again as it adds, less what it adds. With no words it
    /// holds its icon at its own size inside its padding, which Android, drawing it over the button, measures not.
    override func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        // A button holding content is as large as its holder measures: its content and its padding.
        guard contentHolder == nil else { return super.measure(width: width, height: height) }
        let measured: (width: Int32, height: Int32)
        if sideRoom > 0 {
            let mode = width & AndroidViewConstants.modes
            let wider = AndroidPixels.size(Double(Int64(AndroidViewConstants.size(width)) + 2 * Int64(sideRoom)))
            let widened = mode == AndroidViewConstants.unspecified ? width : AndroidViewConstants.spec(mode, wider)
            let wide = super.measure(width: widened, height: height)
            measured = (AndroidPixels.size(Double(Int64(wide.width) - 2 * Int64(sideRoom))), wide.height)
        } else {
            measured = super.measure(width: width, height: height)
        }
        guard !hasWords, let size = iconSizeWritten() ?? icon.size else { return measured }

        func holding(_ spec: Int32, _ measured: Int32, _ least: Int32) -> Int32 {
            switch AndroidViewConstants.mode(spec) {
            case AndroidViewConstants.exactly: measured
            case AndroidViewConstants.atMost: min(max(measured, least), AndroidViewConstants.size(spec))
            default: max(measured, least)
            }
        }
        // The padding as it stands with no words' frame: what the frame reaches into it taken back.
        let reach = appliedReach
        let across = Int64(Java.callInt(reference, JavaAPI.getPaddingLeft)) + Int64(Java.callInt(reference, JavaAPI.getPaddingRight))
            - Int64(reach.left) - Int64(reach.right)
        let down = Int64(Java.callInt(reference, JavaAPI.getPaddingTop)) + Int64(Java.callInt(reference, JavaAPI.getPaddingBottom))
            - Int64(reach.top) - Int64(reach.bottom)
        return (
            holding(width, measured.width, AndroidPixels.size(Double(Int64(size.width) + across))),
            holding(height, measured.height, AndroidPixels.size(Double(Int64(size.height) + down))))
    }

    /// Stands the icon beside the words in the middle with them, on a button `width` pixels wide.
    /// Design: docs/design/host/layout.md#a-buttons-picture-and-words
    private func standTogether(width: Int32) {
        let reference = reference
        let (left, top) = (Java.callInt(reference, JavaAPI.getPaddingLeft), Java.callInt(reference, JavaAPI.getPaddingTop))
        let (right, bottom) = (Java.callInt(reference, JavaAPI.getPaddingRight), Java.callInt(reference, JavaAPI.getPaddingBottom))
        var side: Int32 = 0
        if hasWords, icon.picture != nil {
            let gap = Java.callInt(reference, JavaAPI.getCompoundDrawablePadding)
            let picture = Int64(Java.callInt(reference, JavaAPI.getCompoundPaddingLeft))
                + Int64(Java.callInt(reference, JavaAPI.getCompoundPaddingRight)) - Int64(left) - Int64(right) - Int64(gap)
            side = AndroidPixels.distance(ButtonArithmetic.sideRoom(
                Double(Int64(width) - Int64(left) - Int64(right) + 2 * Int64(sideRoom)),
                picture: Double(picture), gap: Double(gap),
                words: Double(wordsWidth), side: icon.side), rounding: .down)
        }
        guard side != sideRoom else { return }
        Java.call(reference, JavaAPI.setPadding,
                  .int(Int32(exactly: Int64(left) - Int64(sideRoom) + Int64(side)) ?? 0), .int(top),
                  .int(Int32(exactly: Int64(right) - Int64(sideRoom) + Int64(side)) ?? 0), .int(bottom))
        sideRoom = side
    }

    /// The pixels the words take on one line, as the button's paint draws them.
    private var wordsWidth: Float {
        Java.frame {
            guard let paint = Java.callObject(reference, JavaAPI.getPaint) else { return 0 }
            let words = Java.string(text)
            defer { Java.release(local: words) }
            return Java.callFloat(paint, JavaAPI.measureText, .object(words))
        }
    }

    override func sized(width: Int32, height: Int32) {
        look.fit(width: width, height: height)
    }

    /// The padding is the icon's room too.
    override func setPadding(_ insets: Insets?) {
        super.setPadding(insets)
        paddingSet()
        showIcon(room: placedSize)
    }

    override func showBackground(_ drawable: JavaObject?) {
        super.showBackground(drawable)
        paddingSet()
    }

    /// The padding was set afresh, with no side room in it: it is worked out again where the button stands.
    private func paddingSet() {
        sideRoom = 0
        if let placed = placedSize { standTogether(width: placed.width) }
    }

    override func detach() {
        super.detach()
        onClicked = nil
        onPressed = nil
        onReleased = nil
        writeMenu = nil
        letGoOfIcon()
    }

    /// Puts the icon on the button when what shows changed: beside its words at its own size, or alone,
    /// sized to the room inside the padding as its aspect says; in a written square, a platform icon's drawing
    /// fills it and its margin stands past it (`AndroidPictures.iconLiveArea`).
    private func showIcon(room: (width: Int32, height: Int32)?) {
        let written = iconSizeWritten()
        let alone = written ?? (hasWords ? (width: Int32(0), height: Int32(0)) : iconSizeAlone(in: room))
        let outset = written.map { AndroidPictures.outset(of: icon.source, in: $0) } ?? 0
        let shown = Icon.Shown(
            source: icon.source, side: icon.side, spacing: icon.spacing, words: hasWords,
            width: alone.width, height: alone.height, outset: outset, arrow: showsArrow || opening == .arrow)
        guard shown != shownIcon else { return }
        shownIcon = shown

        let position = Self.position(of: icon.side)
        let splits = opening == .arrow
        let arrowRight = splits ? pixels((Self.arrowWidth - Self.arrowSide) / 2)
            : Int32(exactly: Int64(paddingRight) - Int64(pixels(Self.arrowSide / 4))) ?? 0
        let arrow = shown.arrow ? Java.string(StateUI.PlatformIcon.down.androidDrawable) : nil
        defer { Java.release(local: arrow) }
        withExtendedLifetime(icon.picture) {
            Java.callStatic(
                JavaAPI.views, JavaAPI.setIcon, .object(reference), .object(icon.picture?.reference),
                .int(position), .int(iconGap(icon.spacing)), .int(alone.width), .int(alone.height),
                .int(outset), .int(rightRoom), .object(arrow), .bool(splits), .int(pixels(Self.arrowSide)),
                .int(arrowRight),
                .int(pixels(Self.arrowWidth)), .int(pixels(Self.lineHeight)))
        }
    }

    /// Where a button's picture stands of its words, as the host's Java places it.
    static func position(of side: IconSide) -> Int32 {
        switch side {
        case .automatic, .start: 0
        case .end: 1
        case .top: 2
        case .bottom: 3
        }
    }

    /// The icon's size in the square its written size makes, placed as the aspect says; nil where none is written.
    private func iconSizeWritten() -> (width: Int32, height: Int32)? {
        AndroidPictures.inSquare(icon.box, size: icon.size, aspect: icon.aspect, density: density)
    }

    /// The icon's size shown alone: the room inside the padding, filled as the aspect says.
    private func iconSizeAlone(in room: (width: Int32, height: Int32)?) -> (width: Int32, height: Int32) {
        guard let room, let size = icon.size, size.width > 0, size.height > 0
        else { return (0, 0) }

        let inside = (
            width: Double(Int64(room.width) - Int64(Java.callInt(reference, JavaAPI.getPaddingLeft))
                - Int64(Java.callInt(reference, JavaAPI.getPaddingRight))),
            height: Double(Int64(room.height) - Int64(Java.callInt(reference, JavaAPI.getPaddingTop))
                - Int64(Java.callInt(reference, JavaAPI.getPaddingBottom))))

        switch icon.aspect {
        case .center:
            return size
        case .stretch:
            return (AndroidPixels.size(inside.width), AndroidPixels.size(inside.height))
        case .fit, .fill:
            let scale = max(0, min(inside.width / Double(size.width), inside.height / Double(size.height)))
            return (AndroidPixels.size(Double(size.width) * scale), AndroidPixels.size(Double(size.height) * scale))
        }
    }

    /// Lets go of the icon's picture.
    private func letGoOfIcon() {
        if let held = icon.held { AndroidPictures.letGo(held) }
        icon.held = nil
    }

    /// A button's icon.
    private struct Icon {
        var source: HostPicture?
        var size: (width: Int32, height: Int32)?
        var side: IconSide = .start
        var spacing: Double?
        var box: Double?
        var aspect: ContentMode = .fit
        var held: AndroidPictures.Held?

        /// The picture's bitmap, while the button holds one.
        var picture: JavaObject? { held?.bitmap }

        /// What an icon shows as: its picture, where, and its size alone in pixels.
        struct Shown: Equatable {
            let source: HostPicture?
            let side: IconSide
            let spacing: Double?
            let words: Bool
            let width: Int32
            let height: Int32
            let outset: Int32
            let arrow: Bool
        }
    }
}

extension AndroidButtonView: AndroidContentFace {
    /// Its padding: a button holding content shows no picture and no words.
    var contentRoom: (left: Double, top: Double, right: Double, bottom: Double) {
        func points(_ method: jmethodID) -> Double { Double(Java.callInt(reference, method)) / density }
        return (points(JavaAPI.getPaddingLeft), points(JavaAPI.getPaddingTop), points(JavaAPI.getPaddingRight),
                points(JavaAPI.getPaddingBottom))
    }
}
