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
                            ToolbarButton("Save").onClicked {}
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
