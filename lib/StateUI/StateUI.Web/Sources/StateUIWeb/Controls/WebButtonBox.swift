// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button's own box - its fill, its outline and its shape - drawn in place of the browser's, a `Button`'s and a
/// toggle's button alike; with none of them, the browser's own button.
/// Design: docs/design/platforms/web/controls.md#toggles
@MainActor
enum WebButtonBox {
    /// Draws `view`'s box; an outline or a shape with no fill stands on nothing where `clearsGround`.
    @discardableResult
    static func paint(
        _ view: WebDOMView, fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?,
        clearsGround: Bool = true
    ) -> WebBox {
        let box = WebBox(fill: fill, stroke: stroke, lineWidth: lineWidth, shape: shape, borderless: "none")
        view.setBox(box)
        if box.isDrawn, fill == nil, clearsGround { view.style("background", "transparent") }
        return box
    }

    /// Tells the page the padding over and under `view`'s words, which a button as tall as a finger needs counts its
    /// inside from; nil for the page's own.
    /// Design: docs/design/platforms/web/look.md#a-fingers-height
    static func tellPadding(_ padding: Insets?, to view: WebDOMView) {
        view.style("--stateui-padding-down", padding.flatMap { WebCSS.pixels($0.top + $0.bottom) })
    }
}
