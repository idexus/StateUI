// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK

/// The panel a picture is drawn in, met by assistive technology as an image, as GtkPicture is.
/// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
enum GTKImagePanelType {
    static let type: GType = g_type_register_static_simple(
        GTKPanel.type, "StateUIImagePanel", guint(MemoryLayout<GtkWidgetClass>.size),
        { cls, _ in
            gtk_widget_class_set_accessible_role(cls!.assumingMemoryBound(to: GtkWidgetClass.self), GTK_ACCESSIBLE_ROLE_IMG)
        }, guint(MemoryLayout<GtkWidget>.size), nil, GTypeFlags(rawValue: 0))
}
