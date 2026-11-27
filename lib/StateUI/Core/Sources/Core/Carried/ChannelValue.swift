// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A value a channel can carry - a `LaneValue` the host can animate lane by
/// lane, which says nothing more than that it has a half way:
///
///     extension Temperature: ChannelValue {}
///
/// `$x.motionChannel` exists on a binding to one, `.motionLaw(_:for:)` is declared
/// for one, and a driven property animates one. Text, whole numbers and truth values
/// have no half way and are not `ChannelValue`, so asking for their channel does not
/// compile.
///
/// How fast one goes is its `Velocity`: signed amounts a second, one for each
/// lane. A number's is a number, a point's a point, a rectangle's a rectangle
/// and insets' are insets; a color's is `[Double]` - red, green, blue, alpha -
/// since a channel falling at two a second is no color, and so is the speed of
/// a type of the application's unless it names another.
/// Design: docs/design/core/channels.md#a-speed
public protocol ChannelValue: LaneValue {
    /// How fast a value of this type goes: signed amounts a second.
    associatedtype Velocity: Equatable & Sendable = [Double]

    /// The speed `lanes` say: one number a lane, in the order the value's own
    /// lanes lie, each signed and a second.
    static func velocity(lanes: [Double]) -> Velocity

    /// `velocity` as one number a lane, in the order the value's own lanes
    /// lie, each signed and a second.
    static func velocityLanes(_ velocity: Velocity) -> [Double]
}

extension ChannelValue where Velocity == [Double] {
    /// The numbers themselves.
    public static func velocity(lanes: [Double]) -> [Double] { lanes }

    /// The numbers themselves.
    public static func velocityLanes(_ velocity: [Double]) -> [Double] { velocity }
}

extension Double: ChannelValue {
    /// A number a second.
    public typealias Velocity = Double

    /// That one number.
    public static func velocity(lanes: [Double]) -> Double { lanes.first ?? 0 }

    /// That one number.
    public static func velocityLanes(_ velocity: Double) -> [Double] { [velocity] }
}

extension Point: ChannelValue {
    /// Across and down, each a second.
    public typealias Velocity = Point

    /// Across, then down.
    public static func velocity(lanes: [Double]) -> Point {
        lanes.count == 2 ? Point(x: lanes[0], y: lanes[1]) : Point(x: 0, y: 0)
    }

    /// Across, then down.
    public static func velocityLanes(_ velocity: Point) -> [Double] { [velocity.x, velocity.y] }
}

extension Rect: ChannelValue {
    /// How fast each of its four numbers goes: a width shrinking is a negative one.
    public typealias Velocity = Rect

    /// Left, top, width, height.
    public static func velocity(lanes: [Double]) -> Rect {
        lanes.count == 4
            ? Rect(x: lanes[0], y: lanes[1], width: lanes[2], height: lanes[3]) : Rect(x: 0, y: 0, width: 0, height: 0)
    }

    /// Left, top, width, height.
    public static func velocityLanes(_ velocity: Rect) -> [Double] {
        [velocity.x, velocity.y, velocity.width, velocity.height]
    }
}

extension Insets: ChannelValue {
    /// How fast each edge goes: one going in is a negative one.
    public typealias Velocity = Insets

    /// Start, top, end, bottom.
    public static func velocity(lanes: [Double]) -> Insets {
        lanes.count == 4 ? Insets(start: lanes[0], top: lanes[1], end: lanes[2], bottom: lanes[3]) : Insets(0)
    }

    /// Start, top, end, bottom.
    public static func velocityLanes(_ velocity: Insets) -> [Double] {
        [velocity.start, velocity.top, velocity.end, velocity.bottom]
    }
}

extension Color: ChannelValue {}
