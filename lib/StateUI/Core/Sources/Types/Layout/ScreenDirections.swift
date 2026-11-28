// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A flag set, its bits numbered by StateUI: append a flag, never insert one.
// Design: docs/design/types/vocabularies.md#flag-sets-carry-bits

/// Which ways a view listens for a swipe.
///
///     Text("Card").onSwiped(directions: [.left, .right]) { direction in … }
public struct ScreenDirections: OptionSet, Sendable {
    /// The direction bits.
    public let rawValue: Int32

    /// From the raw bits. `.left`, `[.left, .right]` and `.all` are the ordinary
    /// way in.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// The one way `direction` goes.
    public init(_ direction: ScreenDirection) {
        self.init(rawValue: direction.rawValue)
    }

    /// A swipe towards the right edge.
    public static let right = ScreenDirections(.right)

    /// A swipe towards the left edge.
    public static let left = ScreenDirections(.left)

    /// A swipe towards the top edge.
    public static let up = ScreenDirections(.up)

    /// A swipe towards the bottom edge.
    public static let down = ScreenDirections(.down)

    /// Every direction - what a view listens for unless it says otherwise.
    public static let all: ScreenDirections = [.left, .right, .up, .down]

    /// Whether a swipe that went `direction` is one of these.
    public func contains(_ direction: ScreenDirection) -> Bool {
        contains(ScreenDirections(direction))
    }
}

extension ScreenDirections: HostRepresentable {}
