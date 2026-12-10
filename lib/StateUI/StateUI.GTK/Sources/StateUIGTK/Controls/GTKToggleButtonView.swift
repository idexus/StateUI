// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A button that stays pressed while it is on - a toggle's form on a toolbar: GNOME's own toggle button, its words
/// its label, the picture of its state beside them or in their place, standing in a button's box.
/// Design: docs/design/platforms/gtk/controls.md#on-or-off
@MainActor
final class GTKToggleButtonView: GTKToggleView {
    /// A toggle's button; `holdsContent` makes it for the views it stands in place of its words and picture.
    init(holdsContent: Bool = false) {
        let button = gtk_toggle_button_new()!
        super.init(button, form: .button, control: button, turning: "active", holdsContent: holdsContent)
        if let contentLayout { gtk_button_set_child(button.of(GtkButton.self), contentLayout.widget) }
    }

    override var isOn: Bool { gtk_toggle_button_get_active(widget.of(GtkToggleButton.self)) != 0 }

    /// The button while it stands pressed.
    override var accent: String? { ":checked" }

    /// The words the button shows now, read back from GTK.
    var text: String {
        Self.label(under: widget).flatMap { gtk_label_get_text($0.opaque) }.map { String(cString: $0) } ?? ""
    }

    /// How its words look.
    private(set) var look = TextLook()

    /// The picture it shows now, as the tree named it.
    private(set) var picture: HostPicture?

    /// Whether its words show now.
    private var wordsInSight = true

    /// The picture as it stands, and the box holding it beside the words; nil where it shows none, or no words.
    private(set) var pictureWidget: GTKWidget?
    private(set) var pictureAndWords: GTKWidget?

    /// Where its picture stands of its words, the room between them and the square it fills, in logical pixels -
    /// libadwaita's gap and icon size for nil.
    private var placement: (side: IconSide, spacing: Double?, size: Double?) = (.start, nil, nil)

    /// Where its picture stands, the room beside it and the square it fills.
    func setPlacement(side: IconSide, spacing: Double?, size: Double?) {
        guard placement != (side, spacing, size) else { return }
        placement = (side, spacing, size)
        showWords()
    }

    /// Its box - its fill, outline and shape (`GTKButtonBox`) - and the face it stands in: GNOME's own, its tint
    /// while on, where the tree paints none; the tree's alone else, on and off.
    private var box: (fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) =
        (nil, nil, nil, nil)
    private var boxClass: String?
    private var buttonFace = ButtonFace(background: nil, stroke: nil)
    private var tintGiven: MemberValue?

    /// Its fill: its box is drawn again with it.
    override func setBackground(_ value: MemberValue?) {
        box.fill = value
        drawBox()
    }

    /// Its outline and the shape its box follows.
    func setOutline(stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        (box.stroke, box.lineWidth, box.shape) = (stroke, lineWidth, shape)
        drawBox()
    }

    /// Its tint, worn while on on GNOME's own face alone.
    override func setTint(_ tint: MemberValue?) {
        tintGiven = tint
        super.setTint(buttonFace.wearsAccentWhileOn ? tint : nil)
    }

    private func drawBox() {
        let face = ButtonFace(background: box.fill, stroke: box.stroke)
        swapClass(&boxClass, to: GTKButtonBox.style(
            fill: box.fill, stroke: box.stroke, lineWidth: box.lineWidth, shape: box.shape))
        guard face != buttonFace else { return }
        buttonFace = face
        super.setTint(face.wearsAccentWhileOn ? tintGiven : nil)
    }

    /// The words it shows; nil where they are out of sight.
    override var shownWords: String? { wordsInSight && !words.isEmpty ? words : nil }

    /// GTK names a toggle button by no words in a box of its content: beside a picture, its words name it.
    /// Design: docs/design/platforms/gtk/controls.md#a-buttons-picture
    override var namesByItsLabel: Bool { picture != nil }

    override func setOn(_ on: Bool) {
        gtk_toggle_button_set_active(widget.of(GtkToggleButton.self), on ? 1 : 0)
        showWords()
    }

    /// Its words and the picture of the state it stands in, as its face says: a picture beside the words in a box of
    /// their own, or alone in their place - its words then its tooltip - libadwaita's image buttons both.
    override func showWords() {
        // Holding content it shows that as its child, in place of its words and picture, which name it still.
        guard contentLayout == nil else { return }
        var face = face
        face.hasText = !words.isEmpty
        let shown = face.shown(isOn: isOn)
        let button = widget.of(GtkButton.self)
        let size = PictureArithmetic.iconRoom(placement.size).map { Int32($0.width.rounded()) } ?? 16
        let image = shown.picture.flatMap { GTKPictures.icon($0, size: size) }
        picture = image == nil ? nil : shown.picture
        (pictureWidget, pictureAndWords) = (image, nil)
        gtk_widget_remove_css_class(widget, "image-button")
        gtk_widget_remove_css_class(widget, "image-text-button")
        if let image, shown.text {
            let across = placement.side == .start || placement.side == .end
            let gap = placement.spacing.flatMap { GeometryArithmetic.pixels($0) } ?? 6
            let content = gtk_box_new(across ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, gap)!
            gtk_widget_set_halign(content, GTK_ALIGN_CENTER)
            let label = gtk_label_new(words)!
            let first = placement.side == .start || placement.side == .top
            for part in first ? [image, label] : [label, image] { gtk_box_append(content.of(GtkBox.self), part) }
            gtk_button_set_child(button, content)
            pictureAndWords = content
            gtk_widget_add_css_class(widget, "image-text-button")
        } else if let image {
            // Alone in the button's middle, as large as its square: GTK lays it out no wider than it draws.
            gtk_widget_set_halign(image, GTK_ALIGN_CENTER)
            gtk_widget_set_valign(image, GTK_ALIGN_CENTER)
            gtk_button_set_child(button, image)
            gtk_widget_add_css_class(widget, "image-button")
        } else {
            gtk_button_set_label(button, shown.text ? words : "")
        }
        // GTK names a button by the label it makes for words alone, and keeps naming it by that label once it goes: a
        // child of the host's names it by its words, or by the element's.
        // Design: docs/design/platforms/gtk/controls.md#a-buttons-picture
        if image != nil { gtk_accessible_reset_relation(widget.opaque, GTK_ACCESSIBLE_RELATION_LABELLED_BY) }
        gtk_widget_set_tooltip_text(widget, shown.text || words.isEmpty ? nil : words)
        wordsInSight = shown.text
        shownWordsChanged()
        guard let label = Self.label(under: widget) else { return }
        let list = pango_attr_list_new()!
        look.insert(into: list)
        gtk_label_set_attributes(label.opaque, list)
        pango_attr_list_unref(list)
    }

    /// The first label under `widget`, depth first.
    private static func label(under widget: GTKWidget) -> GTKWidget? {
        var child = gtk_widget_get_first_child(widget)
        while let each = child {
            if g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_label_get_type()) != 0 { return each }
            if let found = label(under: each) { return found }
            child = gtk_widget_get_next_sibling(each)
        }
        return nil
    }

    /// Its words, its label where they stand in sight, and how they look; its picture, a symbolic icon drawn in the
    /// color around it, stands in their color.
    override func setCaption(_ text: String, look: TextLook) {
        self.look = look
        words = text
        // Holding content it takes no color for its words: GTK hands a widget's color down to what stands in it.
        let color = contentLayout == nil ? look.color.flatMap(GTKBrush.rgba) : nil
        swapClass(&wordsClass, to: color.map { GTKStyleSheet.tint($0, on: nil) })
        showWords()
    }

    /// The class standing its words and picture in the color written for them; nil for the theme's.
    private var wordsClass: String?
}
