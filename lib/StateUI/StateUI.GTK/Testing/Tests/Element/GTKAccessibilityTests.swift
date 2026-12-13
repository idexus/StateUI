// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// A group whose words for assistive technology a button takes away.
private struct SaidPage: View {
    @State private var said = true

    var body: some View {
        VStack {
            if said {
                VStack { Text("Title") }.accessibilityLabel("The title").accessibilityHint("Names the page").id("group")
            } else {
                VStack { Text("Title") }.id("group")
            }
            Button("Quiet") { said = false }
        }
    }
}

@MainActor
final class GTKAccessibilityTests: XCTestCase {
    /// An element's label, hint and heading level reach GTK's accessible; where it says nothing, it holds only
    /// GTK's own - a group none.
    func testAnElementsWordsReachAssistiveTechnology() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    VStack { Text("Title") }.accessibilityLabel("The title").accessibilityHint("Names the page")
                    Text("Title").accessibilityHeading(.h2)
                    VStack { Text("Plain") }
                }
            }
            let root = host.views(GTKStackView.self)[0]
            // What assistive technology meets of each element: a text's label, inside its box.
            let met = GTKTestHost.children(of: root.widget).map {
                GTKView.find(GTKPanel.number(of: $0))?.presentedControl ?? $0
            }

            XCTAssertEqual(met.map(\.said), ["label description", "label heading", ""], "a heading named by its words")
        }
    }

    /// GTK's criticals said while a test ran - a role GTK refuses among them.
    nonisolated(unsafe) private static var criticals = 0

    /// The host's log lines while a test listens.
    nonisolated(unsafe) private static var logged: [String] = []

    /// AN ELEMENT LEFT OUT IS NOT PRESENTED IN A SHOWN WINDOW: GTK presents no widget whose role is none - one made
    /// before the window showed, one made into it later, one whose parent is hidden and shown again; GTK's own hidden
    /// state follows whether a widget is mapped, and says nothing of the element. A presence said once the widget
    /// is shown takes it too: the panel holding the widget takes it out and puts it back in its place, the role
    /// written while it is out - and GTK refuses nothing.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    func testAnElementLeftOutIsNotPresentedInAShownWindow() {
        Self.criticals = 0
        let heard = g_log_set_handler(
            "Gtk", GLogLevelFlags(rawValue: 1 << 3), { _, _, _, _ in GTKAccessibilityTests.criticals += 1 }, nil)
        defer { g_log_remove_handler("Gtk", heard) }
        onUIThread {
            let (later, turned) = (State(wrappedValue: false), State(wrappedValue: false))
            let host = GTKRuntime.running {
                VStack {
                    Text("Before").accessibilityPresence(.hidden)
                    VStack { Text("Inside") }.accessibilityPresence(.hiddenWithContents)
                    Text("Turned").accessibilityPresence(turned.wrappedValue ? .hidden : .element)
                    if later.wrappedValue { Text("Later").accessibilityPresence(.hidden) }
                }
            }
            let role = { (view: GTKView) in gtk_accessible_get_accessible_role(view.presentedControl.opaque) }
            let text = { (words: String) in host.views(GTKTextView.self).first { $0.text == words } }
            let root = host.views(GTKStackView.self)[0]
            XCTAssertNotEqual(gtk_widget_get_mapped(root.widget), 0, "the window is shown")

            XCTAssertEqual(text("Before").map(role), GTK_ACCESSIBLE_ROLE_NONE, "made before the window showed")
            XCTAssertEqual(role(host.views(GTKStackView.self)[1]), GTK_ACCESSIBLE_ROLE_NONE, "left out with what it holds")
            later.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(text("Later").map(role), GTK_ACCESSIBLE_ROLE_NONE, "made into the shown window")
            gtk_widget_set_visible(root.widget, 0)
            gtk_widget_set_visible(root.widget, 1)
            host.runtime.pump.turn()
            XCTAssertEqual(text("Before").map(role), GTK_ACCESSIBLE_ROLE_NONE, "its parent hidden and shown again")

            let inner = host.views(GTKStackView.self)[1].widget
            turned.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(text("Turned").map(role), GTK_ACCESSIBLE_ROLE_NONE, "said once shown: re-seated in it")
            let turnedWidget = text("Turned")?.widget
            XCTAssertEqual(turnedWidget.flatMap { gtk_widget_get_prev_sibling($0) }, inner, "in its place")
            XCTAssertEqual(turnedWidget.flatMap { gtk_widget_get_parent($0) }, root.widget, "in its panel")
            XCTAssertNotEqual(turnedWidget.map { gtk_widget_get_mapped($0) }, 0, "shown")
        }
        XCTAssertEqual(Self.criticals, 0, "GTK refused nothing")
    }

    /// A HEADING SAID ONCE SHOWN IS ONE: the panel re-seats the words, which take the heading's role and its level,
    /// and say none again as the heading goes.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    func testAHeadingSaidOnceShownIsOne() throws {
        try onUIThread {
            let heading = State(wrappedValue: AccessibilityHeadingLevel.none)
            let host = GTKRuntime.running {
                VStack {
                    Text("Before")
                    Text("Title").accessibilityHeading(heading.projectedValue)
                }
            }
            let title = try XCTUnwrap(host.views(GTKTextView.self).first { $0.text == "Title" })
            let standing = gtk_accessible_get_accessible_role(title.presentedControl.opaque)
            heading.wrappedValue = .h2
            host.runtime.pump.turn()
            XCTAssertEqual(gtk_accessible_get_accessible_role(title.presentedControl.opaque), GTK_ACCESSIBLE_ROLE_HEADING)
            heading.wrappedValue = .none
            host.runtime.pump.turn()
            XCTAssertEqual(gtk_accessible_get_accessible_role(title.presentedControl.opaque), standing, "its own again")
        }
    }

    /// A FIELD RE-SEATED KEEPS THE KEYBOARD: GTK moves a focus taken out of its window to an ancestor after the next
    /// painted frame; the panel gives it back, so the field holds it still once frames are painted.
    func testAFieldReseatedKeepsTheKeyboard() throws {
        try onUIThread {
            let presence = State(wrappedValue: AccessibilityPresence.element)
            let host = GTKRuntime.running {
                VStack {
                    // Something before it the keyboard could go to.
                    Button("Before") {}
                    TextField("Ada").accessibilityPresence(presence.projectedValue)
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            gtk_widget_grab_focus(field.widget)
            for _ in 0..<5 { host.step() }
            let root = try XCTUnwrap(gtk_widget_get_root(field.widget))
            let held = { gtk_root_get_focus(root).map { $0 == field.widget || gtk_widget_is_ancestor($0, field.widget) != 0 } }
            XCTAssertEqual(held(), true, "focused")
            let clock = gtk_widget_get_native(field.widget).flatMap { gtk_native_get_surface($0) }
                .flatMap { gdk_surface_get_frame_clock($0) }
            let first = clock.map { gdk_frame_clock_get_frame_counter($0) } ?? 0

            presence.wrappedValue = .hidden
            for _ in 0..<40 { host.step() }
            XCTAssertGreaterThan(clock.map { gdk_frame_clock_get_frame_counter($0) } ?? 0, first, "frames painted")
            XCTAssertEqual(held(), true, "focused still, re-seated, frames painted")
        }
    }

    /// A SUBTREE RE-SEATED KEEPS WHAT IT SHOWS: a panel left out with everything in it, once shown, keeps its field's
    /// words and caret, its scroller where it was scrolled and its list where it was - read after frames are painted.
    func testASubtreeReseatedKeepsWhatItShows() throws {
        try onUIThread {
            let (presence, words) = (State(wrappedValue: AccessibilityPresence.element), State(wrappedValue: "Ada Lovelace"))
            let host = GTKRuntime.running {
                VStack {
                    Text("Before")
                    VStack {
                        TextField(words.projectedValue)
                        ScrollView { VStack { ForEach(0..<60) { Text("Line \($0)") } } }.height(120)
                        ItemsView(Array(0..<100)) { Text("Row \($0)") }.height(150)
                    }
                    .accessibilityPresence(presence.projectedValue)
                }
            }
            for _ in 0..<10 { host.step() }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let scroller = try XCTUnwrap(host.views(GTKScrollView.self).first?.scroller)
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first.flatMap { gtk_widget_get_first_child($0.widget) })
            let editable = field.widget.opaque
            gtk_editable_set_position(editable, 4)
            let vertical = gtk_scrolled_window_get_vadjustment(scroller.widget.opaque)
            let listVertical = gtk_scrolled_window_get_vadjustment(list.opaque)
            gtk_adjustment_set_value(vertical, 300)
            gtk_adjustment_set_value(listVertical, 400)
            for _ in 0..<5 { host.step() }
            let (caret, offset, listOffset) = (gtk_editable_get_position(editable), gtk_adjustment_get_value(vertical),
                                               gtk_adjustment_get_value(listVertical))
            XCTAssertEqual(caret, 4)
            XCTAssertGreaterThan(offset, 0, "scrolled")
            XCTAssertGreaterThan(listOffset, 0, "the list scrolled")

            presence.wrappedValue = .hiddenWithContents
            for _ in 0..<40 { host.step() }
            let panel = try XCTUnwrap(host.views(GTKStackView.self).first { $0.accessibility?.presence == .hiddenWithContents })
            XCTAssertEqual(gtk_accessible_get_accessible_role(panel.presentedControl.opaque), GTK_ACCESSIBLE_ROLE_NONE, "re-seated")
            XCTAssertEqual(gtk_editable_get_position(editable), caret, "the caret where it stood")
            XCTAssertEqual(gtk_adjustment_get_value(vertical), offset, "the scroller where it was")
            XCTAssertEqual(gtk_adjustment_get_value(listVertical), listOffset, "the list where it was")
            XCTAssertEqual(gtk_editable_get_text(editable).map { String(cString: $0) }, "Ada Lovelace")
        }
    }

    /// A VIEW KEPT AS IT LEAVES IS NOT RE-SEATED: it stays in its panel as it was, drawn out by its exit.
    func testAViewKeptAsItLeavesIsNotReseated() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.bare(clock: clock)
            let leaving = Transition(enter: .identity, exit: .opacity)
            let law = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            func rows(_ order: [String]) -> HostPatch {
                var stack = HostPatch(id: .named("stack"), type: .stack)
                stack.layoutMotion = law
                stack.children = .arranged(order.map { name in
                    var row = HostPatch(id: .named(name), type: .text)
                    row.properties = [.text: .string(name)]
                    if name == "b" { row.properties[.transition] = leaving.memberValue }
                    row.layoutMotion = law
                    return row
                })
                return stack
            }
            host.apply(rows(["a", "b", "c"]))
            host.layOut()
            let layout = try XCTUnwrap(host.view(id: .named("stack")) as? GTKLayoutView)
            let gone = try XCTUnwrap(host.view(id: .named("b")))
            let standing = gtk_accessible_get_accessible_role(gone.presentedControl.opaque)
            let before = gtk_widget_get_prev_sibling(gone.widget)

            host.apply(rows(["a", "c"]))
            host.layOut()
            XCTAssertTrue(layout.leaving.contains { $0 === gone }, "kept as it leaves")
            try XCTSkipIf(gtk_widget_get_root(gone.widget) == nil, "a bare host stands in no window")
            XCTAssertEqual(gone.accessibility?.presence, .hiddenWithContents, "told it leaves")
            XCTAssertEqual(gtk_widget_get_prev_sibling(gone.widget), before, "where it stood")
            XCTAssertEqual(gtk_accessible_get_accessible_role(gone.presentedControl.opaque), standing, "not re-seated")
        }
    }

    /// A VIEW NO PANEL HOLDS KEEPS ITS ROLE: a parent of GTK's own - a box here - owns its child, so the view is not
    /// re-seated and a presence said once shown leaves it as it stood; a layout said to be met stands in its own role,
    /// GENERIC; GTK refuses nothing.
    func testAViewNoPanelHoldsKeepsItsRole() throws {
        Self.criticals = 0
        let heard = g_log_set_handler(
            "Gtk", GLogLevelFlags(rawValue: 1 << 3), { _, _, _, _ in GTKAccessibilityTests.criticals += 1 }, nil)
        defer { g_log_remove_handler("Gtk", heard) }
        try onUIThread {
            let host = GTKRuntime.running { VStack { Text("Held") }.accessibilityPresence(.element) }
            let text = try XCTUnwrap(host.views(GTKTextView.self).first { $0.text == "Held" })
            let panel = try XCTUnwrap(gtk_widget_get_parent(text.widget))
            let box = try XCTUnwrap(gtk_box_new(GTK_ORIENTATION_VERTICAL, 0))
            gtk_widget_insert_after(box, panel, text.widget)
            g_object_ref(UnsafeMutableRawPointer(text.widget.opaque))
            gtk_widget_unparent(text.widget)
            gtk_box_append(box.of(GtkBox.self), text.widget)
            g_object_unref(UnsafeMutableRawPointer(text.widget.opaque))
            host.runtime.pump.turn()
            let standing = gtk_accessible_get_accessible_role(text.presentedControl.opaque)

            let log = GTKRuntime.log
            defer { GTKRuntime.log = log }
            Self.logged = []
            GTKRuntime.log = HostLog(host: "GTK") { GTKAccessibilityTests.logged.append($0) }
            text.setAccessibility(AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0,
                                                           presence: .hidden))
            XCTAssertEqual(gtk_accessible_get_accessible_role(text.presentedControl.opaque), standing, "as it stood")
            XCTAssertEqual(gtk_widget_get_parent(text.widget), box, "its box holds it still")
            XCTAssertEqual(Self.logged.filter { $0.contains("GtkBox holds keeps its role") }.count, 1, "said once, heard")
        }
        XCTAssertEqual(Self.criticals, 0, "GTK refused nothing")
    }

    /// A split button left out with its contents as it is made is not presented - libadwaita's split, its words and
    /// its arrow with it - once its window is shown.
    func testASplitLeftOutAsItIsMadeIsNotPresented() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Save") {}.menu { Button("Save as") {} }.accessibilityPresence(.hiddenWithContents)
                }
            }
            let split = host.views(GTKButtonView.self)[0]
            XCTAssertEqual(split.opening, .arrow, "a split")
            XCTAssertNotEqual(gtk_widget_get_mapped(split.widget), 0, "shown")
            XCTAssertEqual(gtk_accessible_get_accessible_role(split.presentedControl.opaque), GTK_ACCESSIBLE_ROLE_NONE)
        }
    }

    /// Words the element no longer says are taken back.
    func testWordsNoLongerSaidAreTakenBack() throws {
        try onUIThread {
            let host = GTKRuntime.running { SaidPage() }
            let group = try XCTUnwrap(host.views(GTKStackView.self).first { $0.said != "" })
            XCTAssertEqual(group.widget.said, "label description")

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.runtime.pump.turn()

            XCTAssertEqual(group.widget.said, "")
        }
    }
}

private extension GTKView {
    var said: String { widget.said }
}

private extension UnsafeMutablePointer where Pointee == GtkWidget {
    /// What GTK's accessible holds of the words: a label, a description, a heading's role and level. GTK's test
    /// interface says only whether each is set, and every widget holds a hidden state of its own.
    var said: String {
        let accessible = opaque
        var said: [String] = []
        if gtk_test_accessible_has_property(accessible, GTK_ACCESSIBLE_PROPERTY_LABEL) != 0 { said.append("label") }
        if gtk_test_accessible_has_property(accessible, GTK_ACCESSIBLE_PROPERTY_DESCRIPTION) != 0 {
            said.append("description")
        }
        if gtk_test_accessible_has_role(accessible, GTK_ACCESSIBLE_ROLE_HEADING) != 0,
           gtk_test_accessible_has_property(accessible, GTK_ACCESSIBLE_PROPERTY_LEVEL) != 0 {
            said.append("heading")
        }
        return said.joined(separator: " ")
    }
}
