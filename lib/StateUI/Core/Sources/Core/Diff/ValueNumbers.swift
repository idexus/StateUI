// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The values an element offers, handed the hosts as a number each: a value keeps its number while it is offered, wherever it
/// stands, by `==`; one that came takes a number none had before.
/// Design: docs/design/core/identity-and-diffing.md#a-number-for-each-value
struct ValueNumbers {
    /// The numbers one build gave: the values, a number for each, and the first number none had.
    struct Given {
        let values: Any
        let numbers: [Int]
        let next: Int
    }

    /// The member the numbers stand in.
    let key: PropertyKey

    /// The numbers after the last build's; nil for an element that was not built.
    let given: (_ last: Given?) -> Given

    init<Value: Equatable>(_ key: PropertyKey, of values: [Value]) {
        self.key = key
        given = { Self.numbered(values, after: $0) }
    }

    private static func numbered<Value: Equatable>(_ values: [Value], after last: Given?) -> Given {
        let old = last?.values as? [Value] ?? []
        // What stands where it stood at either end is not looked for.
        let head = zip(values, old).prefix { $0 == $1 }.count
        let tail = zip(values.dropFirst(head).reversed(), old.dropFirst(head).reversed()).prefix { $0 == $1 }.count
        var numbers = Array((last?.numbers ?? []).prefix(head))
        var left = Array(head..<(old.count - tail))
        var next = last?.next ?? 0
        for value in values[head..<(values.count - tail)] {
            if let last, let found = left.firstIndex(where: { old[$0] == value }) {
                numbers.append(last.numbers[left.remove(at: found)])
            } else {
                numbers.append(next)
                next += 1
            }
        }
        numbers += (last?.numbers ?? []).suffix(tail)
        return Given(values: values, numbers: numbers, next: next)
    }
}
