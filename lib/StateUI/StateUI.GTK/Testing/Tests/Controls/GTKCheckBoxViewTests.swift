// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CGTKTesting
import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

@MainActor
final class GTKCheckBoxViewTests: XCTestCase {
    /// A check box is the box and nothing else: it takes no caption's room.
    func testACheckBoxTakesItsBoxsRoomAlone() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Toggle(State(wrappedValue: true).projectedValue).kind(.checkbox) }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
            }
            let box = try XCTUnwrap(host.views(GTKCheckBoxView.self).first)

            XCTAssertLessThanOrEqual(box.measure(width: nil, height: nil).width, 32, "no wider than its box")
            XCTAssertGreaterThan(box.measure(width: nil, height: nil).width, 0)
        }
    }

    /// A toggle's words stand beside it - a check box's in the button, a switch's at its start and the switch at
    /// its end, mirrored right to left - and name it; a click on a switch's words turns it.
    func testATogglesWordsStandBesideIt() throws {
        try onUIThread {
            let on = State(wrappedValue: false)
            let host = GTKRuntime.running {
                VStack {
                    Toggle("Wi-Fi", isOn: on.projectedValue).kind(.switch).width(300)
                    Toggle("agree", isOn: true).kind(.checkbox).textCase(.uppercase)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let toggle = try XCTUnwrap(host.views(GTKSwitchView.self).first)
            XCTAssertEqual(try XCTUnwrap(host.views(GTKCheckBoxView.self).first).text, "AGREE")
            XCTAssertEqual(toggle.text, "Wi-Fi")
            let named = stateui_test_accessible_property_is_words(
                UnsafeMutableRawPointer(toggle.control.opaque), Int32(GTK_ACCESSIBLE_PROPERTY_LABEL.rawValue), "Wi-Fi")
            XCTAssertNil(named, "the switch named by its words")
            g_free(named)
            XCTAssertEqual(gtk_accessible_get_accessible_role(toggle.caption.opaque), GTK_ACCESSIBLE_ROLE_NONE,
                           "the words naming it, not met beside it")

            host.layOut()
            XCTAssertEqual(toggle.place(of: toggle.caption).minX, 0, "the words from the start")
            XCTAssertEqual(toggle.place(of: toggle.control).maxX, 300, "the switch at the end")
            toggle.setDirection(GTK_TEXT_DIR_RTL)
            host.layOut()
            XCTAssertEqual(toggle.place(of: toggle.control).minX, 0, "the switch at the end, right to left")

            toggle.clickWords()
            host.settle { on.wrappedValue }
            XCTAssertTrue(on.wrappedValue, "a click on the words turns it")
        }
    }

    /// A switch takes no background, as its register says: GTK paints its box as its track, which a color there
    /// would recolor.
    func testASwitchTakesNoBackground() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack { Toggle(true).kind(.switch).background(Color(hex: 0xFF0000)) }
            }
            let toggle = host.views(GTKSwitchView.self)[0]
            XCTAssertFalse(
                GTKTestHost.classes(of: toggle.widget).contains { $0.hasPrefix("stateui-fill") },
                "the switch wears a fill: \(GTKTestHost.classes(of: toggle.widget))")
        }
    }

    /// A switch, a check box and a slider draw what GTK draws in the accent - the track while on, the ticked box,
    /// the track up to the thumb - in their tint, and nothing in it where they have none.
    func testAControlDrawsItsAccentInItsTint() {
        onUIThread {
            let ticked = State(wrappedValue: true)
            let host = GTKRuntime.running {
                VStack {
                    Toggle(true).kind(.switch).tint(Color(hex: 0xFF0000))
                    Toggle(ticked.projectedValue).kind(.checkbox).tint(Color(hex: 0xFF0000))
                    Slider(0.5).tint(Color(hex: 0xFF0000)).width(200)
                    Toggle(true).kind(.switch)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let views: [GTKView] = host.views(GTKSwitchView.self) + host.views(GTKCheckBoxView.self) + host.views(GTKSliderView.self)
            @MainActor func red(_ view: GTKView) -> Bool {
                host.layOut()
                let size = view.frame
                var grid: [(Double, Double)] = []
                for x in 0..<10 {
                    for y in 0..<10 {
                        grid.append((size.width * (Double(x) + 0.5) / 10, size.height * (Double(y) + 0.5) / 10))
                    }
                }
                return view.pixels(at: grid).contains { near($0, 0xFFFF_0000, within: 8) }
            }
            host.settle { red(views[0]) }

            XCTAssertEqual(views.map(red), [true, false, true, true], "the switches, the box, the slider")
        }
    }

    /// A toggle is made as GNOME's own for a setting - a switch - where it says no form; another form makes it anew
    /// on its state, its words kept, and the new control's flip lands once.
    func testAToggleIsASwitchWhereUnsaidAndAnotherFormIsMadeAnew() throws {
        try onUIThread {
            XCTAssertEqual(GTKRealization.platformToggle, .switch)
            let on = State(wrappedValue: false)
            let form = State<ToggleKind?>(wrappedValue: nil)
            let heard = Received<Bool>()
            let host = GTKRuntime.running {
                VStack {
                    if let kind = form.wrappedValue {
                        Toggle("Wi-Fi", isOn: on.projectedValue).kind(kind).onToggled { heard.values.append($0) }.id("t")
                    } else {
                        Toggle("Wi-Fi", isOn: on.projectedValue).onToggled { heard.values.append($0) }.id("t")
                    }
                }
            }
            XCTAssertNotNil(host.views(GTKSwitchView.self).first, "unsaid, the switch")

            form.wrappedValue = .checkbox
            host.settle { host.views(GTKSwitchView.self).isEmpty }
            let box = try XCTUnwrap(host.views(GTKCheckBoxView.self).first, "made anew as a check box")
            XCTAssertEqual(box.text, "Wi-Fi", "its words kept")

            gtk_widget_activate(box.widget)
            host.settle { on.wrappedValue }
            XCTAssertTrue(on.wrappedValue)
            XCTAssertEqual(heard.values, [true], "the new control's flip, once")
        }
    }

    /// A toggle's button with a picture is named by its words, shown or out of sight, and stays so as the user turns
    /// it: no label GTK made for its words before the picture came still names it, and words beside the picture name
    /// it, which GTK reads from no box of a toggle button's.
    func testAToggleButtonWithAPictureIsNamedByItsWords() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Toggle("Play", isOn: false).kind(.button)
                        .icon(on: ImageSource("test_wide.png"), off: ImageSource("test_dot.png")).shows(.iconOnly)
                    Toggle("Lock", isOn: false).kind(.button).icon(ImageSource("test_dot.png"))
                }
            }
            let buttons = host.views(GTKToggleButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            for turn in 0..<2 {
                for button in buttons {
                    XCTAssertEqual(
                        gtk_test_accessible_has_relation(button.widget.opaque, GTK_ACCESSIBLE_RELATION_LABELLED_BY), 0,
                        "no label let go names \(button.words), turned \(turn) times")
                }
                let alone = stateui_test_accessible_property_is_words(
                    UnsafeMutableRawPointer(buttons[0].widget.opaque), Int32(GTK_ACCESSIBLE_PROPERTY_LABEL.rawValue), "Play")
                XCTAssertNil(alone.map { String(cString: $0) }, "the picture alone named by its words out of sight")
                g_free(alone)
                // GTK names a toggle button by no words in a box of its content: the words beside the picture do.
                let beside = stateui_test_accessible_property_is_words(
                    UnsafeMutableRawPointer(buttons[1].widget.opaque), Int32(GTK_ACCESSIBLE_PROPERTY_LABEL.rawValue), "Lock")
                XCTAssertNil(beside.map { String(cString: $0) }, "the picture beside its words named by them")
                g_free(beside)
                buttons[0].turnAsTheUser()
            }
        }
    }
}

private extension GTKCheckBoxView {
    /// Turns the button as the user's click does.
    func toggle() {
        gtk_widget_activate(widget)
    }

}

private extension GTKSwitchView {
    /// Where `part` stands in the switch's row.
    func place(of part: GTKWidget) -> (minX: Double, maxX: Double) {
        var bounds = graphene_rect_t()
        _ = gtk_widget_compute_bounds(part, widget, &bounds)
        return (Double(bounds.origin.x), Double(bounds.origin.x + bounds.size.width))
    }
}
