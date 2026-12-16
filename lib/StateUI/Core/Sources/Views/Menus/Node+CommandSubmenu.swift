// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Node {
    /// Resolve visibility in the parent menu so the same command can become a submenu and back.
    /// Design: docs/design/views/builders.md#a-button-in-a-menu
    mutating func expandCommand() {
        guard !children.isEmpty else { return }
        let groups = children
        children = []
        var entries: [Node] = []
        for group in groups {
            var separates = true
            for var entry in group.children {
                if let shown = entry.driven.removeValue(forKey: VisualElementContract.isVisible.token),
                   shown.current?().memberValue(as: shown.laneKind) == .bool(false) { continue }
                if entry.type == .menuSeparator {
                    separates = true
                    continue
                }
                if separates { entries.append(Node(contract: MenuSeparatorContract.self)) }
                entries.append(entry)
                separates = false
            }
        }
        guard !entries.isEmpty else { return }

        var heading = Node(contract: MenuContract.self)
        heading.identity = identity
        identity = nil
        let keys = ProjectionRules.worn(by: MenuContract.self)
        heading.properties = properties.filter { keys.contains($0.key.key) }
        heading.describedReads = describedReads.filter { read in
            read.property.map { keys.contains($0.key) } == true
        }
        heading.children = [self] + entries
        self = heading
    }
}
