// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A toggle as a check box: a `GtkCheckButton`, its words beside its box.
/// Design: docs/design/platforms/gtk/controls.md#on-or-off
@MainActor
final class GTKCheckBoxView: GTKToggleView {
    /// How the words look.
    private(set) var look = TextLook()

    /// A check box; `holdsContent` makes it for the views it stands in place of its words - its child, a click on
    /// which is its own.
    init(holdsContent: Bool = false) {
        let button = gtk_check_button_new()!
        super.init(button, form: .checkbox, control: button, turning: "active", holdsContent: holdsContent)
        if let contentLayout { gtk_check_button_set_child(button.of(GtkCheckButton.self), contentLayout.widget) }
    }

    override var isOn: Bool { gtk_check_button_get_active(widget.of(GtkCheckButton.self)) != 0 }

    override func showWords() {
        setCaption(words, look: look)
    }

    /// The box while it is ticked.
    override var accent: String? { " > check:checked" }

    override func setOn(_ on: Bool) {
        gtk_check_button_set_active(widget.of(GtkCheckButton.self), on ? 1 : 0)
    }

    /// The words the button shows now, read back from GTK.
    var text: String {
        gtk_check_button_get_label(widget.of(GtkCheckButton.self)).map { String(cString: $0) } ?? ""
    }

    /// The words beside the box, and how they look; empty words, or words out of sight, show none.
    override func setCaption(_ text: String, look: TextLook) {
        self.look = look
        words = text
        // Holding content it shows that as its child, in place of its words, which name it still.
        guard contentLayout == nil else { return }
        gtk_check_button_set_label(widget.of(GtkCheckButton.self), text.isEmpty || !wordsShown ? nil : text)
        var child = gtk_widget_get_first_child(widget)
        while let each = child, g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_label_get_type()) == 0 {
            child = gtk_widget_get_next_sibling(each)
        }
        guard let label = child else { return }
        // Words wider than their room stand on more lines, as beside a switch.
        gtk_label_set_wrap(label.opaque, 1)
        let list = pango_attr_list_new()!
        look.insert(into: list)
        gtk_label_set_attributes(label.opaque, list)
        pango_attr_list_unref(list)
    }
}
