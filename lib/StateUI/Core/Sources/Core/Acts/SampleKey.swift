// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One property of a view as it is read while the host shows it, with the
/// type of its value: what a key of `SampleKeys` answers, and what
/// `samples(_:)` takes.
///
///     SampleKey(RatingBarContract.rating)
public struct SampleKey<Value> {
    /// The property it names.
    let property: PropertyKey

    /// The number of the rectangle the property holds that the key reads - a frame's width; nil for the whole.
    let part: RectPart?

    /// The value read back from what the property holds, as a host shows it; nil where it is no such value.
    let reading: (MemberValue) -> Value?

    /// The key of `member`.
    ///
    /// - Parameter member: a property, written with its contract.
    public init<Owner: WornContract>(_ member: ElementProperty<Owner, Value>) where Value: HostRepresentable {
        property = member.token
        part = nil
        reading = { Value(memberValue: $0) }
    }

    /// The key of `member` for a value read in a type of its own, as `shown` makes it of what the member holds: a
    /// layout's parameters, held a number an axis.
    init<Owner: WornContract, Held: HostRepresentable>(
        _ member: ElementProperty<Owner, Held>, shown: @escaping (Held) -> Value?
    ) {
        property = member.token
        part = nil
        reading = { Held(memberValue: $0).flatMap(shown) }
    }

    /// The key of one number of the rectangle `property` holds.
    fileprivate init(_ property: PropertyKey, part: RectPart, reading: @escaping (MemberValue) -> Value?) {
        self.property = property
        self.part = part
        self.reading = reading
    }
}

/// The parts of a frame, each a key of its own.
///
///     Grid { tiles }
///         .samples(\.layoutFrame.width) { width in columns = max(1, Int(width / 240)) }
extension SampleKey where Value == Rect {
    /// How far its left edge stands from its parent's.
    public var x: SampleKey<Double> { number(.x) }

    /// How far its top edge stands from its parent's.
    public var y: SampleKey<Double> { number(.y) }

    /// How wide it is.
    public var width: SampleKey<Double> { number(.width) }

    /// How tall it is.
    public var height: SampleKey<Double> { number(.height) }

    private func number(_ part: RectPart) -> SampleKey<Double> {
        let whole = reading
        return SampleKey<Double>(property, part: part) { whole($0).map(part.number(of:)) }
    }
}
