// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A place that jumps as its room moves by itself, which travels where a place following its room stands at once.
/// Design: docs/design/host/motion.md#a-place-jumping-as-its-room-moves
enum PlaceJump {
    /// How much further than its room a place moves before it jumps.
    static let tolerance = 0.5

    /// The step of a room on an axis past which every place it moves travels: a window maximized, not a hand.
    static let bigStep = 100.0

    /// Whether a place moved from `before` to `after` as its room moved by `room` travels there.
    static func jumps(from before: Rect, to after: Rect, as room: Size) -> Bool {
        if abs(room.width) > bigStep || abs(room.height) > bigStep {
            return abs(after.x - before.x) > tolerance || abs(after.width - before.width) > tolerance
                || abs(after.y - before.y) > tolerance || abs(after.height - before.height) > tolerance
        }
        let (across, down) = (abs(room.width) + tolerance, abs(room.height) + tolerance)
        return abs(after.x - before.x) > across || abs(after.width - before.width) > across
            || abs(after.y - before.y) > down || abs(after.height - before.height) > down
    }
}
