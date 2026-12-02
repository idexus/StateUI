// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a value must be to ride a state the host carries, and how the library's
// own values lie on the image.
// Design: docs/design/core/state.md#carried-state

/// A value that can ride a state - how it lies on the image, and back: a
/// `Rect` four lanes in the order it names its fields, a `String` its bytes.
///
/// A type of the application's own conforms to `LaneValue` - or `ChannelValue`, to
/// move on a channel - rather than to this protocol alone: text is `String`'s.
/// Design: docs/design/core/state.md#three-protocols-three-capabilities
public protocol CarriedValue: Equatable, Sendable {
    /// The value, as the image holds it.
    var carried: CarriedForm { get }

    /// The value that image stands for, or nil where it stands for none - a
    /// lane count that does not match, or text where numbers were expected.
    init?(carried: CarriedForm)

    /// How many lanes one value takes; nought for text, and
    /// `LaneCount.own` for a value as wide as whatever is on the state.
    static var lanes: Int { get }

    /// Which of a view's values this one is where the property alone cannot say - a
    /// color. Everything else answers nothing.
    static var moving: MotionValues { get }
}

extension CarriedValue {
    /// Nothing: the property this value drives says which group it is in.
    public static var moving: MotionValues { [] }
}

/// The lane counts that are not a count. This library's own.
enum LaneCount {
    /// A value as wide as the image holds - a run of placements; readers ask the bytes.
    static let own = -1
}

extension Double: LaneValue {
    /// One lane, which is the number itself.
    public var carried: CarriedForm { .lanes([self]) }

    /// And back, unchanged.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 1 else { return nil }

        self = lanes[0]
    }

    /// One.
    public static var lanes: Int { 1 }
}

extension Int: LaneValue {
    /// A whole number takes one lane, as itself.
    public var carried: CarriedForm { .lanes([crossing]) }

    /// The nearest whole number to what the lane holds, or nil where no `Int` holds it.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 1, let whole = Int(nearest: lanes[0]) else { return nil }

        self = whole
    }

    /// One.
    public static var lanes: Int { 1 }
}

extension Bool: LaneValue {
    /// Nought or one.
    public var carried: CarriedForm { .lanes([self ? 1 : 0]) }

    /// Anything but nought is true.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 1 else { return nil }

        self = lanes[0] != 0
    }

    /// One.
    public static var lanes: Int { 1 }

    /// A Boolean.
    public static var laneKind: LaneKind { .bool }
}

extension Point: LaneValue {
    /// Across, then down.
    public var carried: CarriedForm { .lanes([x, y]) }

    /// A point from those two lanes.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 2 else { return nil }

        self.init(x: lanes[0], y: lanes[1])
    }

    /// Two.
    public static var lanes: Int { 2 }
}

extension Rect: LaneValue {
    /// Left, top, width, height - the order the type names its own fields in.
    public var carried: CarriedForm { .lanes([x, y, width, height]) }

    /// A rectangle from those four lanes.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 4 else { return nil }

        self.init(x: lanes[0], y: lanes[1], width: lanes[2], height: lanes[3])
    }

    /// Four.
    public static var lanes: Int { 4 }
}

extension Insets: LaneValue {
    /// Start, top, end, bottom.
    public var carried: CarriedForm { .lanes([start, top, end, bottom]) }

    /// Insets from those four lanes.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 4 else { return nil }

        self.init(start: lanes[0], top: lanes[1], end: lanes[2], bottom: lanes[3])
    }

    /// Four.
    public static var lanes: Int { 4 }
}

extension Color: LaneValue {
    /// Red, green, blue and alpha, each from nought to one: a color pair's light
    /// half, the accent as the application's first. The state that carries a
    /// color lays it in the theme in force.
    public var carried: CarriedForm {
        .lanes(standingLanes(in: .standard))
    }

    /// The color in `theme` - a pair's half in force, the accent in force - as four
    /// lanes.
    func standingLanes(in theme: ThemeInForce) -> [Double] {
        let inDark = theme.isDark && dark != nil
        let chosen = inDark ? dark! : light
        let half = (inDark ? darkSystem : lightSystem).map { system in
            let color = theme.color(of: system).opacity(Double(chosen.alpha) / 255)
            return (theme.isDark ? color.dark : nil) ?? color.light
        } ?? chosen

        return [Double(half.red) / 255, Double(half.green) / 255, Double(half.blue) / 255, Double(half.alpha) / 255]
    }

    /// A color from those four lanes, each held to the range a channel has
    /// and rounded to the eight bits a channel is kept in.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 4 else { return nil }

        func channel(_ value: Double) -> UInt8 {
            value.isNaN ? 0 : UInt8(min(max((value * 255).rounded(), 0), 255))
        }

        self.init(Rgba(
            red: channel(lanes[0]),
            green: channel(lanes[1]),
            blue: channel(lanes[2]),
            alpha: channel(lanes[3])))
    }

    /// Four.
    public static var lanes: Int { 4 }

    /// A color, which is what only the value can say.
    public static var moving: MotionValues { .color }

    /// A color.
    public static var laneKind: LaneKind { .color }
}

extension String: CarriedValue {
    /// Its own bytes.
    public var carried: CarriedForm { .string(self) }

    /// The text, where that is what the image held.
    public init?(carried: CarriedForm) {
        guard case .string(let text) = carried else { return nil }

        self = text
    }

    /// None: text is dirty or it is not.
    public static var lanes: Int { 0 }
}

extension Color: ThemedValue {
    /// A pair, or the accent.
    var wearsTheTheme: Bool { dark != nil || lightSystem != nil || darkSystem != nil }

    /// The half in force, the accent in force.
    func carried(wearing theme: ThemeInForce) -> CarriedForm {
        .lanes(standingLanes(in: theme))
    }
}
