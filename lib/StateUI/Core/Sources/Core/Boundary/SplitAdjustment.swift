// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The committed sizing of a split along one axis.
@_spi(Host) public struct SplitAdjustment: Equatable, Sendable, HostRepresentable {
    /// The axis whose sizing was adjusted.
    public let orientation: Orientation
    /// The adjusted sizes in the order of the panels.
    public let sizes: [SplitElementAdjustment]
    /// The share left at the end after dragging constrained panels.
    public let slackWeight: Double

    /// Creates the result of a completed divider adjustment.
    public init(orientation: Orientation, sizes: [SplitElementAdjustment], slackWeight: Double) {
        self.orientation = orientation
        self.sizes = sizes
        self.slackWeight = slackWeight
    }

    /// The axis, the adjusted sizes and the share held by trailing space.
    public var memberValue: MemberValue {
        .values([orientation.memberValue, sizes.memberValue, .number(slackWeight)])
    }

    /// Reads one complete adjustment; repeated identities and invalid weights are refused.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 3,
              let axis = Orientation(memberValue: parts[0]),
              let sizes = [SplitElementAdjustment](memberValue: parts[1]),
              Set(sizes.map(\.element)).count == sizes.count,
              case .number(let slack) = parts[2], slack.isFinite && slack >= 0 else { return nil }
        self.init(orientation: axis, sizes: sizes, slackWeight: slack)
    }
}
