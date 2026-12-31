// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The bar's room among its groups - a `Spacer` written on the bar: flexible, taking the free room of its part of the
/// bar, or as wide as it says.
/// Design: docs/design/platforms/web/pages.md#the-bar-at-the-foot
@MainActor
final class WebBarRoom: WebDOMView {
    init() {
        super.init(tag: "div")
        attribute("class", "stateui-bar-room")
        attribute("aria-hidden", "true")
    }

    /// Whether it takes the free room of its part: flexible room does.
    private(set) var flexes = true

    /// The room it stands for.
    private(set) weak var room: MountedElement?

    /// Stands as `room` says: `width` points wide where it says one, else flexible.
    func show(_ room: MountedElement) {
        self.room = room
        let width = room.number(ToolbarSpacerContract.width.token)
        flexes = width == nil
        attribute("data-width", width.map { _ in "" })
        style("width", WebCSS.pixels(width))
    }
}
