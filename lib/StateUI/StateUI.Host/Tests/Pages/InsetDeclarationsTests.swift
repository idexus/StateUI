// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What a page's bar takes from views wrapping their content - an inset, an identity scope: what the content and the
/// wrapper declare, as if no wrapper stood between them, and nothing of the wrapper's own structure.
@MainActor
final class InsetDeclarationsTests: XCTestCase {
    private func page(_ tree: @escaping () -> Node) throws -> MountedElement {
        let bench = LayoutBench()
        bench.mounted(tree)
        return try XCTUnwrap(bench.element(.page))
    }

    private func words(_ parts: [BarPart]) -> [String] {
        parts.flatMap(\.items).map { $0.value(.text)?.string ?? "" }
    }

    /// A VIEW STANDING IN AN INSET'S LAYER DECLARES NOTHING FOR THE PAGE'S BAR - the page takes its content's alone,
    /// as it takes its content's title.
    func testAViewInAnInsetsLayerDeclaresNothingForThePagesBar() throws {
        let page = try page {
            Text("Body").toolbar { Button("Save") {} }
                .safeAreaInset(edge: .bottom) { Text("Composer").toolbar { Button("Attach") {} } }
                .node
        }
        XCTAssertEqual(words(page.chromeActions.end), ["Save"])
    }

    /// AN INSET BETWEEN TWO DECLARATIONS KEEPS THEM IN THE ORDER WRITTEN, as they stand with no inset between.
    func testAnInsetBetweenTwoDeclarationsKeepsTheirOrder() throws {
        let plain = try page {
            Text("Body").toolbar { Button("A").placement(at: .start) }
                .toolbar { Button("B").placement(at: .start) }
                .node
        }
        let inset = try page {
            Text("Body").toolbar { Button("A").placement(at: .start) }
                .safeAreaInset(edge: .top) { Text("Banner") }
                .toolbar { Button("B").placement(at: .start) }
                .node
        }
        XCTAssertEqual(words(plain.chromeActions.start), ["A", "B"])
        XCTAssertEqual(words(inset.chromeActions.start), ["A", "B"], "the inset moves neither")
    }

    /// AN ANCHOR BETWEEN TWO DECLARATIONS ADDS NO DEPTH: they keep the order written.
    func testAnAnchorBetweenDeclarationsAddsNoDepth() throws {
        let other = false
        let shown = try page {
            ViewScope {
                if other { Text("Other") } else { Text("Body") }
            }
            .onCreated {}
            .toolbar { Button("A").placement(at: .start) }
            .safeAreaInset(edge: .top) { Text("Banner") }
            .toolbar { Button("B").placement(at: .start) }
            .node
        }
        XCTAssertNotNil(shown.first(type: .anchor))
        XCTAssertEqual(Set(shown.declarations(.toolbarGroup).map(\.depth)).count, 1)
        XCTAssertEqual(words(shown.chromeActions.start), ["A", "B"])
    }
}
