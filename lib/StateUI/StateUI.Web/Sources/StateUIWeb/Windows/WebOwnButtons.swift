// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A bar's own buttons - the way back, the sidebar's toggle, More, a sheet's close - in the look the application
/// gives its bar's actions at the bar's edge, each following what the user does to it: the pointer over it, a press
/// (`BarOwnButtons`). A finger hovers over nothing.
/// Design: docs/design/platforms/web/pages.md#a-bars-items-in-the-applications-look
@MainActor
final class WebOwnButtons {
    /// The edge of the bar the buttons stand on.
    private let edge: ToolbarEdge

    /// What the user is doing to each button - a press, the pointer over it - by the button.
    private var states: [ObjectIdentifier: (pressed: Bool, over: Bool)] = [:]

    /// The own buttons of the bar at `edge`.
    init(at edge: ToolbarEdge) {
        self.edge = edge
    }

    /// Follows what the user does to `button`, showing it in each state's look.
    func follow(_ button: WebDOMView) {
        // A press on it is its own, never a row's or a view's around its bar.
        button.attribute("data-control", "")
        let key = ObjectIdentifier(button)
        let moves: [(String, (inout (pressed: Bool, over: Bool)) -> Void)] = [
            ("pointerenter", { $0.over = true }), ("pointerleave", { $0 = (false, false) }),
            ("pointerdown", { $0.pressed = true }), ("pointerup", { $0.pressed = false }),
            ("pointercancel", { $0.pressed = false }),
        ]
        for (said, move) in moves {
            button.listen(said) { [weak self, weak button] in
                guard let self, let button, said != "pointerenter" || WebRelay.eventPointer.kind != .touch else { return }
                move(&states[key, default: (false, false)])
                show(button)
            }
        }
    }

    /// `button` in the look its user's state gives it.
    func show(_ button: WebDOMView) {
        let state = states[ObjectIdentifier(button)] ?? (false, false)
        let look = BarOwnButtons.look(pressed: state.pressed, hovered: state.over, edge: edge)
        button.showBarLook { look[$0] }
    }
}
