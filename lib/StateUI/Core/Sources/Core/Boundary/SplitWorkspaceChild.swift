// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One child of a workspace branch: its declared length and bounds, a user's adjustment, and the group or branch it is.
@_spi(Host) public struct SplitWorkspaceChild: Equatable, Sendable, HostRepresentable {
    /// The child's identity, which a divider adjustment names.
    public let node: SplitNodeID
    /// The declared length along the branch's axis.
    public let length: GridLength
    /// The least extent along the axis.
    public let minimum: Double
    /// The greatest extent along the axis, if bounded.
    public let maximum: Double?
    /// The length a divider chose, if any.
    public let adjusted: GridLength?
    /// The group or branch it is.
    public let content: SplitWorkspaceNode

    /// Creates a child.
    public init(node: SplitNodeID, length: GridLength, minimum: Double, maximum: Double?, adjusted: GridLength?,
                content: SplitWorkspaceNode) {
        self.node = node
        self.length = length
        self.minimum = minimum
        self.maximum = maximum
        self.adjusted = adjusted
        self.content = content
    }

    /// The identity, the lengths and bounds, then the content.
    public var memberValue: MemberValue {
        .values([node.memberValue, length.memberValue, .number(minimum), maximum.map(MemberValue.number) ?? .nothing,
                 adjusted?.memberValue ?? .nothing, content.memberValue])
    }

    /// Reads a child with consistent bounds and an adjustment its declaration admits.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 6, let node = SplitNodeID(memberValue: parts[0]),
              let length = GridLength(memberValue: parts[1]), case .number(let minimum) = parts[2],
              minimum.isFinite && minimum >= 0, let content = SplitWorkspaceNode(memberValue: parts[5]) else { return nil }
        var maximum: Double?
        if case .number(let bound) = parts[3] {
            guard bound.isFinite && bound >= minimum else { return nil }
            maximum = bound
        } else if parts[3] != .nothing { return nil }
        var adjusted: GridLength?
        if parts[4] != .nothing {
            guard let value = GridLength(memberValue: parts[4]), value.adjusts(length) else { return nil }
            adjusted = value
        }
        self.init(node: node, length: length, minimum: minimum, maximum: maximum, adjusted: adjusted, content: content)
    }
}
