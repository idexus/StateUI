// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A `GtkButton`: its caption, its picture and how they look, whether it takes a press, the press going down and
/// let go, and the click it raises.
/// Design: docs/design/platforms/gtk/controls.md#a-buttons-picture
@MainActor
final class GTKButtonView: GTKView {
    /// What the button does when the user clicks it, presses it and lets the press go.
    var onClicked: (() -> Void)?
    var onPressed: (() -> Void)?
    var onReleased: (() -> Void)?

    /// The gesture a press and its end come through, wherever it ends.
    let press: OpaquePointer

    /// How the button opens its menu, which makes its control: GTK's button - holding a menu opened on a long press -
    /// its menu button, or libadwaita's split button.
    let opening: MenuOpening

    /// The form it is made in: GTK's button, or its `GtkLinkButton` holding no address - its words in the theme's
    /// link color, a link to assistive technology.
    /// Design: docs/design/platforms/gtk/controls.md#a-link
    let kind: ButtonKind

    /// A button, or one that stays pressed in while what it turns on is on - or, holding a menu, GTK's menu button
    /// opening it, libadwaita's split button, its click its own and its menu behind the arrow, or GTK's button
    /// opening it on a long press.
    /// Design: docs/design/views/controls.md#a-buttons-menu
    init(
        kind: ButtonKind = .button, toggles: Bool = false, menu opening: MenuOpening = .none, holdsContent: Bool = false
    ) {
        press = gtk_gesture_drag_new()!
        self.opening = opening
        // GTK's link button is a button whose click is its own: one opening a menu, or staying pressed, is none.
        let kind = toggles ? .button : ButtonForm.form(kind, opening: opening)
        self.kind = kind
        contentLayout = holdsContent ? GTKSingleChildView() : nil
        super.init { _ in
            switch opening {
            case .none, .longPress:
                toggles ? gtk_toggle_button_new() : kind == .link ? gtk_link_button_new("") : gtk_button_new()
            case .click: gtk_menu_button_new()
            case .arrow: adw_split_button_new()
            }
        }
        if kind == .link {
            // GTK opens nothing of its own: a link's address is the host layer's, opened as its click is heard.
            connectAnswering(UnsafeMutableRawPointer(widget), "activate-link", number: number) { _, _ in 1 }
        }
        if opening == .click { gtk_menu_button_set_always_show_arrow(widget.opaque, 1) }
        if opening != .click {
            connect("clicked") { _, data in
                MainActor.assumeIsolated { GTKView.find(viewNumber(data))?.clicked() }
            }
        }
        connectSignal(UnsafeMutableRawPointer(press), "drag-begin", number: number) { (_, _: Double, _: Double, data) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKButtonView)?.onPressed?() }
        }
        connectSignal(UnsafeMutableRawPointer(press), "drag-end", number: number) { (_, _: Double, _: Double, data) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKButtonView)?.onReleased?() }
        }
        gtk_widget_add_controller(widget, press)
        if let contentLayout {
            gtk_widget_add_css_class(contentLayout.widget, GTKStyleSheet.buttonContent)
            // A link's words' color stops at its content too.
            if kind == .link { gtk_widget_add_css_class(contentLayout.widget, GTKStyleSheet.linkContent) }
            setChild(contentLayout.widget)
        }
    }

    /// The layout its content stands in - the button's own child - in place of its words and picture; nil for a
    /// button made for its words.
    /// Design: docs/design/platforms/gtk/controls.md#a-buttons-content
    let contentLayout: GTKSingleChildView?

    /// The controller holding the button's keyboard shortcut, across its whole window; nil until it states one.
    private(set) var shortcuts: OpaquePointer?

    /// The shortcut the button states, which its controller's action asks of before it presses.
    private var stated: KeyboardShortcut?

    /// libadwaita's class for the button's role; nil for none.
    private var roleClass: String?

    /// What the button stands for, as libadwaita draws it: the suggested action, or a destructive one; the way out
    /// has no look of its own.
    func setRole(_ role: ButtonRole?) {
        swapClass(&roleClass, to: role == .primary ? "suggested-action" : role == .destructive ? "destructive-action" : nil)
    }

    /// The keys pressing the button while its window is in front: GTK's own shortcut, global to the window,
    /// activating the button; nil for none.
    /// Design: docs/design/types/keyboard.md#on-each-platform
    func setShortcut(_ shortcut: KeyboardShortcut?) {
        let controller = shortcuts ?? {
            let made = gtk_shortcut_controller_new()!
            gtk_shortcut_controller_set_scope(made, GTK_SHORTCUT_SCOPE_GLOBAL)
            gtk_widget_add_controller(widget, made)
            return made
        }()
        shortcuts = controller
        while g_list_model_get_n_items(controller) > 0, let first = g_list_model_get_item(controller, 0) {
            gtk_shortcut_controller_remove_shortcut(controller, OpaquePointer(first))
            g_object_unref(first)
        }
        stated = shortcut
        guard let shortcut else { return }
        let spelled = GTKShortcuts.spelled(shortcut)
        let presses = gtk_callback_action_new({ _, _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKButtonView)?.shortcutPressed() == true ? 1 : 0 }
        }, UnsafeMutableRawPointer(bitPattern: Int(number)), nil)
        gtk_shortcut_controller_add_shortcut(
            controller, gtk_shortcut_new(gtk_keyval_trigger_new(spelled.keyval, spelled.modifiers), presses))
    }

    /// The button pressed by its shortcut, where it can be - unless the shortcut gives way to typing while a field
    /// is typed into, when the key goes on to the field. Whether it took the key.
    private func shortcutPressed() -> Bool {
        guard gtk_widget_is_sensitive(widget) != 0 else { return false }
        if let stated, KeyboardShortcuts.givesWay(stated, to: GTKShortcuts.typing(in: widget)) { return false }
        return gtk_widget_activate(widget) != 0
    }

    /// The key value and mask of the shortcut the button's controller holds; nil for none - what a test reads.
    var shortcutForTesting: (keyval: guint, modifiers: GdkModifierType)? {
        guard let shortcut = heldShortcut, let trigger = gtk_shortcut_get_trigger(shortcut) else { return nil }
        return (gtk_keyval_trigger_get_keyval(trigger), gtk_keyval_trigger_get_modifiers(trigger))
    }

    /// Runs the action of the shortcut the button's controller holds, as the controller runs it for its key.
    func runShortcutForTesting() {
        guard let shortcut = heldShortcut else { return }
        _ = gtk_shortcut_action_activate(gtk_shortcut_get_action(shortcut), GTK_SHORTCUT_ACTION_EXCLUSIVE, widget, nil)
    }

    private var heldShortcut: OpaquePointer? {
        guard let shortcuts, g_list_model_get_n_items(shortcuts) > 0, let first = g_list_model_get_item(shortcuts, 0)
        else { return nil }
        g_object_unref(first)
        return OpaquePointer(first)
    }

    /// How the caption's words look.
    private(set) var look = TextLook()

    /// The style sheet's class drawing the button's box.
    private var boxClass: String?

    /// The caption's words, and how they break; nil for GTK's own, one line.
    private var words = ""
    private var lineBreak: LineBreak?

    /// The picture beside the caption or in its place, where it stands, how far from the words, and how it fills its
    /// room; nil for none.
    private(set) var picture: GTKImageView?
    private var side = IconSide.start
    private var spacing: Double?

    /// What the button shows: its caption's label, its picture, or the two in a box - asked of the widget its
    /// opening made.
    var child: GTKWidget? {
        switch opening {
        case .none, .longPress: gtk_button_get_child(widget.of(GtkButton.self))
        case .click: gtk_menu_button_get_child(widget.opaque)
        case .arrow: adw_split_button_get_child(widget.opaque)
        }
    }

    private func setChild(_ child: GTKWidget?) {
        if let box = pictureAndCaption, box != child {
            // A pointer over the box can keep it alive after the button replaces it.
            while let part = gtk_widget_get_first_child(box) { gtk_box_remove(box.of(GtkBox.self), part) }
            pictureAndCaption = nil
        }
        switch opening {
        case .none, .longPress: gtk_button_set_child(widget.of(GtkButton.self), child)
        case .click: gtk_menu_button_set_child(widget.opaque, child)
        case .arrow: adw_split_button_set_child(widget.opaque, child)
        }
        // GTK names a button by the label it makes for words alone, and keeps naming it by that label once it goes:
        // a child of the host's names it by its words, or by the element's.
        // Design: docs/design/platforms/gtk/controls.md#a-buttons-picture
        gtk_accessible_reset_relation(widget.opaque, GTK_ACCESSIBLE_RELATION_LABELLED_BY)
    }

    /// Words alone: the caption's view as the button's child - and on a plain button the look GTK gives the label it
    /// makes itself (`text-button`), which a child of the host's takes by hand.
    private func setLabel(_ text: String) {
        let caption = captionView(showing: text)
        guard child != caption.widget else { return }
        setChild(caption.widget)
        if opening == .none || opening == .longPress { gtk_widget_add_css_class(widget, "text-button") }
    }

    /// The view the caption's words stand in, in the button's middle - wrapped or cut as the button says - its
    /// words' frame given in the button's box. Design: docs/design/platforms/gtk/controls.md#words
    private(set) var caption: GTKTextualView?

    private func captionView(showing text: String) -> GTKTextualView {
        let view = caption ?? GTKTextualView()
        if caption == nil {
            view.framedIn = widget
            view.setAlignment(horizontal: .center)
            view.setAlignment(vertical: .center)
            caption = view
        }
        if view.text != text { view.setText(text) }
        return view
    }

    /// The menu a button holding one opens, its actions on the button.
    private(set) var menu: GTKMenu?

    /// Gives a button holding a menu `menu`, where it stands otherwise than the one it shows.
    func setMenu(_ menu: GTKMenu) {
        if opening == .none || self.menu.map(menu.stands(like:)) == true { return }
        self.menu = menu
        switch opening {
        case .click: gtk_menu_button_set_menu_model(widget.opaque, g_menu_model(menu.model))
        case .arrow: adw_split_button_set_menu_model(widget.opaque, g_menu_model(menu.model))
        case .longPress:
            if let longPressMenu {
                longPressMenu.show(menu)
            } else {
                longPressMenu = GTKContextMenu(menu, on: widget, longPressedByMouse: true)
            }
        case .none: break
        }
        gtk_widget_insert_action_group(widget, menu.group, OpaquePointer(menu.actions))
    }

    /// The menu a long-press button opens, where it is long-pressed or clicked with the secondary button; one let go is
    /// taken off.
    private var longPressMenu: GTKContextMenu? {
        didSet { if longPressMenu !== oldValue { oldValue?.remove() } }
    }

    /// Takes the long press's menu off before the widget goes, as the view takes its context menu off: a bar's button
    /// leaves with no element's farewell.
    isolated deinit {
        longPressMenu?.remove()
    }

    /// Whether a menu button shows the arrow saying its click opens the menu.
    var showsArrow: Bool {
        get { opening == .click && gtk_menu_button_get_always_show_arrow(widget.opaque) != 0 }
        set { if opening == .click { gtk_menu_button_set_always_show_arrow(widget.opaque, newValue ? 1 : 0) } }
    }

    /// The caption's label, alone or beside the picture; nil for a picture alone.
    var captionLabel: OpaquePointer? {
        guard let caption, gtk_widget_get_parent(caption.widget) != nil else { return nil }
        return caption.label.opaque
    }

    /// The box holding the picture and the caption; nil where the button shows one alone.
    private(set) var pictureAndCaption: GTKWidget?

    /// Whether the caption stands beside the picture: out of sight, it names the button to assistive technology
    /// through the host layer's words (`AccessibilityDescription`).
    private var showsWords = true

    /// Whether the button shows its caption beside its picture.
    private var wordsInSight: Bool { !words.isEmpty && showsWords }

    /// The caption, shown at once: while the button's box travels its words stand in the frame the host layer gives
    /// them. Design: docs/design/host/motion.md#words-on-the-way
    func setText(_ text: String) {
        writeCaption(text)
        shownWordsChanged()
    }

    override var wordsFrame: Rect? {
        get { caption?.wordsFrame }
        set { caption?.wordsFrame = newValue }
    }

    /// A caption alone stands in the button's words frame; one beside a picture, or content, stands none.
    override var takesWordsFrame: Bool { picture == nil && contentLayout == nil }

    /// How the button cuts what it holds as it rests; nil while its place stands.
    private var restingOverflow: GtkOverflow?

    /// A caption beside a picture follows the box while its place travels, the box cutting it.
    override func travels(to destination: Rect?) {
        guard picture != nil, let caption else { return }
        caption.followsTravelingBox = destination != nil
        if destination != nil, restingOverflow == nil { restingOverflow = gtk_widget_get_overflow(widget) }
        gtk_widget_set_overflow(widget, destination == nil ? restingOverflow ?? GTK_OVERFLOW_VISIBLE : GTK_OVERFLOW_HIDDEN)
        if destination == nil { restingOverflow = nil }
    }

    /// The caption it shows; nil where it shows none.
    override var shownWords: String? { wordsInSight ? words : nil }

    /// libadwaita names a split's main part by the split itself (`LABELLED_BY`), whose own words name nothing.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    override var namesByItsLabel: Bool { opening == .arrow }

    private func writeCaption(_ text: String) {
        let hadWords = wordsInSight
        words = text
        // A button holding content stands it in place of its words, which the host layer names it by.
        guard contentLayout == nil else { return }
        guard picture != nil else {
            setLabel(text)
            return writeWords()
        }
        if hadWords != wordsInSight { return compose() }
        _ = captionView(showing: text)
    }

    /// Changes how the caption's words look.
    func setLook(_ change: (inout TextLook) -> Void) {
        change(&look)
        writeWords()
    }

    /// How a caption too long for the button breaks; nil for GTK's own, one line.
    func setLineBreak(_ lineBreak: LineBreak?) {
        self.lineBreak = lineBreak
        writeWords()
    }

    /// The picture `source` names beside the caption - before it, after it, above or below it, `spacing` apart,
    /// libadwaita's 6 where it is nil - or in its place where there are no words, filling the room as `aspect`
    /// says; none shows the caption alone.
    func setPicture(
        _ source: HostPicture?, side: IconSide, spacing: Double?, size: Double? = nil, aspect: ContentMode,
        showsWords: Bool = true
    ) {
        let hadWords = wordsInSight
        self.showsWords = showsWords
        guard let source else {
            guard picture != nil else { return }
            picture = nil
            gtk_widget_remove_css_class(widget, "image-button")
            gtk_widget_remove_css_class(widget, "image-text-button")
            setLabel(words)
            return writeWords()
        }
        let rebuild = picture == nil || hadWords != wordsInSight || self.side != side || self.spacing != spacing
        let picture = self.picture ?? GTKImageView()
        self.picture = picture
        picture.apply(picture: source, aspect: aspect)
        // A written size stands the picture in its square, in the button's middle, rather than filling the button.
        picture.box = PictureArithmetic.iconRoom(size)
        let align = picture.box == nil ? GTK_ALIGN_FILL : GTK_ALIGN_CENTER
        gtk_widget_set_halign(picture.widget, align)
        gtk_widget_set_valign(picture.widget, align)
        (self.side, self.spacing) = (side, spacing)
        if rebuild { compose() } else { writeWords() }
    }

    /// Stands the picture alone, or with the caption in a box of their own in the button's middle, however wide it is.
    private func compose() {
        guard let picture else { return }
        setChild(nil)
        let alone = !wordsInSight
        gtk_widget_remove_css_class(widget, "text-button")
        gtk_widget_remove_css_class(widget, alone ? "image-text-button" : "image-button")
        gtk_widget_add_css_class(widget, alone ? "image-button" : "image-text-button")
        guard !alone else {
            setChild(picture.widget)
            return writeWords()
        }

        let across = side.isBeside
        let gap = spacing.flatMap { GeometryArithmetic.pixels($0) } ?? 6
        let box = gtk_box_new(across ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, gap)!
        gtk_widget_set_direction(box, gtk_widget_get_direction(widget))
        gtk_widget_set_halign(box, GTK_ALIGN_CENTER)
        let label = captionView(showing: words).widget
        let first = side.isFirst
        for part in first ? [picture.widget, label] : [label, picture.widget] {
            gtk_box_append(box.of(GtkBox.self), part)
        }
        setChild(box)
        pictureAndCaption = box
        writeWords()
    }

    /// Writes the look and the break on the label the button shows its caption in, and its color on the icon.
    private func writeWords() {
        picture?.wordsColor = look.color.flatMap(GTKBrush.rgba)
        guard let label = captionLabel else { return }
        let list = pango_attr_list_new()!
        look.insert(into: list)
        gtk_label_set_attributes(label, list)
        pango_attr_list_unref(list)
        GTKTextualView.setLines(of: label, breaking: lineBreak ?? .noWrap, maximum: nil)
    }

    /// The button's box - its fill, its outline's color and width, and its shape (`GTKButtonBox`).
    func setBox(fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        let drawn = GTKButtonBox.style(fill: fill, stroke: stroke, lineWidth: lineWidth, shape: shape)
        guard drawn != boxClass else { return }
        if let boxClass { gtk_widget_remove_css_class(widget, boxClass) }
        if let drawn { gtk_widget_add_css_class(widget, drawn) }
        boxClass = drawn
    }

    /// A picture in place of the caption, `size` logical pixels across - or before it, where `showsCaption` - the
    /// caption the button's name to assistive technology, and its tooltip while it is not shown. Whether there was
    /// such a picture.
    @discardableResult
    func setIcon(_ picture: HostPicture, size: Int32, caption: String, showsCaption: Bool = false) -> Bool {
        guard let image = GTKPictures.icon(picture, size: size) else { return false }
        if showsCaption {
            let content = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6)!
            gtk_box_append(content.of(GtkBox.self), image)
            gtk_box_append(content.of(GtkBox.self), gtk_label_new(caption))
            setChild(content)
            gtk_widget_add_css_class(widget, "image-text-button")
        } else {
            setChild(image)
            gtk_widget_add_css_class(widget, "image-button")
            gtk_widget_set_tooltip_text(widget, caption)
        }

        var property = GTK_ACCESSIBLE_PROPERTY_LABEL
        var name = GValue()
        g_value_init(&name, g_type_from_name("gchararray"))
        g_value_set_string(&name, caption)
        gtk_accessible_update_property_value(widget.opaque, 1, &property, &name)
        g_value_unset(&name)
        return true
    }

    /// The caption the button shows now, read back from GTK.
    var text: String {
        captionLabel.flatMap { gtk_label_get_text($0) }.map { String(cString: $0) } ?? ""
    }

    /// The picture and the caption stand in the button's direction too.
    override func setDirection(_ direction: GtkTextDirection) {
        super.setDirection(direction)
        if let child { gtk_widget_set_direction(child, direction) }
    }

    override func clicked() {
        onClicked?()
    }

    override func detach() {
        // The long press's menu first, as the view's context menu is: the view lets go of every popover it still
        // holds, the long press's menu among them, and a popover let go of twice is a widget gone.
        longPressMenu = nil
        super.detach()
        (onClicked, onPressed, onReleased) = (nil, nil, nil)
    }
}
