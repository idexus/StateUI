// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

struct SplitIndex {
    var parents: [SplitNodeID: SplitNodeID] = [:]
    var regions: [SplitNodeID: SplitRegionID] = [:]
    var groups: [SplitTabID: SplitNodeID] = [:]

    init(nodes: [SplitNodeID: SplitLayoutNode], roots: [SplitRegionID: SplitNodeID]) {
        for (region, root) in roots {
            var pending = [root]
            while let node = pending.popLast() {
                regions[node] = region
                switch nodes[node] {
                case let .branch(_, children):
                    for child in children {
                        parents[child] = node
                        pending.append(child)
                    }
                case let .group(tabs, _):
                    for tab in tabs { groups[tab] = node }
                case nil:
                    break
                }
            }
        }
    }
}
