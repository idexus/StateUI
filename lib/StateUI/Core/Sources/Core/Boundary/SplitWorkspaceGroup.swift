// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The surface children that present one workspace group.
@_spi(Host) public struct SplitWorkspaceGroup: Equatable, Sendable, HostRepresentable {
    /// The group's identity in its layout.
    public let node: SplitNodeID
    /// The panel drawn behind the header and content.
    public let frame: ElementID
    /// The group's tabs and local tools, at the top of the panel.
    public let header: ElementID
    /// The selected tab's content below the header; nil for an empty group.
    public let content: ElementID?

    /// Names the places of one group.
    public init(node: SplitNodeID, frame: ElementID, header: ElementID, content: ElementID?) {
        self.node = node
        self.frame = frame
        self.header = header
        self.content = content
    }

    /// The group and its three places.
    public var memberValue: MemberValue {
        .values([node.memberValue, frame.memberValue, header.memberValue, content?.memberValue ?? .nothing])
    }

    /// Reads a group's places.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 4, let node = SplitNodeID(memberValue: parts[0]),
              let frame = ElementID(memberValue: parts[1]), let header = ElementID(memberValue: parts[2]) else { return nil }
        let content: ElementID?
        if case .nothing = parts[3] { content = nil }
        else { guard let id = ElementID(memberValue: parts[3]) else { return nil }; content = id }
        self.init(node: node, frame: frame, header: header, content: content)
    }
}
