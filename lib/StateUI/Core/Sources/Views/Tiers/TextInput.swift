// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What `TextField`, `TextEditor` and `SearchField` share: the placeholder
/// and its color, the keyboard, the caret and selection, the length cap and
/// read-only.
public protocol TextInputProperties: ViewProperties {}

/// A view the user types into.
public protocol TextInput: ElementView, TextInputProperties, FocusElement, PlaceholderElement {}

extension TextInput {
    /// Fires on every edit, with the whole of the new text. Runs after a
    /// binding's write, so the state already holds it.
    public func onTextChanged(_ handler: @escaping @MainActor (String) throws -> Void) -> Modified {
        onEvent(TextInputContract.textChanged, handler)
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onTextChanged(policy: GatePolicy, _ handler: @escaping ValueEventHandler<String>) -> Modified {
        onEvent(TextInputContract.textChanged, policy: policy, handler)
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onTextChanged(gate: Gate, _ handler: @escaping ValueEventHandler<String>) -> Modified {
        onEvent(TextInputContract.textChanged, gate: gate, handler)
    }
}

extension TextInputProperties {
    /// Whether the platform underlines what it thinks is misspelled.
    ///
    /// Worth turning off for anything that is not prose - a code, a name, a
    /// serial number.
    public func isSpellCheckEnabled(_ value: Bool) -> Modified {
        setValue(TextInputContract.isSpellCheckEnabled, value)
    }

    /// Whether the platform offers the next word as the user types.
    ///
    /// Not the same as the spell check, and usually turned off with it and for
    /// the same fields.
    public func isTextPredictionEnabled(_ value: Bool) -> Modified {
        setValue(TextInputContract.isTextPredictionEnabled, value)
    }

    /// The placeholder's color.
    public func placeholderColor(_ value: Color) -> Modified {
        setValue(TextInputContract.placeholderColor, value)
    }

    /// Whether the text can be selected and copied but not changed - which is
    /// not the same as disabled.
    public func isReadOnly(_ value: Bool) -> Modified {
        setValue(TextInputContract.isReadOnly, value)
    }

    /// What the field is for - an email address, a number, a url and the rest -
    /// which picks the keyboard the platform offers.
    public func inputPurpose(_ value: InputPurpose) -> Modified {
        setValue(TextInputContract.inputPurpose, value)
    }

    /// How many characters the field accepts.
    public func maximumLength(_ value: Int) -> Modified {
        setValue(TextInputContract.maximumLength, value)
    }
}

extension TextInput {
    /// Where the caret sits, counted in characters from the start.
    ///
    /// Typing moves it by itself; write it to put the caret somewhere else,
    /// such as the end of text just filled in. A position past the end lands
    /// at the end.
    public func cursorPosition(_ value: Int) -> Modified {
        setValue(TextInputContract.cursorPosition, value)
    }

    /// `cursorPosition` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func cursorPosition(_ state: Binding<Int>) -> Modified {
        twin(TextInputContract.cursorPosition, by: state)
    }

    /// `isReadOnly` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func isReadOnly(_ state: Binding<Bool>) -> Modified {
        twin(TextInputContract.isReadOnly, by: state)
    }

    /// `isSpellCheckEnabled` from a state, `$x`: the host sets each new value
    /// as it stands, and no view is rebuilt for it.
    public func isSpellCheckEnabled(_ state: Binding<Bool>) -> Modified {
        twin(TextInputContract.isSpellCheckEnabled, by: state)
    }

    /// `isTextPredictionEnabled` from a state, `$x`: the host sets each new
    /// value as it stands, and no view is rebuilt for it.
    public func isTextPredictionEnabled(_ state: Binding<Bool>) -> Modified {
        twin(TextInputContract.isTextPredictionEnabled, by: state)
    }

    /// `inputPurpose` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func inputPurpose(_ state: Binding<InputPurpose>) -> Modified {
        twin(TextInputContract.inputPurpose, by: state)
    }

    /// `maximumLength` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func maximumLength(_ state: Binding<Int>) -> Modified {
        twin(TextInputContract.maximumLength, by: state)
    }

    /// `placeholderColor` from a state, `$x`: the host animates the property to
    /// each new value, and no view is rebuilt for it.
    public func placeholderColor(_ state: Binding<Color>) -> Modified {
        twin(TextInputContract.placeholderColor, by: state)
    }

    /// The part of the text that is selected - the caret alone where it holds no character.
    ///
    ///     TextField($name).selection(TextSelection(start: 0, count: .max))
    ///
    /// selects the lot, for a field filled in for the user to replace. Typing and the user's own selecting move it
    /// by themselves; a selection past the text's end is held to the text.
    public func selection(_ value: TextSelection) -> Modified {
        setValue(TextInputContract.selection, value)
    }

    /// The selection from a state carried both ways: the field shows each selection the state is written, and
    /// writes back the one its user makes - by the keyboard, the pointer or a finger.
    ///
    ///     TextEditor($draft).selection($selection)
    public func selection(_ state: Binding<TextSelection>) -> Modified {
        plain(TextInputContract.selection.token, by: state, direction: .inOut)
    }

    /// How many characters from the caret are selected, 0 being none.
    ///
    ///     TextField($name).cursorPosition(0).selectionLength(name.count)
    ///
    /// selects the lot, for a field filled in for the user to replace.
    public func selectionLength(_ value: Int) -> Modified {
        setValue(TextInputContract.selectionLength, value)
    }

    /// `selectionLength` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func selectionLength(_ state: Binding<Int>) -> Modified {
        twin(TextInputContract.selectionLength, by: state)
    }
}
