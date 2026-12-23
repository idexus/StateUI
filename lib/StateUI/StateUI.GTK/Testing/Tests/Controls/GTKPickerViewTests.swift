// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKPickerViewTests: XCTestCase {
    /// The field's picture and words stand together at its start, where GTK's own words do, on whichever side of them the
    /// picture is.
    func testAFieldsPictureAndWordsStandAtItsStart() throws {
        try onUIThread {
            let side = State(wrappedValue: IconSide.automatic)
            let host = GTKRuntime.running {
                VStack {
                    Picker(["Home", "Search"], selection: State(wrappedValue: "Home").projectedValue) {
                        Label($0, icon: .home).iconSide(side.projectedValue)
                    }
                    .width(400)
                }
            }
            let picker = try XCTUnwrap(host.views(GTKPickerView.self).first)
            for next in IconSide.allCases {
                side.wrappedValue = next
                host.step()
                host.step()
                let button = try XCTUnwrap(gtk_widget_get_first_child(picker.widget))
                let label = try XCTUnwrap(GTKTestHost.descendants(of: button).first {
                    GTKTestHost.holds($0, gtk_label_get_type()) && String(cString: gtk_label_get_text($0.opaque)) == "Home"
                        && gtk_widget_get_mapped($0) != 0
                }, "\(next)")
                var bounds = graphene_rect_t()
                XCTAssertNotEqual(gtk_widget_compute_bounds(label, picker.widget, &bounds), 0)
                XCTAssertLessThan(bounds.origin.x + bounds.size.width, 120, "\(next)")
            }
        }
    }
}
