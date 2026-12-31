// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// State that outlives the process: `@State(persistentKey:)`, its keys, and the
// store that reads and saves them.
// Design: docs/design/core/state.md#kept-state

/// What kind of value a persistent key holds - what the host reads the store
/// with, a store being typed. Taken from the Swift type named at the key.
public enum PersistentKind: Int32, Sendable {
    /// True or false.
    case bool = 0

    /// A whole number - exact to 2^53, every number a host is handed being a
    /// Double.
    case integer = 1

    /// A number with a fraction.
    case number = 2

    /// Text.
    case string = 3
}
