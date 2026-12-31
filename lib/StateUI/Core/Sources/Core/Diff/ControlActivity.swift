// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the user is doing to one element that its control states follow - holding it down, the pointer over it, the
/// keyboard in it - kept by the element across its builds and read as a state: a change describes the element
/// again, and nothing else.
/// Design: docs/design/views/styles.md#what-the-user-does
@MainActor
final class ControlActivity {
    // Written by the element's handlers and read by the walk, both on the UI thread.
    private var pressed = false
    private var hovered = false
    private var focused = false
    private var held = false

    /// What the user is doing now, the read made the element's.
    func read() -> (pressed: Bool, hovered: Bool, focused: Bool, held: Bool) {
        Renderer.shared.stateRead(self)
        return (pressed, hovered, focused, held)
    }

    /// The hand took the element by its drag or let it go.
    func hold(byDrag taken: Bool) {
        guard taken != held else { return }
        held = taken
        Renderer.shared.stateChanged(self)
    }

    /// The user held the element down or let it go.
    func hold(_ down: Bool) {
        guard down != pressed else { return }
        pressed = down
        Renderer.shared.stateChanged(self)
    }

    /// The pointer came over the element or left it.
    func hover(_ over: Bool) {
        guard over != hovered else { return }
        hovered = over
        Renderer.shared.stateChanged(self)
    }

    /// Forgets, saying nothing, each fact no state in `declared` follows: nothing tells it any more, so what it
    /// last held would stand stale until a state follows it again - and nothing reads it meanwhile.
    /// Design: docs/design/views/styles.md#which-state-a-control-is-in
    func forget(but declared: Set<InternedName>) {
        if !declared.contains(ControlStateName.pressed) { pressed = false }
        if !declared.contains(ControlStateName.hovered) { hovered = false }
        if !declared.contains(ControlStateName.focused) { focused = false }
        if !declared.contains(ControlStateName.dragging) { held = false }
    }

    /// The keyboard came into the element or left it.
    func focus(_ within: Bool) {
        guard within != focused else { return }
        focused = within
        Renderer.shared.stateChanged(self)
    }
}
