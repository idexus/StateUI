// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// What a button, a tab or a row shows of a choice: its words, its picture as an icon on its side of them, or the one of
/// them that shows - a picture alone named by the words out of sight.
/// Design: docs/design/platforms/gtk/controls.md#a-choices-picture
@MainActor
enum GTKChoiceFace {
    /// An icon beside words, as GNOME draws one.
    static let iconSize: Int32 = 16

    /// The widget showing `choice`; `asRead`, its words after its picture, whatever shows of it: a list's row is read.
    static func make(_ choice: ShownChoice, asRead: Bool = false) -> GTKWidget {
        let icon = choice.picture.flatMap { GTKPictures.icon($0, size: iconSize) }
        let words = asRead ? choice.words : choice.words(beside: icon != nil)
        guard let icon else { return gtk_label_new(words)! }
        guard !words.isEmpty else {
            gtk_widget_set_tooltip_text(icon, choice.words)
            name(icon, choice.words)
            return icon
        }
        let side = asRead ? IconSide.start : choice.side()
        let label = gtk_label_new(words)!
        let face = gtk_box_new(side.isBeside ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, side.isBeside ? 6 : 2)!
        for part in side.isFirst ? [icon, label] : [label, icon] { gtk_box_append(face.of(GtkBox.self), part) }
        return face
    }

    /// The class GTK's theme pads a button showing `choice` by; nil for words alone, which GTK's own button pads.
    static func buttonClass(_ choice: ShownChoice) -> String? {
        choice.picture.map { _ in choice.showsWords ? "image-text-button" : "image-button" }
    }

    private static func name(_ widget: GTKWidget, _ words: String) {
        var property = GTK_ACCESSIBLE_PROPERTY_LABEL
        var value = GValue()
        g_value_init(&value, g_type_from_name("gchararray"))
        g_value_set_string(&value, words)
        gtk_accessible_update_property_value(widget.opaque, 1, &property, &value)
        g_value_unset(&value)
    }
}
