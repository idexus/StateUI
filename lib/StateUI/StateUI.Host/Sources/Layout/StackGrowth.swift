// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The common share of a stack's growing children after each receives its minimum and stops at its maximum.
/// Design: docs/design/host/layout.md#a-spacer
struct StackGrowth {
    private var changes: [(length: Double, count: Int)] = []
    private var fromZero = 0
    private(set) var minimum = 0.0

    mutating func add(minimum low: Double?, maximum high: Double?) {
        let lower = max(0, low ?? 0)
        minimum += lower
        if lower > 0 {
            changes.append((lower, 1))
        } else {
            fromZero += 1
        }
        if let high, high.isFinite { changes.append((max(lower, high), -1)) }
    }

    func share(in room: Double) -> Double {
        var left = max(0, room - minimum)
        var growing = fromZero
        var length = 0.0
        for next in changes.sorted(by: { $0.length < $1.length }) {
            let increase = (next.length - length) * Double(growing)
            if growing > 0, left <= increase { return length + left / Double(growing) }
            left -= increase
            length = next.length
            growing += next.count
        }
        return growing > 0 ? length + left / Double(growing) : length
    }
}
