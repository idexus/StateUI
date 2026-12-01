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

    /// Eight openings in two arrangements: four regions side by side, and the editors over the tools when tall.
    static func twoArrangements() -> Layout {
        Layout(
            openings: [
                .init("readme", .document(17)), .init("todo", .document(18)),
                .init("files", .tool(1)), .init("search", .tool(2)), .init("calendar", .tool(3)),
                .init("clock", .tool(4)), .init("tasks", .tool(5)), .init("alerts", .tool(6)),
            ],
            landscape: .columns(
                .region("left", title: "Left", accepting: .tool,
                        content: .group("leftTabs", tabs: ["files", "search"], selected: "files"))
                    .size(.automatic, minimum: 128, maximum: 260),
                .rows(
                    .region("editors", title: "Editors", accepting: .document,
                            content: .group("documentTabs", tabs: ["readme", "todo"], selected: "readme")),
                    .region("bottom", title: "Bottom", accepting: .tool,
                            content: .group("bottomTabs", tabs: ["tasks", "alerts"], selected: "tasks"))
                        .size(.automatic, minimum: 96, maximum: 240)
                        .maximizationScope()
                ),
                .region("side", title: "Side", accepting: .tool,
                        content: .group("sideTabs", tabs: ["calendar", "clock"], selected: "calendar"))
                    .size(.automatic, minimum: 128, maximum: 260)
            ),
            portrait: .rows(
                .region("editors", title: "Editors", accepting: .document,
                        content: .group("documentTabs", tabs: ["readme", "todo"], selected: "readme")),
                .region("bottom", title: "Bottom", accepting: .tool,
                        content: .group("bottomTabs", tabs: ["files", "tasks", "alerts"], selected: "tasks"))
                    .size(.automatic, minimum: 96, maximum: 240)
                    .maximizationScope()
            )
        )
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
