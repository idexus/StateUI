// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where a walk stands: the keys from the root down to the element it is in, and that place as one number.
/// Design: docs/design/core/identity-and-diffing.md#a-path-is-a-number
struct WalkPath {
    /// The keys of the elements the walk is inside, outermost first.
    private(set) var keys: [ElementID] = []

    /// The numbers of the first places on the way, as far as one was asked for: `numbers[n]` is where `keys[...n]` lead.
    private var numbers: [PathNumber] = []

    /// How many keys the numbers asked for were worked from.
    private(set) var worked = 0

    /// Goes into the element `key` names among its siblings.
    mutating func enter(_ key: ElementID) {
        keys.append(key)
    }

    /// Leaves the element entered last.
    mutating func leave() {
        keys.removeLast()
        if numbers.count > keys.count { numbers.removeLast() }
    }

    /// The place's number: each key from the root down, under the one before - a name is distinct among siblings alone.
    /// Only the keys entered since a number was last asked for are worked.
    var number: PathNumber {
        mutating get {
            while numbers.count < keys.count {
                numbers.append(PathNumber(keys[numbers.count]).under(numbers.last ?? PathNumber()))
                worked += 1
            }
            return numbers.last ?? PathNumber()
        }
    }
}
