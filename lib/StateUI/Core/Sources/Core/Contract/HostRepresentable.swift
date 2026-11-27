// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A value a member holds, and how it crosses the boundary and back - the
// library's own values, lists of them and optional ones.
// Design: docs/design/core/contracts.md#values-that-cross

/// A value a member holds, and how it crosses the boundary and back.
///
/// `Bool`, `Int`, `Double` and `String` are ready, and so is an optional one,
/// whose nil crosses as nothing. An enum over `Int32` is one line, crossing as
/// its member's number:
///
///     enum TrafficSignal: Int32, HostRepresentable { case stop, caution, go }
public protocol HostRepresentable {
    /// The value, as it crosses.
    var memberValue: MemberValue { get }

    /// The value back from what crossed, or nil where that is another kind.
    /// - Parameter memberValue: what the host sent.
    init?(memberValue: MemberValue)

    /// How a list of these crosses: as a list of values, unless the type has
    /// a leaner form - numbers cross as one run of numbers, text as one list
    /// of text.
    /// - Parameter list: the values, in order.
    static func memberValue(of list: [Self]) -> MemberValue

    /// A list of these back from what crossed, or nil where it is not one.
    /// - Parameter value: what the host sent.
    static func list(from value: MemberValue) -> [Self]?
}

extension HostRepresentable {
    /// A list of values, each in its own form.
    /// - Parameter list: the values, in order.
    public static func memberValue(of list: [Self]) -> MemberValue {
        .values(list.map(\.memberValue))
    }

    /// A list of values, each read back as this type - or nil where one is
    /// another kind.
    /// - Parameter value: what the host sent.
    public static func list(from value: MemberValue) -> [Self]? {
        guard case .values(let values) = value else { return nil }

        var list: [Self] = []

        for item in values {
            guard let read = Self(memberValue: item) else { return nil }
            list.append(read)
        }

        return list
    }
}

extension Array: HostRepresentable where Element: HostRepresentable {
    /// The list, in the form its values' type gives a list.
    public var memberValue: MemberValue { Element.memberValue(of: self) }

    /// The list back, or nil where what crossed is not a list of these.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let list = Element.list(from: memberValue) else { return nil }

        self = list
    }
}

extension Bool: HostRepresentable {
    /// True or false.
    public var memberValue: MemberValue { .bool(self) }

    /// True or false, or nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .bool(let value) = memberValue else { return nil }

        self = value
    }
}

extension Int: HostRepresentable {
    /// A whole number, as every number crosses: a Double.
    public var memberValue: MemberValue { .number(crossing) }

    /// The whole number nearest a number, or nil for anything else - a number too
    /// large for an `Int`, infinity or not a number, included.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .number(let value) = memberValue, let whole = Int(nearest: value) else { return nil }

        self = whole
    }
}

extension Double: HostRepresentable {
    /// The number.
    public var memberValue: MemberValue { .number(self) }

    /// The number, or nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .number(let value) = memberValue else { return nil }

        self = value
    }

    /// Numbers cross as one run of numbers.
    /// - Parameter list: the numbers, in order.
    public static func memberValue(of list: [Double]) -> MemberValue { .numbers(list) }

    /// The run of numbers, or nil for anything else.
    /// - Parameter value: what the host sent.
    public static func list(from value: MemberValue) -> [Double]? { value.numbers }
}

extension String: HostRepresentable {
    /// Text.
    public var memberValue: MemberValue { .string(self) }

    /// The text, or nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .string(let value) = memberValue else { return nil }

        self = value
    }

    /// Texts cross as one list of text.
    /// - Parameter list: the texts, in order.
    public static func memberValue(of list: [String]) -> MemberValue { .strings(list) }

    /// The list of text, or nil for anything else.
    /// - Parameter value: what the host sent.
    public static func list(from value: MemberValue) -> [String]? { value.strings }
}

extension UInt8: HostRepresentable {
    /// A byte, as every number crosses: a Double.
    public var memberValue: MemberValue { .number(Double(self)) }

    /// A number from 0 to 255 with no fraction, or nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .number(let value) = memberValue, let byte = UInt8(exactly: value) else { return nil }

        self = byte
    }

    /// Bytes cross as one run of bytes - a file's contents.
    /// - Parameter list: the bytes, in order.
    public static func memberValue(of list: [UInt8]) -> MemberValue { .bytes(list) }

    /// The run of bytes, or nil for anything else.
    /// - Parameter value: what the host sent.
    public static func list(from value: MemberValue) -> [UInt8]? { value.bytes }
}

extension Optional: HostRepresentable where Wrapped: HostRepresentable {
    /// The value, or nothing.
    public var memberValue: MemberValue { self?.memberValue ?? .nothing }

    /// Nil for nothing, the value for its own kind, and no value at all for
    /// any other kind.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        if case .nothing = memberValue {
            self = .none
            return
        }

        guard let value = Wrapped(memberValue: memberValue) else { return nil }

        self = .some(value)
    }
}

extension MemberValue: HostRepresentable {
    /// Itself: a member of this type holds any value the boundary carries.
    public var memberValue: MemberValue { self }

    /// Itself.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        self = memberValue
    }
}

extension HostRepresentable where Self: RawRepresentable, RawValue == Int32 {
    /// The member's number: a closed vocabulary crosses as its member.
    public var memberValue: MemberValue { .enumeration(rawValue) }

    /// The member that number names, or nil for a number it names none of and
    /// for any other kind.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .enumeration(let number) = memberValue else { return nil }

        self.init(rawValue: number)
    }
}
