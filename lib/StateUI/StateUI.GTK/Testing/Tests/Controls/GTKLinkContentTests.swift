// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

/// A link holding content, its words a state of their own.
private struct DocumentationPage: View {
    let words: State<String>
    let heard: Received<String>

    var body: some View {
        VStack {
            Link(words.projectedValue, address: "https://example.com/docs").onClicked { heard.values.append("opened") }
                .content {
                    VStack {
                        Text("Documentation")
                        Text("example.com")
                    }
                }
        }
        .horizontalAlignment(.start)
    }
}

/// A link holding content stands it as the `GtkLinkButton`'s child, never its words over it, and GTK hands a click on
/// it to the link.
/// Design: docs/design/host/tree.md#a-controls-content
@MainActor
final class GTKLinkContentTests: XCTestCase {
    /// A LINK STANDS ITS CONTENT AS ITS CHILD - its words, changed, never written over it - and GTK hands a click on it
    /// to the link, which opens it once.
    func testALinkStandsItsContentAsItsChildAsItsWordsChange() throws {
        try onUIThread {
            let (words, heard) = (State(wrappedValue: "Documentation"), Received<String>())
            let host = GTKRuntime.running { DocumentationPage(words: words, heard: heard) }
            host.layOut()
            host.fileToolkit.holdsForTesting = true
            let link = try XCTUnwrap(host.views(GTKLinkView.self).first)
            let layout = try XCTUnwrap(link.contentLayout)
            let content = try XCTUnwrap(host.views(GTKStackView.self).last)

            XCTAssertTrue(gtk_button_get_child(link.widget.of(GtkButton.self)) == layout.widget, "the layout is its own child")
            XCTAssertNil(link.label, "no label of words")
            words.wrappedValue = "Guides"
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertTrue(gtk_button_get_child(link.widget.of(GtkButton.self)) == layout.widget,
                          "its words changed, its content stands")

            var from = graphene_point_t(
                x: Float(gtk_widget_get_width(content.widget)) / 2, y: Float(gtk_widget_get_height(content.widget)) / 2)
            var to = graphene_point_t()
            _ = gtk_widget_compute_point(content.widget, link.widget, &from, &to)
            let hit = try XCTUnwrap(gtk_widget_pick(link.widget, Double(to.x), Double(to.y), GTK_PICK_DEFAULT))
            XCTAssertTrue(hit == link.widget || gtk_widget_is_ancestor(hit, link.widget) != 0, "the hand on it is the link's")
            _ = gtk_widget_activate(link.widget)
            host.settle { !heard.values.isEmpty }
            XCTAssertEqual(heard.values, ["opened"], "opened once")
            host.settle { !host.fileToolkit.launchedForTesting.isEmpty }
            XCTAssertEqual(host.fileToolkit.launchedForTesting, ["https://example.com/docs"], "its address, once")
        }
    }
}
