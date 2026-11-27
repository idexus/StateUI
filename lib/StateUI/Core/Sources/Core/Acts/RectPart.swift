// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One number of a rectangle a property holds, read by a key of its own - `\.layoutFrame.width`: a reading of
/// it is delivered as that number changes, and another number is another reading.
/// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows
enum RectPart: Equatable {
    case x, y, width, height

    /// That number of `rect`.
    func number(of rect: Rect) -> Double {
        switch self {
        case .x: rect.x
        case .y: rect.y
        case .width: rect.width
        case .height: rect.height
        }
    }

    /// That number of the rectangle `held` is; nil where it is none.
    func of(_ held: MemberValue) -> MemberValue? {
        Rect(memberValue: held).map { .number(number(of: $0)) }
    }
}
