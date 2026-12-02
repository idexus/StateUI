// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A key pressed in a window reaching the view taking it (`KeyboardElement.onKeyPressed`), decided alike on every
/// host: the view holding the keyboard and those holding it, nearest first; with nothing holding the keyboard, the
/// content of the page in front and those holding it.
/// Design: docs/design/types/keyboard.md#a-views-keys
@_spi(Host) @MainActor public enum KeyPresses {
    /// The element a pressed `key` reaches, walking out from `focused` - else the content of `front`, the page in
    /// front - the first in sight and enabled taking it; nil where none does, and for a key held with the platform's
    /// own key or Alt, which is a shortcut's.
    public static func target(
        of key: Key, modifiers: KeyModifiers, focused: MountedElement?, front: MountedElement?
    ) -> MountedElement? {
        guard modifiers.isDisjoint(with: [.primary, .alt]) else { return nil }
        // A divider the hand moves takes Escape wherever the keyboard stands, the drag taking no focus.
        // Design: docs/design/host/layout.md#resizable-splits
        if key == .escape, let held = heldDivider(from: start(focused: focused, front: front)) { return held }
        var each = start(focused: focused, front: front)
        while let element = each {
            if element.takes(key), element.standsInSight, element.isEffectivelyEnabled { return element }
            each = element.parent
        }
        return nil
    }

    /// The divider a hand is moving in the tree `element` stands in; nil while none moves.
    private static func heldDivider(from element: MountedElement?) -> MountedElement? {
        var root = element
        while let parent = root?.parent { root = parent }
        return root.flatMap(heldDivider(under:))
    }

    private static func heldDivider(under element: MountedElement) -> MountedElement? {
        if let handle = element.splitPresentation?.drag?.handle,
           let divider = element.children.first(where: { $0.mount == handle }) { return divider }
        for child in element.held {
            if let found = heldDivider(under: child) { return found }
        }
        return nil
    }

    /// Where a key's walk out begins: the view holding the keyboard, else the content of the page in front - what an
    /// anchor there holds, past what is declared on the page for its chrome.
    private static func start(focused: MountedElement?, front: MountedElement?) -> MountedElement? {
        focused ?? front.map { $0.arrangedChildren.first ?? $0 }
    }

    /// The element holding the keyboard under `root`: the deepest that `holds` it, as its toolkit says whether a
    /// view holds the keyboard or holds the view that does, among everything `root` holds - a sheet an arrangement
    /// keeps apart from its pages included; nil for none.
    public static func holder(under root: MountedElement, holds: (MountedElement) -> Bool) -> MountedElement? {
        for child in root.held {
            if let found = holder(under: child, holds: holds) { return found }
        }
        return holds(root) ? root : nil
    }

    /// Every key a press would take, walking out from `focused` - else the content of `front` - once each, in
    /// StateUI's order: what a toolkit holding its keys on the window rather than on each view offers.
    public static func taken(focused: MountedElement?, front: MountedElement?) -> [Key] {
        var keys: [Key] = heldDivider(from: start(focused: focused, front: front)) == nil ? [] : [.escape]
        var each = start(focused: focused, front: front)
        while let element = each {
            if element.standsInSight, element.isEffectivelyEnabled {
                keys += element.value(.keysTaken).flatMap([Key].init(memberValue:)) ?? []
            }
            each = element.parent
        }
        return Key.ordered(keys)
    }

    /// A pressed `key` sent to the element it reaches (`target`) as `keyPressed`; whether one took it - a host then
    /// lets the key go no further.
    @discardableResult
    public static func press(
        _ key: Key, modifiers: KeyModifiers, focused: MountedElement?, front: MountedElement?, in runtime: HostRuntime
    ) -> Bool {
        guard let target = target(of: key, modifiers: modifiers, focused: focused, front: front) else { return false }
        if target.type == SplitDividerContract.nodeType, let split = target.parent?.splitPresentation {
            return split.press(key, on: target, in: runtime)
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
