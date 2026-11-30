// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A group or branch filling its maximization scope: a marked region's slot or branch, or the whole workspace.
@_spi(Host) public struct SplitWorkspaceMaximized: Equatable, Sendable, HostRepresentable {
    /// The node whose room the target fills; nil for the whole workspace.
    public let scope: SplitNodeID?
    /// The group or branch filling it.
    public let target: SplitNodeID

    /// Names one maximization.
    public init(scope: SplitNodeID?, target: SplitNodeID) {
        self.scope = scope
        self.target = target
    }

    /// The scope, or nothing, then the target.
    public var memberValue: MemberValue { .values([scope?.memberValue ?? .nothing, target.memberValue]) }

    /// Reads one maximization.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 2, let target = SplitNodeID(memberValue: parts[1]) else { return nil }
        if parts[0] == .nothing { self.init(scope: nil, target: target); return }
        guard let scope = SplitNodeID(memberValue: parts[0]) else { return nil }
        self.init(scope: scope, target: target)
    }
}
