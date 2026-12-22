// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The one rule padding a list by what it keeps clear, in a sheet of the list's own: a hand dragging a foot over the list
/// turns the depth every frame, which writes this rule again and no other, and it goes with the list.
/// Design: docs/design/platforms/gtk/items.md#what-a-list-keeps-clear
@MainActor
final class GTKClearanceRule {
    /// The class the list wears.
    let name: String
    private let provider: UnsafeMutablePointer<GtkCssProvider>
    private var written = ""

    init(of number: Int64) {
        name = "stateui-clearance-\(number)"
        provider = gtk_css_provider_new()!
        gtk_style_context_add_provider_for_display(
            gdk_display_get_default(), provider.opaque, guint(GTK_STYLE_PROVIDER_PRIORITY_APPLICATION))
    }

    isolated deinit {
        gtk_style_context_remove_provider_for_display(gdk_display_get_default(), provider.opaque)
        g_object_unref(UnsafeMutableRawPointer(provider))
    }

    /// Pads by `sides`, each where it stands.
    func write(_ sides: InsetSides) {
        let room = [sides.top, sides.right, sides.bottom, sides.left]
            .map { GTKStyleSheet.css(max(0, $0.isFinite ? $0 : 0)) + "px" }.joined(separator: " ")
        let rule = ".\(name) { padding: \(room); }\n"
        guard rule != written else { return }
        written = rule
        gtk_css_provider_load_from_string(provider, rule)
    }
}
