// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a key reads of a frame a host reports - in which coordinates, and one number of it or the whole: a reading is
/// delivered as that changes, and another part is another reading.
/// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows
struct FramePart: Equatable {
    /// The coordinates read.
    var space = CoordinateSpace.parent

    /// The number of the rectangle read; nil for the whole.
    var number: Number?

    /// One number of a rectangle.
    enum Number: Equatable {
        case x, y, width, height

        /// That number of `rect`.
        func of(_ rect: Rect) -> Double {
            switch self {
            case .x: rect.x
            case .y: rect.y
            case .width: rect.width
            case .height: rect.height
            }
        }
    }

    /// That part of the frame `held` reports; nil where it reports none.
    func of(_ held: MemberValue) -> MemberValue? {
        guard let rect = FrameReport(memberValue: held)?.frame(in: space) else { return nil }
        return number.map { .number($0.of(rect)) } ?? rect.memberValue
    }
}
