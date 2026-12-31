// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension PathGeometry: HostRepresentable {
    /// The ordered segments. Only the coordinates, radii and rotation interpolate.
    public var memberValue: MemberValue {
        segments.isEmpty ? .nothing : .values(segments.map(\.record))
    }

    /// Reads a complete outline beginning with a move. A malformed segment rejects the whole outline.
    public init?(memberValue: MemberValue) {
        guard let records = memberValue.values else { return nil }
        var segments: [Segment] = []
        segments.reserveCapacity(records.count)
        for record in records {
            guard let segment = Segment(record) else { return nil }
            if segment == .close, segments.last == .close { return nil }
            segments.append(segment)
        }
        guard case .move? = segments.first else { return nil }
        self.init(segments: segments)
    }
}

private extension PathGeometry.Segment {
    enum Kind: Int32 {
        case move = 0, line = 1, cubic = 2, quadratic = 3, close = 4, arc = 5
    }

    var record: MemberValue {
        func points(_ kind: Kind, _ numbers: [Double]) -> MemberValue {
            .values([.enumeration(kind.rawValue), .numbers(numbers)])
        }
        switch self {
        case .move(let p): return points(.move, [p.x, p.y])
        case .line(let p): return points(.line, [p.x, p.y])
        case .quadratic(let c, let p): return points(.quadratic, [c.x, c.y, p.x, p.y])
        case .cubic(let a, let b, let p): return points(.cubic, [a.x, a.y, b.x, b.y, p.x, p.y])
        case .arc(let radii, let angle, let size, let sweep, let p):
            return .values([
                .enumeration(Kind.arc.rawValue), .numbers([radii.width, radii.height, angle, p.x, p.y]),
                .enumeration(size.rawValue), .enumeration(sweep.rawValue),
            ])
        case .close: return .values([.enumeration(Kind.close.rawValue)])
        }
    }

    init?(_ record: MemberValue) {
        guard let parts = record.values, let raw = parts.first?.enumeration, let kind = Kind(rawValue: raw) else { return nil }
        if kind == .close {
            guard parts.count == 1 else { return nil }
            self = .close
            return
        }
        guard parts.count == (kind == .arc ? 4 : 2), let n = parts[1].numbers, n.allSatisfy(\.isFinite) else { return nil }
        func point(_ i: Int) -> Point { Point(x: n[i], y: n[i + 1]) }
        switch (kind, n.count) {
        case (.move, 2): self = .move(point(0))
        case (.line, 2): self = .line(point(0))
        case (.quadratic, 4): self = .quadratic(point(0), point(2))
        case (.cubic, 6): self = .cubic(point(0), point(2), point(4))
        case (.arc, 5):
            guard let size = parts[2].enumeration.flatMap(PathGeometry.ArcSize.init(rawValue:)),
                  let sweep = parts[3].enumeration.flatMap(PathGeometry.Sweep.init(rawValue:))
            else { return nil }
            self = .arc(Size(width: abs(n[0]), height: abs(n[1])), n[2], size, sweep, point(3))
        default: return nil
        }
    }
}
