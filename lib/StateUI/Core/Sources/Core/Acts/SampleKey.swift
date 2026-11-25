// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One property of a view as it is read while the host shows it, with the
/// type of its value: what a key of `PresentationKeys` answers, and what
/// `samples(_:)` takes.
///
///     SampleKey(RatingBarContract.rating)
public struct SampleKey<Value> {
    /// The property it names.
    let property: Prop

    /// The value read back from what the property holds, as a host shows it; nil where it is no such value.
    let reading: (PropValue) -> Value?

    /// The key of `member`.
    ///
    /// - Parameter member: a property, written with its contract.
    public init<Owner: WornContract>(_ member: ElementProperty<Owner, Value>) where Value: HostRepresentable {
        property = member.token
        reading = { Value(propValue: $0) }
    }

    /// The key of `member` for a value read in a type of its own, as `shown` makes it of what the member holds: a
    /// layout's parameters, held a number an axis.
    init<Owner: WornContract, Held: HostRepresentable>(
        _ member: ElementProperty<Owner, Held>, shown: @escaping (Held) -> Value?
    ) {
        property = member.token
        reading = { Held(propValue: $0).flatMap(shown) }
    }
}
