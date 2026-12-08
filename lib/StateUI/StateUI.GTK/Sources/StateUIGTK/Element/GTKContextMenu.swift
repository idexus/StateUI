// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A view's context menu: GTK's `GtkPopoverMenu` on the view's widget, its items the menu's actions, opened where
/// the user clicks with the secondary button or holds a finger.
/// Design: docs/design/platforms/gtk/pages.md#menus
@MainActor
final class GTKContextMenu {
    /// The menu the popover shows now.
    private(set) var menu: GTKMenu

    /// The popover, a child of the view's widget.
    let popover: GTKWidget

    private let widget: GTKWidget
    private let number: Int64
    private var controllers: [OpaquePointer] = []
    private static let shown = NumberedTable<GTKContextMenu>()

    /// How many menus stand on widgets now - what a test counts to see every one let go.
    static var shownCount: Int { shown.count }

    /// Whether a mouse's long press opens it too - a page's button's context menu, a bar's held menu.
    let longPressedByMouse: Bool

    /// `menu` on `widget`, which it opens over - on a long press of a mouse too where `longPressedByMouse`, a
    /// long-press button's menu.
    init(_ menu: GTKMenu, on widget: GTKWidget, longPressedByMouse: Bool = false) {
        self.menu = menu
        self.longPressedByMouse = longPressedByMouse
        self.widget = widget
        number = Self.shown.reserve()
        popover = gtk_popover_menu_new_from_model(g_menu_model(menu.model))!
        gtk_widget_set_parent(popover, widget)
        gtk_popover_set_has_arrow(popover.of(GtkPopover.self), 0)
        gtk_widget_set_halign(popover, GTK_ALIGN_START)
        gtk_widget_insert_action_group(widget, menu.group, OpaquePointer(menu.actions))
        Self.shown.hold(self, as: number)
        listen(longPressedByMouse: longPressedByMouse)
    }

    /// Shows `menu` in place of the one shown.
    func show(_ menu: GTKMenu) {
        self.menu = menu
        gtk_popover_menu_set_menu_model(popover.opaque, g_menu_model(menu.model))
        gtk_widget_insert_action_group(widget, menu.group, OpaquePointer(menu.actions))
    }

    /// Opens the menu at `x`, `y` in the widget.
    func open(atX x: Double, y: Double) {
        var place = GdkRectangle(x: Int32(x), y: Int32(y), width: 1, height: 1)
        gtk_popover_set_pointing_to(popover.of(GtkPopover.self), &place)
        gtk_popover_popup(popover.of(GtkPopover.self))
        gtk_popover_present(popover.of(GtkPopover.self))
    }

    /// The keys opening the menu while its view holds the keyboard, as GTK spells them; empty where none do.
    var keys: String {
        guard let keys = controllers.first(where: { g_type_check_instance_is_a(UnsafeMutablePointer<GTypeInstance>($0),
                  gtk_shortcut_controller_get_type()) != 0 }),
              let shortcut = g_list_model_get_item(keys, 0) else { return "" }
        defer { g_object_unref(shortcut) }
        guard let spelled = gtk_shortcut_trigger_to_string(gtk_shortcut_get_trigger(OpaquePointer(shortcut))) else { return "" }
        defer { g_free(spelled) }
        return String(cString: spelled)
    }

    /// Opens the menu as its keys do: over the middle of its view.
    func openFromKeys() {
        open(atX: Double(gtk_widget_get_width(widget)) / 2, y: Double(gtk_widget_get_height(widget)) / 2)
    }

    /// Takes the menu off the widget: its popover, its actions and what opened it.
    func remove() {
        for controller in controllers { GTKControllers.takeOff(controller, from: widget) }
        controllers = []
        gtk_widget_insert_action_group(widget, menu.group, nil)
        gtk_widget_unparent(popover)
        Self.shown.release(number)
    }

    /// The secondary button's click and a finger's long press - a mouse's too, where `longPressedByMouse` - open the
    /// menu where they are; a long press claims the press, so the button under it is not clicked. Shift+F10 and the
    /// Menu key open it while the view holds the keyboard, as GNOME opens a focused widget's menu.
    private func listen(longPressedByMouse: Bool) {
        let click = gtk_gesture_click_new()!
        gtk_gesture_single_set_button(click, guint(GDK_BUTTON_SECONDARY))
        connectSignal(UnsafeMutableRawPointer(click), "pressed", number: number) { _, _, x, y, data in
            MainActor.assumeIsolated { GTKContextMenu.shown.find(viewNumber(data))?.open(atX: x, y: y) }
        }
        let longPress = gtk_gesture_long_press_new()!
        gtk_gesture_single_set_touch_only(longPress, longPressedByMouse ? 0 : 1)
        connectSignal(UnsafeMutableRawPointer(longPress), "pressed", number: number) { gesture, x, y, data in
            _ = gtk_gesture_set_state(OpaquePointer(gesture), GTK_EVENT_SEQUENCE_CLAIMED)
            MainActor.assumeIsolated { GTKContextMenu.shown.find(viewNumber(data))?.open(atX: x, y: y) }
        }
        let keys = gtk_shortcut_controller_new()!
        let opens = gtk_callback_action_new({ _, _, data in
            MainActor.assumeIsolated { GTKContextMenu.shown.find(viewNumber(data))?.openFromKeys() }
            return 1
        }, UnsafeMutableRawPointer(bitPattern: Int(number)), nil)
        let pressed = gtk_alternative_trigger_new(
            gtk_keyval_trigger_new(guint(GDK_KEY_F10), GDK_SHIFT_MASK), gtk_keyval_trigger_new(guint(GDK_KEY_Menu), GdkModifierType(0)))
        gtk_shortcut_controller_add_shortcut(keys, gtk_shortcut_new(pressed, opens))
        for controller in [click, longPress, keys] {
            gtk_widget_add_controller(widget, controller)
            controllers.append(controller)
        }
    }
}
