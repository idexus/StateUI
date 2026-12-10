// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

/// A setting's row: its words and a detail where a toggle's words stand, its switch or its box beside them.
private struct SettingPage: View {
    let kind: ToggleKind
    let on: State<Bool>
    let rightToLeft: Bool

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue).kind(kind).width(300).content {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
        }
        .horizontalAlignment(.start)
        .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
    }
}

/// A toggle holding content stands it where its words stand - a switch's row beside the switch, a box's and a
/// button's child - and GTK hands a click on it to the toggle.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class GTKToggleContentTests: XCTestCase {
    private func running(_ kind: ToggleKind, rightToLeft: Bool = false) -> (host: GTKRuntime, on: State<Bool>) {
        let on = State(wrappedValue: false)
        let host = GTKRuntime.running { SettingPage(kind: kind, on: on, rightToLeft: rightToLeft) }
        host.layOut()
        return (host, on)
    }

    /// The widget GTK picks at the middle of `part`, in `holder`'s own space.
    private func picked(at part: GTKWidget, in holder: GTKWidget) throws -> GTKWidget {
        var from = graphene_point_t(
            x: Float(gtk_widget_get_width(part)) / 2, y: Float(gtk_widget_get_height(part)) / 2)
        var to = graphene_point_t()
        XCTAssertNotEqual(gtk_widget_compute_point(part, holder, &from, &to), 0)
        return try XCTUnwrap(gtk_widget_pick(holder, Double(to.x), Double(to.y), GTK_PICK_DEFAULT))
    }

    /// A SWITCH STANDS ITS CONTENT IN ITS ROW WHERE ITS WORDS STAND - before the switch, mirrored right to left -
    /// shows no words of its own, and a click on the content is the row's, which turns it once.
    func testASwitchStandsItsContentInItsRowAndTakesTheClick() throws {
        try onUIThread {
            for rightToLeft in [false, true] {
                let (host, on) = running(.switch, rightToLeft: rightToLeft)
                let toggle = try XCTUnwrap(host.views(GTKSwitchView.self).first)
                let layout = try XCTUnwrap(toggle.contentLayout)
                let content = try XCTUnwrap(host.views(GTKStackView.self).last)

                XCTAssertEqual(gtk_widget_get_visible(toggle.caption), 0, "no words of its own")
                var at = graphene_point_t()
                var origin = graphene_point_t(x: 0, y: 0)
                _ = gtk_widget_compute_point(toggle.control, toggle.widget, &origin, &at)
                let switchX = Double(at.x)
                _ = gtk_widget_compute_point(layout.widget, toggle.widget, &origin, &at)
                let contentX = Double(at.x)
                if rightToLeft {
                    XCTAssertLessThan(switchX, contentX, "the switch at the start")
                } else {
                    XCTAssertLessThan(contentX, switchX, "the switch at the end")
                }

                XCTAssertTrue(try picked(at: content.widget, in: toggle.widget) == layout.widget,
                              "the hand on the content reaches its layout, whose click turns the switch")
                // The click GTK hands the content's layout: its own gesture's release, as GTK emits it.
                let controllers = gtk_widget_observe_controllers(layout.widget)!
                XCTAssertEqual(g_list_model_get_n_items(controllers), 1, "one click heard on the content")
                let click = g_list_model_get_item(controllers, 0)!
                g_object_unref(UnsafeMutableRawPointer(controllers))
                GTKTestHost.emit(OpaquePointer(click), "released", [1, 10, 10])
                g_object_unref(click)
                host.runtime.pump.turn()
                XCTAssertTrue(on.wrappedValue, "turned once")
            }
        }
    }

    /// A BOX AND A TOGGLE'S BUTTON STAND THEIR CONTENT AS THEIR CHILD, with no words of their own, and GTK hands a
    /// click on it to them.
    func testABoxAndAButtonStandTheirContentAsTheirChild() throws {
        try onUIThread {
            for kind in [ToggleKind.checkbox, .button] {
                let (host, on) = running(kind)
                let toggle: GTKToggleView = try kind == .checkbox
                    ? XCTUnwrap(host.views(GTKCheckBoxView.self).first) : XCTUnwrap(host.views(GTKToggleButtonView.self).first)
                let layout = try XCTUnwrap(toggle.contentLayout, "\(kind)")
                let content = try XCTUnwrap(host.views(GTKStackView.self).last)

                XCTAssertNotEqual(gtk_widget_is_ancestor(layout.widget, toggle.widget), 0, "\(kind): its own child")
                let hit = try picked(at: content.widget, in: toggle.widget)
                XCTAssertTrue(hit == toggle.widget || gtk_widget_is_ancestor(hit, toggle.widget) != 0,
                              "\(kind): the hand on its content is the toggle's")
                XCTAssertEqual(gtk_widget_get_can_target(content.widget), 0, "\(kind): its content takes no pointer")
                // GTK clicks a button it activates a moment after showing it pressed.
                toggle.turnAsTheUser()
                host.settle { on.wrappedValue }
                XCTAssertTrue(on.wrappedValue, "\(kind): turned once")
            }
        }
    }
}
