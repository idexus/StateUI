// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How a value the host animates lies on the image - one state channel on the
/// host however many controls wear it. Internal: an author reaches `MotionChannel`.
/// Design: docs/design/core/channels.md#the-channel-lanes
struct ChannelLanes<Value: ChannelValue>: CarriedValue {
    /// Where the value is; the host writes it every frame it moves.
    var value: Value

    /// Where it is going - the state's own value.
    var destination: Value

    /// How fast it is going: one signed number a lane, a second - the lanes as they lie, read through no value.
    /// Design: docs/design/core/channels.md#a-speed
    var velocity: [Double]

    /// The law an animation runs under (`LawLanes`).
    var law: MotionLaw

    /// The negative id a waiter is registered under, or nought for nobody.
    var completion: Double = 0

    /// How many times an animation on this value stopped - a counter, so two stops
    /// are two changes.
    var stopped: Double = 0

    /// A value standing still where it says, under the law its state resolves unless said.
    init(_ value: Value, law: MotionLaw = .inherited) {
        self.value = value
        self.destination = value
        self.velocity = ChannelLanes.still
        self.law = law
    }

    /// Every lane at nought - a speed before anything moved.
    static var still: [Double] { Array(repeating: 0, count: max(Value.lanes, 0)) }

    /// Brings `lanes` of the speed to rest.
    mutating func rest(_ lanes: [Int]) {
        for lane in lanes where velocity.indices.contains(lane) { velocity[lane] = 0 }
    }

    /// Every lane: value, destination, velocity, law, waiter, stops - a value that
    /// turns with the theme in the standard one.
    var carried: CarriedForm { carried(wearing: .standard) }

    /// And back, where the lane count is the one this type takes.
    init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == ChannelLanes.lanes else {
            return nil
        }

        let width = Value.lanes

        guard let value = Value(carried: .lanes(Array(lanes[0..<width]))),
              let destination = Value(carried: .lanes(Array(lanes[width..<(width * 2)])))
        else { return nil }

        self.value = value
        self.destination = destination
        self.velocity = Array(lanes[(width * 2)..<(width * 3)])
        self.law = LawLanes.motion(of: Array(lanes[(width * 3)..<(width * 3 + LawLanes.lanes)]))
        self.completion = lanes[width * 3 + LawLanes.lanes]
        self.stopped = lanes[width * 3 + LawLanes.lanes + 1]
    }

    /// Three of the value's widths, the law's three, and the waiter and the stops.
    static var lanes: Int { Value.lanes * 3 + LawLanes.lanes + 2 }

    /// Whatever the value it carries is in - an animated color is a color.
    static var moving: MotionValues { Value.moving }

    /// The numbers a value lies as in `theme` - an animated value's lanes.
    private static func numbers(of value: Value, in theme: ThemeInForce) -> [Double] {
        guard case .lanes(let lanes) = value.carried(in: theme) else {
            return Array(repeating: 0, count: Value.lanes)
        }

        return lanes
    }

    /// The lanes one group takes.
    static func range(of group: ChannelLaneGroup) -> Range<Int> {
        let width = Value.lanes

        switch group {
        case .value: return 0..<width
        case .destination: return width..<(width * 2)
        case .velocity: return (width * 2)..<(width * 3)
        case .law: return (width * 3)..<(width * 3 + LawLanes.lanes)
        case .completion: return (width * 3 + LawLanes.lanes)..<(width * 3 + LawLanes.lanes + 1)
        case .stopped: return (width * 3 + LawLanes.lanes + 1)..<(width * 3 + LawLanes.lanes + 2)
        }
    }

    /// The bits of one group's lanes - what a write that must be seen forces dirty.
    static func mask(of group: ChannelLaneGroup) -> UInt64 {
        range(of: group).reduce(into: UInt64(0)) { $0 |= CarriedImage.bit(of: $1) }
    }
}

/// One group of a channel's lanes - what a write, or a host's report, is about.
enum ChannelLaneGroup {
    case value
    case destination
    case velocity
    case law
    case completion
    case stopped
}

extension ChannelLanes: ThemedValue {
    /// Whether the value it carries turns with the theme - an animated color pair.
    var wearsTheTheme: Bool { (value as? any ThemedValue)?.wearsTheTheme ?? false }

    /// Every lane, the values laid in `theme`.
    func carried(wearing theme: ThemeInForce) -> CarriedForm {
        .lanes(
            ChannelLanes.numbers(of: value, in: theme)
                + ChannelLanes.numbers(of: destination, in: theme)
                + velocity
                + LawLanes.lanes(of: law)
                + [completion, stopped])
    }
}
