// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Which groups of a view's values a motion applies to.
///
/// A motion written on a view applies to all of them unless it names some:
///
///     VStack { … }
///         .motionLaw(.spring(response: .milliseconds(240)))
///         .motionLaw(.none, .size)
///
/// The stack's children move to their new places on a spring and take their
/// new size at once. A property in none of the groups follows the plain
/// `.motionLaw(_:)` and `.all`. Control states, showing and hiding, and a
/// child's placement follow the plain `.motionLaw(_:)` too, and a law naming
/// `.place`, `.width` or `.height` can snap those parts of a placement alone.
///
/// Design: docs/design/types/motion.md#groups-of-values
public struct MotionValues: OptionSet, Sendable {
    /// The members this set holds.
    public let rawValue: Int

    /// A set from its members' bits, which is what an OptionSet is made of.
    ///
    /// - Parameter rawValue: the bits.
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// How see-through the view is: `.opacity`.
    public static let opacity = MotionValues(rawValue: 1 << 0)

    /// Every color it wears - a background, a text color, a track, a thumb -
    /// known from the value itself.
    public static let color = MotionValues(rawValue: 1 << 1)

    /// How wide it is: `.width`, `.minimumWidth`, `.maximumWidth`, and on a
    /// layout the widths it gives its children.
    public static let width = MotionValues(rawValue: 1 << 2)

    /// How tall it is: `.height`, `.minimumHeight`, `.maximumHeight`, and on a
    /// layout the heights it gives its children.
    public static let height = MotionValues(rawValue: 1 << 3)

    /// Both dimensions: `.width` and `.height`.
    public static let size: MotionValues = [.width, .height]

    /// Its path geometry and how its outline is drawn: `.cornerRadius` and `.lineWidth`.
    public static let shape = MotionValues(rawValue: 1 << 8)

    /// Where it sits: the place its layout gives it, and `.translationX` or
    /// `.translationY`.
    public static let place = MotionValues(rawValue: 1 << 4)

    /// How it is turned and how big it is DRAWN, which is not how big it is:
    /// `.scale`, `.scaleX`, `.scaleY`, `.rotation`, `.rotationX`, `.rotationY`,
    /// `.pivotX` and `.pivotY`.
    public static let transform = MotionValues(rawValue: 1 << 5)

    /// The room it keeps around and inside itself: `.padding`, `.margin`,
    /// `.spacing`, `.rowSpacing` and `.columnSpacing`.
    public static let spacing = MotionValues(rawValue: 1 << 6)

    /// How its words are set: `.fontSize`, `.lineHeight` and
    /// `.letterSpacing`.
    public static let text = MotionValues(rawValue: 1 << 7)

    /// Everything a view has, which is what a motion applies to unless it says
    /// otherwise.
    public static let all = MotionValues(rawValue: ~0)
}
