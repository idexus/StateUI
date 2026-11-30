// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) extension SplitNodeID: HostRepresentable {
    /// The identity as two 32-bit halves, which a number carries without loss.
    public var memberValue: MemberValue {
        .numbers([Double(rawValue >> 32), Double(UInt32(truncatingIfNeeded: rawValue))])
    }

    /// Reads an identity written as two 32-bit halves.
    public init?(memberValue: MemberValue) {
        guard case .numbers(let words) = memberValue, words.count == 2,
              let high = UInt32(exactly: words[0]), let low = UInt32(exactly: words[1]) else { return nil }
        self.init(rawValue: UInt64(high) << 32 | UInt64(low))
    }
}
