// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A button that stays pressed while it is on - a toggle's form on a toolbar: GNOME's own toggle button, its words
/// its label.
/// Design: docs/design/platforms/gtk/controls.md#on-or-off
@MainActor
final class GTKToggleButtonView: GTKToggleView {
    init() {
        let button = gtk_toggle_button_new()!
        super.init(button, form: .button, control: button, turning: "active")
    }

    override var isOn: Bool { gtk_toggle_button_get_active(widget.of(GtkToggleButton.self)) != 0 }

    /// The button while it stands pressed.
    override var accent: String? { ":checked" }

    override func setOn(_ on: Bool) {
        gtk_toggle_button_set_active(widget.of(GtkToggleButton.self), on ? 1 : 0)
    }

    /// The words the button shows now, read back from GTK.
    var text: String {
        gtk_button_get_label(widget.of(GtkButton.self)).map { String(cString: $0) } ?? ""
    }

    /// How its words look.
    private(set) var look = TextLook()

    override func showWords() {
        gtk_button_set_label(widget.of(GtkButton.self), wordsShown ? words : "")
        var child = gtk_widget_get_first_child(widget)
        while let each = child, g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_label_get_type()) == 0 {
            child = gtk_widget_get_next_sibling(each)
        }
        guard let label = child else { return }
        let list = pango_attr_list_new()!
        look.insert(into: list)
        gtk_label_set_attributes(label.opaque, list)
        pango_attr_list_unref(list)
    }

    /// Its words, its label where they stand in sight, and how they look.
    override func setCaption(_ text: String, look: TextLook) {
        self.look = look
        words = text
        showWords()
    }
}
