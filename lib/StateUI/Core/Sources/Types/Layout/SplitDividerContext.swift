// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The current appearance of a divider, supplied to `SplitView.divider(_:)`.
public struct SplitDividerContext: Equatable, Sendable, HostRepresentable {
    /// The direction the divider itself runs. A horizontal split has vertical dividers.
    public let orientation: Orientation
    /// Whether the pointer stands over this divider.
    public let isHovered: Bool
    /// Whether this divider has keyboard focus.
    public let isFocused: Bool
    /// Whether the user is resizing the adjacent panels.
    public let isResizing: Bool
    /// Whether the split is showing its divider hints.
    public let isRevealed: Bool
    /// Whether the divider is the current destination of a docking operation.
    public let isDropTarget: Bool
    /// Whether the neighboring panels can trade any room.
    public let isAdjustable: Bool

    /// The appearance reported by the current host.
    @_spi(Host) public init(
        orientation: Orientation, isHovered: Bool, isFocused: Bool, isResizing: Bool,
        isRevealed: Bool, isDropTarget: Bool, isAdjustable: Bool
    ) {
        self.orientation = orientation
        self.isHovered = isHovered
        self.isFocused = isFocused
        self.isResizing = isResizing
        self.isRevealed = isRevealed
        self.isDropTarget = isDropTarget
        self.isAdjustable = isAdjustable
    }

    /// The divider's orientation and its six presentation flags.
    public var memberValue: MemberValue {
        .values([orientation.memberValue, .bool(isHovered), .bool(isFocused), .bool(isResizing),
                 .bool(isRevealed), .bool(isDropTarget), .bool(isAdjustable)])
    }

    /// Reads a divider's complete presentation state.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 7,
              let orientation = Orientation(memberValue: parts[0]), let hovered = parts[1].bool,
              let focused = parts[2].bool, let resizing = parts[3].bool, let revealed = parts[4].bool,
              let target = parts[5].bool, let adjustable = parts[6].bool else { return nil }
        self.init(orientation: orientation, isHovered: hovered, isFocused: focused, isResizing: resizing,
                  isRevealed: revealed, isDropTarget: target, isAdjustable: adjustable)
    }
}
