// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// Words nobody chooses on a bar as GTK holds them.
@MainActor
final class GTKBarLabelTests: XCTestCase {
    func testSidebarStatusUsesSmallerTypeAtTheSameBarHeight() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: true) {
                SidebarView {
                    Text("Menu").toolbar(.bottom) {
                        Text("Version").placement(at: .start)
                        Text("Desktop")
                    }
                } detail: {
                    Text("Detail").toolbar(.bottom) {
                        Text("Ready").placement(at: .start)
                        Button("Save") {}
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            defer { host.finish() }
            host.layOut()
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let sidebar = try XCTUnwrap(split.sidebarBars?.bottomToolbar)
            let detail = try XCTUnwrap(split.detailBars?.bottomToolbar)
            @MainActor func size(_ label: GTKBarLabel) throws -> Int32 {
                let font = try XCTUnwrap(pango_context_get_font_description(gtk_widget_get_pango_context(label.words)))
                return pango_font_description_get_size(font)
            }
            let regular = try size(XCTUnwrap(detail.labels.first))
            XCTAssertEqual(sidebar.labels.count, 2)
            for label in sidebar.labels {
                XCTAssertLessThan(try size(label), regular)
            }
            XCTAssertGreaterThan(gtk_widget_get_height(detail.widget), 0)
            XCTAssertEqual(gtk_widget_get_height(sidebar.widget), gtk_widget_get_height(detail.widget))
        }
    }

    /// WORDS LONGER THAN THE ROOM DO NOT WIDEN THE PAGE: the bar at a page's foot asks no least width of its words'
    /// length - they end short in an ellipsis - so a long caption never sets its window's least width, while their
    /// natural width stays theirs where the room allows it.
    func testALongCaptionDoesNotWidenTheFoot() throws {
        try onUIThread {
            let long = String(repeating: "Synced every file in the list to the server ", count: 4)
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root")
                        .toolbar(.bottom) {
                            Text(long).placement(at: .start)
                            Button("Save") {}
                        }
                } destination: { _ in Text("Pushed") }
            }
            let foot = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last?.bottomToolbar)
            let label = try XCTUnwrap(foot.labels.first)
            var least: Int32 = 0
            var natural: Int32 = 0
            gtk_widget_measure(foot.widget, GTK_ORIENTATION_HORIZONTAL, -1, &least, &natural, nil, nil)

            XCTAssertLessThan(least, 400, "the words ask no least width of their length")
            XCTAssertGreaterThan(natural, 1000, "their natural width stays theirs")
            XCTAssertEqual(gtk_label_get_ellipsize(label.words.opaque), PANGO_ELLIPSIZE_END)
        }
    }
}
