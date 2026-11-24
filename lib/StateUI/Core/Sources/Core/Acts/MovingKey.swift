// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One property a movement may be sent to, with the type of its value: what a
/// key of `PresentationKeys` answers. It is made of a member its contract
/// declares as moving, and of no other:
///
///     MovingKey(RatingBarContract.rating)
public struct MovingKey<Value: HostRepresentable>: Sendable {
    /// The property it names.
    let property: Prop

    /// Which group of a view's values it is, where its value cannot say.
    let moves: MotionValues

    /// Whether an element of a contract wears it, said once where it does not.
    let isWorn: @MainActor @Sendable ((any ElementContract.Type)?) -> Bool

    /// The key of `member`.
    ///
    /// - Parameter member: a property declared `MovingProperty`, written with
    ///   its contract.
    public init<Owner: WornContract>(_ member: MovingProperty<Owner, Value>) {
        property = member.token
        moves = member.moves
        isWorn = { Wearing.takes($0, member) }
    }
}
