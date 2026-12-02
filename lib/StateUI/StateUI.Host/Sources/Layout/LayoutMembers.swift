// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a layout takes of its own box and its children's spacing, and a spacer or a surface of its box, the same on
/// every host.
@_spi(Host) public enum LayoutMembers {
    /// What changes a split's allocation or its committed user adjustments, and the look its dividers' drawings - laid
    /// as children - follow.
    public static let splitMembers = PropertyList(SplitViewContract.orientation, DividedElementContract.dividerThickness,
        DividedElementContract.dividerStyle, SplitViewContract.adjustments, PaddingElementContract.padding)
    /// What changes a workspace surface's arrangement of its places, and the look its dividers' drawings follow.
    public static let workspaceMembers = PropertyList(SplitWorkspaceContract.arrangement, SplitWorkspaceContract.preview,
        DividedElementContract.dividerThickness, DividedElementContract.dividerStyle, SplitWorkspaceContract.headerSpacing,
        PaddingElementContract.padding)
    /// What a spacer or a surface takes of its box: what it is made of, its outline and its shape - it holds nothing to
    /// cut.
    public static let regionMembers = PropertyList(
        BackgroundElementContract.background,
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape)

    /// What every layout takes of its own box: what fills it, its outline, its shape and its cut.
    public static let boxMembers = PropertyList(
        BackgroundElementContract.background,
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape,
        LayoutContract.clipsContent)

    /// The axis, spacing, wrapping, line alignment and padding a stack takes together.
    public static let stackMembers = PropertyList(
        StackContract.orientation, StackElementContract.spacing, StackElementContract.lineSpacing,
        StackElementContract.wraps, StackElementContract.lineAlignment, PaddingElementContract.padding)
}
