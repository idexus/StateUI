// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A material on a state the host carries: its kind, then what it is made of,
// each color as it stands - the half in force of every pair in it.
// Design: docs/design/core/state.md#a-material-on-a-carried-state

extension Material: LaneValue {
    /// The material as lanes: its kind - 0 none, 1 a color, 2 a gradient, 3 a
    /// blur, 4 glass - then what that kind is made of, each color in the standard
    /// theme. The state that carries a material lays it in the theme in force.
    public var carried: CarriedForm {
        .lanes(standingLanes(in: .standard))
    }

    /// The material back from its lanes; a pair's half that is none is a pair
    /// of none.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, let value = Self.memberValue(lanes: lanes) else { return nil }
        guard value != .nothing else {
            self.init(light: nil, dark: nil)
            return
        }
        self.init(memberValue: value)
    }

    /// As wide as the material is.
    public static var lanes: Int { LaneCount.own }

    /// A material.
    public static var laneKind: LaneKind { .material }

    /// The lanes of the material in `theme`.
    private func standingLanes(in theme: ThemeInForce) -> [Double] {
        switch kind {
        case .color(let color):
            return [1] + color.standingLanes(in: theme)
        case .gradient(let brush):
            return [2, Double(brush.kind.rawValue), Double(brush.geometry.count)] + brush.geometry
                + brush.stops.flatMap { [$0.offset] + $0.color.standingLanes(in: theme) }
        case .blur(let blur):
            return [3, Double(blur.thickness.rawValue)] + Self.lanes(tint: blur.tint, in: theme)
                + blur.thickness.standIn.standingLanes(in: theme)
        case .glass(let glass):
            return [4, Double(glass.clarity.rawValue), glass.isInteractive ? 1 : 0] + Self.lanes(tint: glass.tint, in: theme)
                + glass.fallback.standIn.standingLanes(in: theme)
        case .pair(let light, let dark):
            let half = theme.scheme == .dark ? dark : light
            return half?.standingLanes(in: theme) ?? [0]
        }
    }

    /// A tint as five lanes: whether there is one, then its color.
    private static func lanes(tint: Color?, in theme: ThemeInForce) -> [Double] {
        tint.map { [1] + $0.standingLanes(in: theme) } ?? [0, 0, 0, 0, 0]
    }

    /// The value a host reads the lanes as - the material's own, its stand-in
    /// the one laid; nil for lanes that are no material.
    @_spi(Host) public static func memberValue(lanes: [Double]) -> MemberValue? {
        var at = 0
        func next() -> Double? {
            guard at < lanes.count else { return nil }
            defer { at += 1 }
            return lanes[at]
        }
        func color() -> MemberValue? {
            guard at + 4 <= lanes.count else { return nil }
            defer { at += 4 }
            return Color(carried: .lanes(Array(lanes[at..<at + 4])))?.memberValue
        }
        func tint() -> MemberValue? {
            guard let has = next(), let color = color() else { return nil }
            return has != 0 ? color : .nothing
        }
        // A number standing for a whole one: nil for one that is none, or past what the type holds.
        func whole(_ lane: Double?) -> Int32? {
            lane.flatMap { Int32(exactly: $0.rounded()) }
        }

        switch whole(next()) {
        case 0:
            return .nothing
        case 1:
            return color()
        case 2:
            guard let brush = whole(next()), let counted = whole(next()), counted >= 0,
                  Int(counted) <= lanes.count - at
            else { return nil }
            let count = Int(counted)
            var values: [MemberValue] = [.enumeration(brush), .numbers(Array(lanes[at..<at + count]))]
            at += count
            while at < lanes.count {
                guard let offset = next(), let color = color() else { return nil }
                values += [.number(offset), color]
            }
            return .values(values)
        case 3:
            guard let raw = whole(next()), let thickness = Blur.Thickness(rawValue: raw),
                  let tint = tint(), let standIn = color()
            else { return nil }
            return .values([.enumeration(4), thickness.memberValue, tint, standIn])
        case 4:
            guard let raw = whole(next()), let clarity = Glass.Clarity(rawValue: raw),
                  let interactive = next(), let tint = tint(), let standIn = color()
            else { return nil }
            let fallback = Glass(clarity: clarity, tint: nil, isInteractive: false).fallback
            return .values([
                .enumeration(5), clarity.memberValue, tint, .bool(interactive != 0), fallback.memberValue, standIn,
            ])
        default:
            return nil
        }
    }
}

extension Material: ThemedValue {
    /// Whether any part of it turns with the theme or the accent: a pair, a
    /// color that does, or a blur or glass - whose stand-in is the theme's.
    var wearsTheTheme: Bool {
        switch kind {
        case .color(let color): color.wearsTheTheme
        case .gradient(let brush): brush.stops.contains { $0.color.wearsTheTheme }
        case .blur, .glass, .pair: true
        }
    }

    /// Each pair's half in force, each color in force.
    func carried(wearing theme: ThemeInForce) -> CarriedForm {
        .lanes(standingLanes(in: theme))
    }
}
