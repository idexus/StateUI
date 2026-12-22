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

    /// What the key reads of a frame - its coordinates, its width; nil for a property that is no frame.
    let part: FramePart?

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

    /// The key of `property`, its value made of what it holds by `reading`.
    fileprivate init(_ property: PropertyKey, reading: @escaping (MemberValue) -> Value?) {
        self.property = property
        part = nil
        self.reading = reading
    }

    /// The key of `part` of the frame `property` reports.
    fileprivate init(_ property: PropertyKey, part: FramePart, reading: @escaping (MemberValue) -> Value?) {
        self.property = property
        self.part = part
        self.reading = reading
    }
}

/// A frame's key, in the parent's coordinates, and the parts of it, each a key of its own.
///
///     Grid { tiles }
///         .samples(\.layoutFrame.width) { width in columns = max(1, Int(width / 240)) }
///         .samples(\.layoutFrame[in: .global], into: $window)
extension SampleKey where Value == Rect {
    /// The key of the frame `member` reports.
    init<Owner: WornContract>(frame member: ElementProperty<Owner, [Double]>, in space: CoordinateSpace = .parent) {
        self.init(member.token, part: FramePart(space: space)) { FrameReport(memberValue: $0)?.frame(in: space) }
    }

    /// The same frame in the coordinates of `space`: the window's, or from where content can safely sit. A rectangle
    /// that is no frame has one place, and its key stays as it is.
    public subscript(in space: CoordinateSpace) -> SampleKey<Rect> {
        guard part != nil else { return self }
        return SampleKey(property, part: FramePart(space: space)) { FrameReport(memberValue: $0)?.frame(in: space) }
    }

    /// How far its left edge stands from the origin.
    public var x: SampleKey<Double> { number(.x) }

    /// How far its top edge stands from the origin.
    public var y: SampleKey<Double> { number(.y) }

    /// How wide it is.
    public var width: SampleKey<Double> { number(.width) }

    /// How tall it is.
    public var height: SampleKey<Double> { number(.height) }

    private func number(_ number: FramePart.Number) -> SampleKey<Double> {
        let whole = reading
        guard let part else {
            // A rectangle that is no frame is told whole: its number is worked out as it is read.
            return SampleKey<Double>(property) { whole($0).map(number.of) }
        }
        return SampleKey<Double>(property, part: FramePart(space: part.space, number: number)) { whole($0).map(number.of) }
    }
}
