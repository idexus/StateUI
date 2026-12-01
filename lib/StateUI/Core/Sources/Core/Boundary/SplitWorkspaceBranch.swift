// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A row or column of a workspace surface and the divider between each pair of its children.
@_spi(Host) public struct SplitWorkspaceBranch: Equatable, Sendable, HostRepresentable {
    /// The branch's identity in its layout.
    public let node: SplitNodeID
    /// The axis along which the children stand.
    public let orientation: Orientation
    /// The children in logical order.
    public let children: [SplitWorkspaceChild]
    /// The divider after each child but the last; in a preview, a branch a drop would make has none yet.
    public let dividers: [ElementID?]
    /// The share left at the end after a user dragged constrained children.
    public let slackWeight: Double

    /// Creates a branch; it has one divider fewer than children.
    public init(node: SplitNodeID, orientation: Orientation, children: [SplitWorkspaceChild], dividers: [ElementID?], slackWeight: Double) {
        self.node = node
        self.orientation = orientation
        self.children = children
        self.dividers = dividers
        self.slackWeight = slackWeight
    }

    /// The identity, the axis, the children, the dividers and the trailing share.
    public var memberValue: MemberValue {
        .values([node.memberValue, orientation.memberValue, children.memberValue, .values(dividers.map { $0?.memberValue ?? .nothing }),
                 .number(slackWeight)])
    }

    /// Reads a branch with at least two children and a divider between each pair.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 5, let node = SplitNodeID(memberValue: parts[0]),
              let axis = Orientation(memberValue: parts[1]), let children = [SplitWorkspaceChild](memberValue: parts[2]),
              children.count >= 2, let words = parts[3].values, words.count == children.count - 1,
              case .number(let slack) = parts[4], slack.isFinite && slack >= 0 else { return nil }
        var dividers: [ElementID?] = []
        for word in words {
            if word == .nothing { dividers.append(nil); continue }
            guard let id = ElementID(memberValue: word) else { return nil }
            dividers.append(id)
        }
        self.init(node: node, orientation: axis, children: children, dividers: dividers, slackWeight: slack)
    }
}
