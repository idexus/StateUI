// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One node of a workspace surface's logical tree.
@_spi(Host) public indirect enum SplitWorkspaceNode: Equatable, Sendable, HostRepresentable {
    /// A group: its frame, header and selected content.
    case group(SplitWorkspaceGroup)
    /// A row or column of slots with a divider between each neighboring pair.
    case branch(SplitWorkspaceBranch)

    /// The kind followed by its value.
    public var memberValue: MemberValue {
        switch self {
        case .group(let group): .values([.enumeration(0), group.memberValue])
        case .branch(let branch): .values([.enumeration(1), branch.memberValue])
        }
    }

    /// Reads a group or a branch.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 2, case .enumeration(let kind) = parts[0] else { return nil }
        switch kind {
        case 0: guard let group = SplitWorkspaceGroup(memberValue: parts[1]) else { return nil }; self = .group(group)
        case 1: guard let branch = SplitWorkspaceBranch(memberValue: parts[1]) else { return nil }; self = .branch(branch)
        default: return nil
        }
    }
}
