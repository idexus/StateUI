// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a view of StateUI's own composition is given for one of its own modifiers: a value as it stands, or a state,
/// `$x`, it reads or hands on.
@MainActor
enum Given<Value> {
    case value(Value)
    case state(Binding<Value>)

    /// The value as it stands now: a body reading it is the state's reader.
    var current: Value {
        switch self {
        case .value(let value): value
        case .state(let state): state.wrappedValue
        }
    }
}
