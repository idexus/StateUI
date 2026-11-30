// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK

/// The divider's panel exposes the same adjustable separator role as GtkPaned.
enum GTKSplitDividerType {
    static let type: GType = {
        let type = g_type_register_static_simple(
            GTKPanel.type, "StateUISplitDivider", guint(MemoryLayout<GtkWidgetClass>.size),
            { cls, _ in
                gtk_widget_class_set_accessible_role(cls!.assumingMemoryBound(to: GtkWidgetClass.self), GTK_ACCESSIBLE_ROLE_SEPARATOR)
            }, guint(MemoryLayout<GtkWidget>.size), nil, GTypeFlags(rawValue: 0))
        var range = GInterfaceInfo()
        range.interface_init = { interface, _ in
            interface!.assumingMemoryBound(to: GtkAccessibleRangeInterface.self).pointee.set_current_value = { accessible, value in
                guard let accessible else { return 0 }
                let widget = UnsafeMutableRawPointer(accessible).assumingMemoryBound(to: GtkWidget.self)
                let number = GTKPanel.number(of: widget)
                return MainActor.assumeIsolated {
                    (GTKView.find(number) as? GTKSplitDividerView)?.adjust(to: value) == true ? 1 : 0
                }
            }
        }
        g_type_add_interface_static(type, gtk_accessible_range_get_type(), &range)
        return type
    }()
}
