// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a child's words stand while its box travels: laid out once for where the box is bound, standing in the box
/// as it stands that frame by their anchor, the box cutting what stands past it - the same on every host.
/// Design: docs/design/host/motion.md#words-on-the-way
@_spi(Host) public enum WordsOnTheWay {
    /// The point of its box words stand by, across and down: 0 at the start, a half in the middle, 1 at the end.
    public struct Anchor: Equatable, Sendable {
        /// Where across the box: 0 at its start, a half in its middle, 1 at its end.
        public var across: Double
        /// Where down the box: 0 at its top, a half in its middle, 1 at its foot.
        public var down: Double

        /// The point `across` and `down` its box.
        public init(across: Double, down: Double) {
            (self.across, self.down) = (across, down)
        }

        /// The box's middle, where a button's words stand.
        public static let middle = Anchor(across: 0.5, down: 0.5)
    }

    /// The point of a box words of `alignment` stand by: 0 at its start, a half at its middle, 1 at its end - the start
    /// its left, or its right where the words read right to left.
    public static func anchor(_ alignment: TextAlignment, direction: LayoutDirection) -> Double {
        let along: Double = switch alignment {
        case .start: 0
        case .center: 0.5
        case .end: 1
        }
        return direction == .rightToLeft ? 1 - along : along
    }

    /// The words' frame in the box's own coordinates: their laid-out size `words`, standing at `anchor` of the room
    /// the box leaves them on each axis - past its edges where they are larger, which the box cuts.
    public static func frame(box: Size, words: Size, anchor: Anchor) -> Rect {
        Rect(
            x: anchor.across * (box.width - words.width), y: anchor.down * (box.height - words.height),
            width: words.width, height: words.height)
    }
}
