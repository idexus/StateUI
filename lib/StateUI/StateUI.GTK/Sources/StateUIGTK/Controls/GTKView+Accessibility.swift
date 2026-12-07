// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// What assistive technology meets of the view, in GTK's accessible terms.
extension GTKView {
    /// Puts the element's words on the widget: its label and its hint - its own where nil - its role, and its level
    /// as a heading.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    func setAccessibility(_ description: AccessibilityDescription) {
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

        let role = presentRole(of: description)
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
    /// heading, else its class's own - while assistive technology has not met it, as GTK allows; the role it stands in.
    /// GTK's hidden state is whether a widget is mapped, so the role alone leaves an element out.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    private func presentRole(of description: AccessibilityDescription) -> GtkAccessibleRole {
        let met = presentedControl
        let standing = gtk_accessible_get_accessible_role(met.opaque)
        let ownClass = met.of(GTypeInstance.self).pointee.g_class
            .map { UnsafeMutableRawPointer($0).assumingMemoryBound(to: GtkWidgetClass.self) }
        let wanted = switch description.presence {
        case .hidden?, .hiddenWithContents?: GTK_ACCESSIBLE_ROLE_NONE
        default: description.headingLevel > 0 ? GTK_ACCESSIBLE_ROLE_HEADING
            : gtk_widget_class_get_accessible_role(ownClass)
        }
        guard wanted != standing, gtk_widget_get_root(met) == nil else { return standing }
        Self.present(met, as: wanted)
        return wanted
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
