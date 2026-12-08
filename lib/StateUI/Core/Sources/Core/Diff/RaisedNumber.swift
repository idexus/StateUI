// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A number an element hands the hosts, raised each time the value behind it moves against its last build, by `==`.
/// Design: docs/design/core/identity-and-diffing.md#a-number-raised-as-a-value-moves
struct RaisedNumber {
    let key: PropertyKey
    let value: Any
    let matches: (Any) -> Bool?

    init<Value: Equatable>(_ key: PropertyKey, by value: Value) {
        self.key = key
        self.value = value
        self.matches = { stored in (stored as? Value).map { $0 == value } }
    }

    /// The number after the last build's: the same where the value stands, one more where it moved; nought at first.
    func number(after last: (value: Any, number: Int)?) -> Int {
        guard let last else { return 0 }
        return matches(last.value) == true ? last.number : last.number &+ 1
    }
}
