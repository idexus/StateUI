// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A field the user types into - `TextField`, `SearchField`, `TextEditor` - which hears the keys it takes while it holds
/// the keyboard.
/// Design: docs/design/types/keyboard.md#a-fields-keys
public protocol KeyboardElement: View {}

extension KeyboardElement {
    /// Runs when one of `keys` is pressed while the field holds the keyboard. The field takes the keys it names before
    /// it types, moves its caret or ends its words with them, and every other key goes on as before. The handler is
    /// told the key and whether Shift was held with it; a key held with the platform's own key or Alt is a shortcut's,
    /// never the field's, and so is a key pressed while no field holds the keyboard - a button's or a menu's.
    ///
    ///     TextField($query)
    ///         .onKeyPressed([.upArrow, .downArrow]) { press in move(press.key == .upArrow ? -1 : 1) }
    public func onKeyPressed(
        _ keys: [Key], _ handler: @escaping @MainActor (KeyPress) throws -> Void
    ) -> Modified {
        taking(keys, GatedValueHandler(step: handler))
    }

    /// The same, with a handler that awaits: its `policy` says what a key does when it comes again while a run is
    /// under way.
    ///
    ///     TextField($query).onKeyPressed([.escape], policy: .ignoreWhileRunning) { _ in try await close() }
    public func onKeyPressed(_ keys: [Key], policy: GatePolicy, _ handler: @escaping ValueEventHandler<KeyPress>)
        -> Modified {
        taking(keys, GatedValueHandler(run: handler, gate: .own(policy)))
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onKeyPressed(_ keys: [Key], gate: Gate, _ handler: @escaping ValueEventHandler<KeyPress>)
        -> Modified {
        taking(keys, GatedValueHandler(run: handler, gate: .shared(gate)))
    }

    /// The field taking `keys` beside those it takes already, `handler` hearing those alone.
    private func taking(_ keys: [Key], _ handler: GatedValueHandler<KeyPress>) -> Modified {
        // One `modified`: chaining would return `Modified.Modified`.
        modified {
            let taken = $0.properties[KeyboardElementContract.keysTaken.token].flatMap([Key].init(memberValue:)) ?? []
            $0.write(KeyboardElementContract.keysTaken, Key.ordered(taken + keys))
            let pressed: ValueEventHandler<Key, KeyModifiers> = { key, modifiers in
                if keys.contains(key) { try await handler.run(KeyPress(key, modifiers: modifiers)) }
            }
            switch handler.gate {
            case .own(let policy): $0.addHandler(KeyboardElementContract.keyPressed, policy: policy, pressed)
            case .shared(let gate): $0.addHandler(KeyboardElementContract.keyPressed, gate: gate, pressed)
            }
        }
    }
}
