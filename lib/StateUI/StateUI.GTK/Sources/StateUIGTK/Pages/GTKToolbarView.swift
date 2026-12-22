// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Toolbar standing in content: the bar a page's foot stands in a box of its own, a view its layout measures - on
/// the content's ground, as libadwaita stands an action bar inside a toolbar view, until it is given a ground of
/// its own, which stands over the view's background.
/// Design: docs/design/platforms/gtk/pages.md#a-toolbar-standing-in-content
@MainActor
final class GTKToolbarView: GTKView {
    /// The bar it shows.
    let bar: GTKBottomToolbar

    /// The look it was last given, the class painting it - nil on the content's ground - and the size painted for.
    private var look: (background: MemberValue?, foreground: MemberValue?) = (nil, nil)
    private var paintedClass: String?
    private var paintedSize = Size(width: 0, height: 0)

    /// A gradient follows the size the layout gives the bar: painted again as that size changes.
    override var placed: Rect? {
        didSet {
            if let placed { bar.fit(width: placed.width) }
            guard HostBrush(look.background).isGradient, let placed,
                  Size(width: placed.width, height: placed.height) != paintedSize else { return }
            paint()
        }
    }

    init() {
        bar = GTKBottomToolbar()
        super.init { _ in gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) }
        gtk_widget_add_css_class(bar.widget, GTKStyleSheet.toolbar)
        gtk_box_append(widget.of(GtkBox.self), bar.widget)
    }

    /// Shows `actions`, by a bar's rules.
    func show(_ actions: GTKBottomToolbarActions) {
        bar.show(actions)
    }

    /// What it asks of its layout (`ToolbarRoom`): the width offered by the bar's own height, what its items ask
    /// where none is offered. Holding nothing it is hidden by the host layer's rule, and asked nothing.
    override func measure(width: Double?, height: Double?) -> Size {
        ToolbarRoom.size(offered: width, natural: super.measure(width: nil, height: nil))
    }

    /// Wears a bar's look: the ground it is painted with - a blur or glass by its color - and the color of what
    /// stands on it, light on a dark ground and dark on a light one where none is written; the content's where nil.
    func wear(background: MemberValue?, foreground: MemberValue?) {
        look = (background, foreground)
        paint()
    }

    /// Paints the look as a class of the host's style sheet, a gradient over the size the layout gave the bar.
    private func paint() {
        paintedSize = Size(width: placed?.width ?? 0, height: placed?.height ?? 0)
        let painted = GTKStyleSheet.bar(
            background: look.background, over: (paintedSize.width, paintedSize.height),
            foreground: BandTextColor.color(on: look.background, written: look.foreground).flatMap(GTKBrush.rgba))
        if let paintedClass { gtk_widget_remove_css_class(bar.widget, paintedClass) }
        if let painted { gtk_widget_add_css_class(bar.widget, painted) }
        paintedClass = painted
    }
}
