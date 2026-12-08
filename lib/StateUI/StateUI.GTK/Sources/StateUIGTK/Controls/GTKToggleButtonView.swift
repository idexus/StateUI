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
        super.init(button, control: button, turning: "active")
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

    override func showWords() {
        gtk_button_set_label(widget.of(GtkButton.self), wordsShown ? words : "")
    }

    /// Its words, its label where they stand in sight.
    override func setCaption(_ text: String, look: TextLook) {
        words = text
        showWords()
    }
}
