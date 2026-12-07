// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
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
            let views = GTKTestHost.children(of: root.widget)

            XCTAssertEqual(views.map(\.said), ["label description", "label heading", ""], "a heading named by its words")
        }
    }

    /// GTK's criticals said while a test ran - a role GTK refuses among them.
    nonisolated(unsafe) private static var criticals = 0

    /// AN ELEMENT LEFT OUT IS NOT PRESENTED IN A SHOWN WINDOW: GTK presents no widget whose role is none - one made
    /// before the window showed, one made into it later, one whose parent is hidden and shown again; GTK's own hidden
    /// state follows whether a widget is mapped, and says nothing of the element. A presence said once the widget
    /// is shown leaves its role as it stood, and GTK refuses nothing.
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

            let shown = text("Turned").map(role)
            turned.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(text("Turned").map(role), shown, "said once shown: as it stood")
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
