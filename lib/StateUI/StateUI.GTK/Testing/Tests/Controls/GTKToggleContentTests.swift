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
    var enabled = true

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue).kind(kind).width(300).isEnabled(enabled).content {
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

/// A toggle of `kind` - or a link where `kind` is nil - whose words wear a look of their own, its content the words a
/// page shows beside it.
private struct ContentLookPage: View {
    let kind: ToggleKind?

    var body: some View {
        VStack {
            if let kind {
                Toggle("Notifications", isOn: false).kind(kind)
                    .fontSize(22).fontWeight(.bold).textColor(.red)
                    .content { VStack { Text("Inside").horizontalAlignment(.start) } }
            } else {
                Link("Documentation", address: "https://example.com")
                    .textColor(.red)
                    .content { VStack { Text("Inside").horizontalAlignment(.start) } }
            }
            Text("Outside").horizontalAlignment(.start)
        }
        .horizontalAlignment(.start)
    }
}

/// A toggle holding content stands it where its words stand - a switch's row beside the switch, a box's and a
/// button's child - and GTK hands a click on it to the toggle.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class GTKToggleContentTests: XCTestCase {
    private func running(
        _ kind: ToggleKind, rightToLeft: Bool = false, enabled: Bool = true
    ) -> (host: GTKRuntime, on: State<Bool>) {
        let on = State(wrappedValue: false)
        let host = GTKRuntime.running { SettingPage(kind: kind, on: on, rightToLeft: rightToLeft, enabled: enabled) }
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

    /// A DISABLED TOGGLE'S CONTENT TURNS NOTHING: GTK hands an insensitive widget no pointer, and the click its
    /// content's layout would hear asks the toggle, which refuses it.
    func testADisabledTogglesContentTurnsNothing() throws {
        try onUIThread {
            for kind in [ToggleKind.switch, .checkbox, .button] {
                let (host, on) = running(kind, enabled: false)
                let toggle: GTKToggleView = try kind == .switch ? XCTUnwrap(host.views(GTKSwitchView.self).first)
                    : kind == .checkbox ? XCTUnwrap(host.views(GTKCheckBoxView.self).first)
                    : XCTUnwrap(host.views(GTKToggleButtonView.self).first)
                let layout = try XCTUnwrap(toggle.contentLayout, "\(kind)")
                XCTAssertEqual(gtk_widget_is_sensitive(layout.widget), 0, "\(kind): its content takes no pointer")
                if let row = toggle as? GTKSwitchView {
                    // The click on the content as GTK would emit it, were the row sensitive.
                    let controllers = gtk_widget_observe_controllers(layout.widget)!
                    let click = g_list_model_get_item(controllers, 0)!
                    g_object_unref(UnsafeMutableRawPointer(controllers))
                    GTKTestHost.emit(OpaquePointer(click), "released", [1, 10, 10])
                    g_object_unref(click)
                    XCTAssertFalse(row.isOn, "the switch turns not")
                } else {
                    toggle.turnAsTheUser()
                }
                host.runtime.pump.turn()
                XCTAssertFalse(on.wrappedValue, "\(kind): a disabled toggle turns not")
            }
        }
    }

    /// A TOGGLE'S OR A LINK'S CONTENT WEARS NONE OF ITS WORDS' LOOK: GTK hands a widget's style down to what stands in
    /// it, and none reaches the content - its words measure and color as the page's own.
    func testTheContentWearsNoneOfItsWordsLook() throws {
        try onUIThread {
            for kind in [ToggleKind.switch, .checkbox, .button, nil] {
                let host = GTKRuntime.running { ContentLookPage(kind: kind) }
                host.layOut()
                let said = kind.map { "\($0)" } ?? "link"
                let texts = host.views(GTKTextView.self)
                let words = { (text: String) in texts.first { $0.text == text } }
                let (inside, outside) = (try XCTUnwrap(words("Inside"), said), try XCTUnwrap(words("Outside"), said))
                let color: @MainActor (GTKTextView) -> [Float] = { text in
                    var color = GdkRGBA()
                    gtk_widget_get_color(text.widget, &color)
                    return [color.red, color.green, color.blue, color.alpha]
                }
                XCTAssertEqual(inside.frame.height, outside.frame.height, accuracy: 1, "\(said): as tall as the page's own")
                XCTAssertEqual(color(inside), color(outside), "\(said): in the page's own color")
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
