// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What a picker and a bar of tabs show of their choices, read off GTK's widgets.
extension GTKDriver {
    /// The words and the picture's file each option of `picker` shows: a drop-down's as its button shows it, chosen in turn,
    /// and any other form's as they stand.
    static func faces(of picker: any GTKChoosing) -> [(words: String, picture: String?, side: IconSide)] {
        switch picker {
        case let menu as GTKPickerView:
            let selected = gtk_drop_down_get_selected(menu.widget.opaque)
            return ProgramWrite.perform {
                defer { gtk_drop_down_set_selected(menu.widget.opaque, selected) }
                return menu.options.indices.map { place in
                    gtk_drop_down_set_selected(menu.widget.opaque, guint(place))
                    // Its button first, then the popover holding the list, whose rows are read by another rule.
                    return gtk_widget_get_first_child(menu.widget).map(face) ?? ("", nil, .automatic)
                }
            }
        case let bar as GTKTabBarView:
            return bar.options.indices.map { place in
                let tab = adw_toggle_group_get_toggle(bar.widget.opaque, guint(place))
                if let child = adw_toggle_get_child(tab) { return face(child) }
                return (adw_toggle_get_label(tab).map { String(cString: $0) } ?? "", nil, .automatic)
            }
        default:
            var faces: [(words: String, picture: String?, side: IconSide)] = []
            var child = gtk_widget_get_first_child(picker.widget)
            while let each = child {
                faces.append(face(each))
                child = gtk_widget_get_next_sibling(each)
            }
            return faces
        }
    }

    /// The words and the picture's file `widget` shows: a drop-down's button keeps the words of none selected beside its
    /// face, out of sight.
    private static func face(_ widget: GTKWidget) -> (words: String, picture: String?, side: IconSide) {
        let parts = shown(under: widget)
        let label = parts.first { GTKTestHost.holds($0, gtk_label_get_type()) }
        let image = parts.first { GTKTestHost.holds($0, gtk_image_get_type()) }
        return (
            label.map { String(cString: gtk_label_get_text($0.opaque)) } ?? "",
            parts.lazy.compactMap { shownFile(under: $0) }.first, side(of: image, label))
    }

    /// Which side of `label` `image` stands on, in the box holding both.
    private static func side(of image: GTKWidget?, _ label: GTKWidget?) -> IconSide {
        guard let image, let label, let box = gtk_widget_get_parent(image), gtk_widget_get_parent(label) == box else { return .automatic }
        let first = gtk_widget_get_first_child(box) == image
        return gtk_orientable_get_orientation(box.opaque) == GTK_ORIENTATION_HORIZONTAL
            ? (first ? .start : .end) : (first ? .top : .bottom)
    }

    /// `widget` and what stands under it in sight.
    private static func shown(under widget: GTKWidget) -> [GTKWidget] {
        var parts = [widget]
        var child = gtk_widget_get_first_child(widget)
        while let each = child {
            if gtk_widget_get_child_visible(each) != 0, gtk_widget_get_visible(each) != 0 { parts += shown(under: each) }
            child = gtk_widget_get_next_sibling(each)
        }
        return parts
    }
}
