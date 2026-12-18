// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
import Glibc
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// The user's text size changed while the application runs.
final class GTKTextSizeTests: XCTestCase {
    /// A layout measuring its words stands as tall as they stand at the desktop's new text size: every measure kept
    /// at the size before goes.
    func testALayoutMeasuresItsWordsAgainAsTheTextSizeChanges() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Layout([0]) { _ in Text("Words that wrap").width(60).id("words") } placements: { context in
                        [Placement(context.bounds)]
                    }
                    .measure { context in context.subviews[0].sizeThatFits() }
                    .id("layout")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let settings = try XCTUnwrap(gtk_settings_get_default())
            @MainActor func setDPI(_ dpi: Int32) {
                var value = GValue()
                g_value_init(&value, g_type_from_name("gint"))
                g_value_set_int(&value, dpi)
                g_object_set_property(UnsafeMutablePointer<GObject>(settings), "gtk-xft-dpi", &value)
                g_value_unset(&value)
            }
            let standing = Int32(GTKEnvironment.textScale * 96 * 1024)
            defer { setDPI(standing) }
            let words = try XCTUnwrap(host.view(id: .named("words")))
            let layout = try XCTUnwrap(host.view(id: .named("layout")))
            let height = { (view: GTKView) in Double(gtk_widget_get_height(view.widget)) }
            host.settle { height(words) > 0 && height(layout) == height(words) }
            let before = height(words)

            setDPI(standing * 2)
            host.settle { height(words) > before * 1.5 && height(layout) == height(words) }
            XCTAssertGreaterThan(height(words), before * 1.5, "the words stand larger")
            XCTAssertEqual(height(layout), height(words), "the layout measured them again")
        }
    }
}
