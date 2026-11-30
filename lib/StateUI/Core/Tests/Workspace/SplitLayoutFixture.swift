// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import XCTest

enum SplitLayoutFixture {
    enum Domain: Hashable { case document, tool }

    enum Item: SplitItem {
        case document(Int), tool(Int)

        var splitDomain: Domain {
            switch self {
            case .document: .document
            case .tool: .tool
            }
        }
    }

    typealias Layout = SplitLayout<Item>

    static func documents(_ groups: SplitGroups<Item>) -> Layout {
        Layout(regions: .region("docs", title: "Documents", accepting: .document, content: groups))
    }

    static func studio() -> Layout {
        Layout(regions: .columns(
            .region("docs", title: "Documents", accepting: .document, content: .group([.document(1), .document(2)])),
            .rows(
                .region("bottom", title: "Bottom", accepting: .tool, content: .group([.tool(1), .tool(2)])),
                .region("side", title: "Side", accepting: .tool, content: .group([.tool(3)]))
            )
        ))
    }

    static func nodeID(_ tree: SplitTreeView) -> SplitNodeID {
        switch tree {
        case .branch(let id, _, _), .group(let id): id
        }
    }

    static func branch(_ tree: SplitTreeView?, file: StaticString = #filePath, line: UInt = #line) throws
        -> (id: SplitNodeID, children: [SplitTreeView]) {
        guard case let .branch(id, _, children)? = tree else {
            XCTFail("Expected a branch", file: file, line: line)
            throw MissingBranch()
        }
        return (id, children)
    }

    private struct MissingBranch: Error {}
}
