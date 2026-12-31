// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The sizing a user committed for a split view by moving one of its dividers, with the panels it was made against.
@_spi(Host) public struct SplitViewAdjustment: Equatable, Sendable, HostRepresentable {
    /// The split's panels, in order, when the adjustment began.
    public let panels: [ElementID]
    /// The adjusted axis's sizes and trailing share.
    public let adjustment: SplitAdjustment

    /// Creates the result of a completed divider adjustment.
    public init(panels: [ElementID], adjustment: SplitAdjustment) {
        self.panels = panels
        self.adjustment = adjustment
    }

    /// The panels, then the adjustment.
    public var memberValue: MemberValue { .values([.values(panels.map(\.memberValue)), adjustment.memberValue]) }

    /// Reads one adjustment; a repeated panel or a size outside the panels is refused.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 2, let words = parts[0].values,
              let adjustment = SplitAdjustment(memberValue: parts[1]) else { return nil }
        let panels = words.compactMap(ElementID.init(memberValue:))
        guard panels.count == words.count, Set(panels).count == panels.count,
              adjustment.sizes.allSatisfy({ panels.contains($0.element) }) else { return nil }
        self.init(panels: panels, adjustment: adjustment)
    }
}
