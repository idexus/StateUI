// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The sizing a user committed for one workspace branch by moving one of its dividers.
@_spi(Host) public struct SplitBranchAdjustment: Equatable, Sendable, HostRepresentable {
    /// The branch whose children were resized.
    public let branch: SplitNodeID
    /// The branch's children, in order, when the adjustment began.
    public let children: [SplitNodeID]
    /// The adjusted children; a child left out keeps its declared length.
    public let slots: [SplitNodeAdjustment]
    /// The share left at the end after dragging constrained children.
    public let slackWeight: Double

    /// Creates the result of a completed divider adjustment.
    public init(branch: SplitNodeID, children: [SplitNodeID], slots: [SplitNodeAdjustment], slackWeight: Double) {
        self.branch = branch
        self.children = children
        self.slots = slots
        self.slackWeight = slackWeight
    }

    /// The branch, its children, the adjusted slots and the trailing share.
    public var memberValue: MemberValue {
        .values([branch.memberValue, .values(children.map(\.memberValue)), slots.memberValue, .number(slackWeight)])
    }

    /// Reads one adjustment; a repeated child or a slot outside the children is refused.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 4, let branch = SplitNodeID(memberValue: parts[0]),
              let words = parts[1].values else { return nil }
        let children = words.compactMap(SplitNodeID.init(memberValue:))
        guard children.count == words.count, Set(children).count == children.count,
              let slots = [SplitNodeAdjustment](memberValue: parts[2]),
              Set(slots.map(\.node)).count == slots.count, slots.allSatisfy({ children.contains($0.node) }),
              case .number(let slack) = parts[3], slack.isFinite && slack >= 0 else { return nil }
        self.init(branch: branch, children: children, slots: slots, slackWeight: slack)
    }
}
