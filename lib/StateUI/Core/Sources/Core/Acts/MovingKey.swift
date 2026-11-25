// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One property that is read as the host shows it, with the type of its
/// value: what a key of `PresentationKeys` answers. It is made of a member
/// its contract declares as moving, and of no other:
///
///     MovingKey(RatingBarContract.rating)
public struct MovingKey<Value> {
    /// The property it names.
    let property: Prop

    /// Which group of a view's values it is, where its value cannot say.
    let moves: MotionValues

    /// Whether an element of a contract wears it, said once where it does not.
    let isWorn: @MainActor @Sendable ((any ElementContract.Type)?) -> Bool

    /// The value as the property holds it.
    let crossing: (Value) -> PropValue

    /// The value read back from what the property holds, as a host shows it; nil where it is no such value.
    let reading: (PropValue) -> Value?

    /// The key of `member`.
    ///
    /// - Parameter member: a property declared `MovingProperty`, written with
    ///   its contract.
    public init<Owner: WornContract>(_ member: MovingProperty<Owner, Value>) where Value: HostRepresentable {
        property = member.token
        moves = member.moves
        isWorn = Self.wearing(member)
        crossing = { $0.propValue }
        reading = { Value(propValue: $0) }
    }

    /// Whether an element's contract takes `member`, asked of the member with its value's type put aside.
    private static func wearing(
        _ member: any KeyedMember & Sendable
    ) -> @MainActor @Sendable ((any ElementContract.Type)?) -> Bool {
        { Wearing.takes($0, member) }
    }

    /// The key of `member` for a value written in a type of its own, which the member holds as `held` says and
    /// which `shown` reads back: a layout's parameters, held a number an axis.
    init<Owner: WornContract, Held: HostRepresentable>(
        _ member: MovingProperty<Owner, Held>, held: @escaping (Value) -> Held, shown: @escaping (Held) -> Value?
    ) {
        property = member.token
        moves = member.moves
        isWorn = Self.wearing(member)
        crossing = { held($0).propValue }
        reading = { Held(propValue: $0).flatMap(shown) }
    }
}
