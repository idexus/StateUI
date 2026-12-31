// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Some lanes of a state's value, the first the lowest bit; the last bit stands for every lane from there on.
struct Lanes: OptionSet, Hashable {
    let rawValue: UInt64

    /// Every lane.
    static let all = Lanes(rawValue: ~0)

    init(rawValue: UInt64) { self.rawValue = rawValue }

    init(_ lanes: [Int]) { rawValue = lanes.reduce(0) { $0 | Self.bit(of: $1) } }

    func holds(_ lane: Int) -> Bool { rawValue & Self.bit(of: lane) != 0 }

    private static func bit(of lane: Int) -> UInt64 { 1 << UInt64(min(lane, 63)) }
}
