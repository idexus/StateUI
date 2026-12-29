// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A key pressed in a window reaching the field taking it (`KeyboardElement.onKeyPressed`), decided alike on every
/// host: the field holding the keyboard, where it names the key - no element around it, and nothing while no field
/// holds the keyboard, whose keys are the shortcuts'.
/// Design: docs/design/types/keyboard.md#a-fields-keys
@_spi(Host) @MainActor public enum KeyPresses {
    /// The element a pressed `key` reaches: Escape a divider the hand moves in `page`'s window first, wherever the
    /// keyboard stands, then the focused bar search. Other keys reach the focused element where it stands in
    /// sight, is enabled (`acceptsAction`) - and names the key; nil where none does, for a key held with the
    /// platform's own key or Alt, which is a shortcut's, and while an input method composes words (`typing`), whose
    /// keys are the method's.
    public static func target(
        of key: Key, modifiers: KeyModifiers, focused: MountedElement?, page: MountedElement?, typing: Typing = .none
    ) -> MountedElement? {
        guard modifiers.isDisjoint(with: [.primary, .alt]), typing != .composing else { return nil }
        // A divider the hand moves takes Escape wherever the keyboard stands, the drag taking no focus.
        // Design: docs/design/host/layout.md#resizable-splits
        if key == .escape, let held = heldDivider(from: focused ?? page) { return held }
        guard let focused, focused.acceptsAction else { return nil }
        if focused.type == .toolbarSearchField, key == .escape, modifiers.isEmpty { return focused }
        return focused.takes(key) ? focused : nil
    }

    /// The divider a hand is moving in sight in `element`'s window; nil while none moves.
    private static func heldDivider(from element: MountedElement?) -> MountedElement? {
        var root = element
        while root?.type != .window, let parent = root?.parent { root = parent }
        return root.flatMap(heldDivider(under:))
    }

    private static func heldDivider(under element: MountedElement) -> MountedElement? {
        if let handle = element.splitPresentation?.drag?.handle,
           let divider = element.children.first(where: { $0.mount == handle }), divider.standsInSight { return divider }
        for child in element.held {
            if let found = heldDivider(under: child) { return found }
        }
        return nil
    }

    /// The element holding the keyboard under `root`: the deepest that `holds` it, as its toolkit says whether a
    /// view holds the keyboard or holds the view that does, among everything `root` holds - a sheet an arrangement
    /// keeps apart from its pages included; nil for none. A view that left holds none, its view's focus kept or not.
    public static func holder(under root: MountedElement, holds: (MountedElement) -> Bool) -> MountedElement? {
        guard root.lifecycle == .active else { return nil }
        for child in root.held {
            if let found = holder(under: child, holds: holds) { return found }
        }
        return holds(root) ? root : nil
    }

    /// Every key a press would take, once each, in StateUI's order: the keys `focused` names where it takes an action
    /// (`acceptsAction`), and Escape for a moving divider or a focused bar search. None while an input method
    /// composes words (`typing`); what a toolkit holding its keys on the window rather than on each view offers.
    public static func taken(focused: MountedElement?, page: MountedElement?, typing: Typing = .none) -> [Key] {
        guard typing != .composing else { return [] }
        var keys: [Key] = heldDivider(from: focused ?? page) == nil ? [] : [.escape]
        if let focused, focused.acceptsAction {
            if focused.type == .toolbarSearchField { keys.append(.escape) }
            keys += focused.value(.keysTaken).flatMap([Key].init(memberValue:)) ?? []
        }
        return Key.ordered(keys)
    }

    /// A pressed `key` sent to the element it reaches (`target`) as `keyPressed`; whether one took it - a host then
    /// lets the key go no further.
    @discardableResult
    public static func press(
        _ key: Key, modifiers: KeyModifiers, focused: MountedElement?, page: MountedElement?, typing: Typing = .none,
        in runtime: HostRuntime
    ) -> Bool {
        guard let target = target(of: key, modifiers: modifiers, focused: focused, page: page, typing: typing)
        else { return false }
        if target.type == SplitDividerContract.nodeType, let split = target.parent?.splitPresentation {
            return split.press(key, on: target, in: runtime)
        }
        if target.type == .toolbarSearchField {
            runtime.toolkit?.cancelBarSearch(target)
            return true
        }
        target.send(.keyPressed, [key.memberValue, modifiers.memberValue], in: runtime)
        return true
    }
}

@_spi(Host) extension MountedElement {
    /// Whether the element takes `key` as it is pressed (`KeyboardElementContract.keysTaken`).
    public func takes(_ key: Key) -> Bool {
        value(.keysTaken).flatMap([Key].init(memberValue:))?.contains(key) == true
    }
}
