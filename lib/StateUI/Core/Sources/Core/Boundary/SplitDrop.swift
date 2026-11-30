// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the hand carries and where it would let go of it in a workspace.
@_spi(Host) public struct SplitDrop: Equatable, Sendable, HostRepresentable {
    /// The tab or group being carried.
    public let source: SplitSource
    /// Where it would go.
    public let target: SplitTarget

    /// Names a carried source and its destination.
    public init(source: SplitSource, target: SplitTarget) {
        self.source = source
        self.target = target
    }

    /// The source, then the target, each as its kind and identities.
    public var memberValue: MemberValue {
        let from: MemberValue = switch source {
        case .tab(let tab): .values([.enumeration(0), tab.memberValue])
        case .node(let node): .values([.enumeration(1), node.memberValue])
        }
        let to: MemberValue = switch target {
        case let .group(group, before): .values([.enumeration(0), group.memberValue, before?.memberValue ?? .nothing])
        case let .edge(node, edge): .values([.enumeration(1), node.memberValue, .enumeration(edge.code)])
        case let .regionEdge(region, edge): .values([.enumeration(2), .number(Double(region.rawValue)), .enumeration(edge.code)])
        case let .between(split, first, second): .values([.enumeration(3), split.memberValue, first.memberValue, second.memberValue])
        }
        return .values([from, to])
    }

    /// Reads a complete source and target.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 2, let from = parts[0].values, from.count == 2,
              case .enumeration(let kind) = from[0], let to = parts[1].values, let head = to.first,
              case .enumeration(let place) = head else { return nil }
        switch kind {
        case 0: guard let tab = SplitTabID(memberValue: from[1]) else { return nil }; source = .tab(tab)
        case 1: guard let node = SplitNodeID(memberValue: from[1]) else { return nil }; source = .node(node)
        default: return nil
        }
        switch (place, to.count) {
        case (0, 3):
            guard let group = SplitNodeID(memberValue: to[1]) else { return nil }
            let before = to[2] == .nothing ? nil : SplitTabID(memberValue: to[2])
            if to[2] != .nothing && before == nil { return nil }
            target = .group(group, before: before)
        case (1, 3):
            guard let node = SplitNodeID(memberValue: to[1]), case .enumeration(let code) = to[2],
                  let edge = SplitEdge(code: code) else { return nil }
            target = .edge(of: node, edge)
        case (2, 3):
            guard case .number(let raw) = to[1], let region = UInt64(exactly: raw), case .enumeration(let code) = to[2],
                  let edge = SplitEdge(code: code) else { return nil }
            target = .regionEdge(SplitRegionID(rawValue: region), edge)
        case (3, 4):
            guard let split = SplitNodeID(memberValue: to[1]), let first = SplitNodeID(memberValue: to[2]),
                  let second = SplitNodeID(memberValue: to[3]) else { return nil }
            target = .between(split: split, first: first, second: second)
        default: return nil
        }
    }
}

extension SplitEdge {
    var code: Int32 {
        switch self {
        case .start: 0
        case .end: 1
        case .top: 2
        case .bottom: 3
        }
    }

    init?(code: Int32) {
        switch code {
        case 0: self = .start
        case 1: self = .end
        case 2: self = .top
        case 3: self = .bottom
        default: return nil
        }
    }
}
