// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// What assistive technology meets of the view, in GTK's accessible terms.
extension GTKView {
    /// Puts the element's words on the widget: its label and its hint - its own where nil - its role, and its level
    /// as a heading - re-seated in its panel where GTK fixed its role, unless `reseating` is false: a view kept as it
    /// leaves stays where it stands.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    func setAccessibility(_ description: AccessibilityDescription, reseating: Bool = true) {
        accessibility = description
        let accessible = presentedControl.opaque
        // GTK names a view by its own words only in its own role: a heading - and a split, which names its main part -
        // says them as its label.
        let label = description.label ?? (description.headingLevel > 0 || namesByItsLabel ? shownWords : nil)
        for (property, text) in [(GTK_ACCESSIBLE_PROPERTY_LABEL, label),
                                 (GTK_ACCESSIBLE_PROPERTY_DESCRIPTION, description.hint)] {
            guard let text else {
                gtk_accessible_reset_property(accessible, property)
                continue
            }
            var value = GValue()
            g_value_init(&value, g_type_from_name("gchararray"))
            g_value_set_string(&value, text)
            var properties = [property]
            gtk_accessible_update_property_value(accessible, 1, &properties, &value)
            g_value_unset(&value)
        }
        (self as? GTKSwitchView)?.authoredLabel = description.label

        let role = presentRole(of: description, reseating: reseating)
        guard description.headingLevel > 0, role == GTK_ACCESSIBLE_ROLE_HEADING else { return }
        var level = GValue()
        g_value_init(&level, g_type_from_name("gint"))
        g_value_set_int(&level, description.headingLevel)
        var properties = [GTK_ACCESSIBLE_PROPERTY_LEVEL]
        gtk_accessible_update_property_value(accessible, 1, &properties, &level)
        g_value_unset(&level)
    }

    /// Names a heading - or a split, whether its element said anything of it or not - again by the words it shows,
    /// where the element gives it no label of its own.
    func shownWordsChanged() {
        let nothingSaid = AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: nil)
        guard let said = accessibility ?? (namesByItsLabel ? nothingSaid : nil), said.label == nil,
              said.headingLevel > 0 || namesByItsLabel else { return }
        setAccessibility(said)
    }

    /// Presents the widget assistive technology meets in the role the element asks - none where it is left out, a
    /// heading, else its class's own - written while the widget stands out of its window, as GTK allows: as it is made,
    /// or re-seated by its panel; the role it stands in.
    /// GTK's hidden state is whether a widget is mapped, so the role alone leaves an element out.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    private func presentRole(of description: AccessibilityDescription, reseating: Bool) -> GtkAccessibleRole {
        let met = presentedControl
        let standing = gtk_accessible_get_accessible_role(met.opaque)
        let ownClass = met.of(GTypeInstance.self).pointee.g_class
            .map { UnsafeMutableRawPointer($0).assumingMemoryBound(to: GtkWidgetClass.self) }
        // A class saying no role of its own (WIDGET, which GTK takes from no one) stands as GTK shows it: GENERIC.
        let own = gtk_widget_class_get_accessible_role(ownClass)
        let wanted = switch description.presence {
        case .hidden?, .hiddenWithContents?: GTK_ACCESSIBLE_ROLE_NONE
        default: description.headingLevel > 0 ? GTK_ACCESSIBLE_ROLE_HEADING
            : own == GTK_ACCESSIBLE_ROLE_WIDGET ? GTK_ACCESSIBLE_ROLE_GENERIC : own
        }
        guard wanted != standing else { return standing }
        guard gtk_widget_get_root(met) != nil else {
            Self.present(met, as: wanted)
            return wanted
        }
        // GTK fixes the role of a widget assistive technology met; one its panel takes out and puts back takes one.
        return reseating && reseat { Self.present(met, as: wanted) } ? wanted : standing
    }

    /// Takes the view out of the StateUI panel holding it and puts it back in its place, `between` done while it is
    /// out of its window; false where no panel holds it - its parent owns it.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    private func reseat(_ between: () -> Void) -> Bool {
        guard let parent = gtk_widget_get_parent(widget), GTKPanel.holds(parent) else {
            Self.keptRole(under: gtk_widget_get_parent(widget))
            return false
        }
        let before = gtk_widget_get_prev_sibling(widget)
        // A focus taken out of its window goes to an ancestor after the next painted frame; given back, it stays.
        let root = gtk_widget_get_root(widget)
        let focus = root.flatMap { gtk_root_get_focus($0) }.flatMap { held in
            held == widget || gtk_widget_is_ancestor(held, widget) != 0 ? held : nil
        }
        g_object_ref(UnsafeMutableRawPointer(widget.opaque))
        defer { g_object_unref(UnsafeMutableRawPointer(widget.opaque)) }
        gtk_widget_unparent(widget)
        between()
        gtk_widget_insert_after(widget, parent, before)
        wasInserted()
        if let root, let focus { gtk_root_set_focus(root, focus) }
        return true
    }

    /// The kinds of parent a role kept was said of, each once.
    private static var keptUnder: Set<String> = []

    /// Says once for each kind of parent that a view it holds keeps its role: no StateUI panel can take it out.
    private static func keptRole(under parent: GTKWidget?) {
        let kind = parent.map { String(cString: g_type_name_from_instance($0.of(GTypeInstance.self))) } ?? "no parent"
        guard keptUnder.insert(kind).inserted else { return }
        GTKRuntime.log.note("A view \(kind) holds keeps its role: a presence or a heading said once it is shown "
            + "reaches assistive technology only as the view is made again.")
    }

    /// Presents `widget` in `role`, which only a widget assistive technology has not met yet takes.
    static func present(_ widget: GTKWidget, as role: GtkAccessibleRole) {
        var value = GValue()
        g_value_init(&value, gtk_accessible_role_get_type())
        g_value_set_enum(&value, Int32(role.rawValue))
        g_object_set_property(widget.of(GObject.self), "accessible-role", &value)
        g_value_unset(&value)
    }
}
