// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The properties the host writes from a state that are not a value modifier's
// twin: the words a label or a button shows.
// Design: docs/design/views/bindings.md#driven-text

extension Text {
    /// The words carried from a state - what `Text(_:)` of a state writes.
    func text(_ state: Binding<String>) -> Text {
        setValue(TextElementContract.text, on: state, as: .oneWay)
    }
}

extension Button {
    /// What the button says, carried from a state: the host writes the text as it changes, with no view rebuilt -
    /// what `Button(_:)` of a state writes.
    func text(_ state: Binding<String>) -> Button {
        setValue(TextElementContract.text, on: state, as: .oneWay)
    }
}

extension CheckBox {
    /// What the check box says beside its box, carried from a state - what `CheckBox(_:isOn:)` of a state writes.
    func text(_ state: Binding<String>) -> CheckBox {
        setValue(TextElementContract.text, on: state, as: .oneWay)
    }
}

extension Toggle {
    /// What the toggle says beside it, carried from a state - what `Toggle(_:isOn:)` of a state writes.
    func text(_ state: Binding<String>) -> Toggle {
        setValue(TextElementContract.text, on: state, as: .oneWay)
    }
}

extension Switch {
    /// What the switch says beside it, carried from a state - what `Switch(_:isOn:)` of a state writes.
    func text(_ state: Binding<String>) -> Switch {
        setValue(TextElementContract.text, on: state, as: .oneWay)
    }
}
