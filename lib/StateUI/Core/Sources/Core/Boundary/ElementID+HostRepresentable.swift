// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) extension ElementID: HostRepresentable {
    /// An author's name or the integer assigned by the renderer.
    public var memberValue: MemberValue {
        switch self {
        case .named(let name): return .string(name)
        case .numbered(let number):
            let value = Double(number)
            if Int(exactly: value) == number { return .number(value) }
            let bits = UInt64(bitPattern: Int64(number))
            return .numbers([Double(bits >> 32), Double(UInt32(truncatingIfNeeded: bits))])
        }
    }

    /// Reads an element identity from an event or a structural property.
    public init?(memberValue: MemberValue) {
        switch memberValue {
        case .string(let name): self = .named(name)
        case .number(let number):
            guard let integer = Int(exactly: number) else { return nil }
            self = .numbered(integer)
        case .numbers(let words):
            guard words.count == 2, let high = UInt32(exactly: words[0]), let low = UInt32(exactly: words[1]),
                  let number = Int(exactly: Int64(bitPattern: UInt64(high) << 32 | UInt64(low))),
                  Int(exactly: Double(number)) != number else { return nil }
            self = .numbered(number)
        default: return nil
        }
    }
}
