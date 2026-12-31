// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// Bars holding a split button in each standing: joined with a picture after it on the header bar and before it at
/// the foot, beside the foot's pair of pictures, and one on each bar alone or, `grouped`, in a group of one.
private struct SplitsOnBars: View {
    @Binding var grouped: Bool
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Notes")
                .toolbar {
                    ToolbarGroup {
                        split("Save")
                        picture("Add")
                    }
                    if grouped { ToolbarGroup { split("Keep") } } else { split("Keep") }
                }
                .toolbar(.bottom) {
                    ToolbarGroup {
                        picture("Pin")
                        split("Store")
                    }
                    ToolbarGroup {
                        picture("Flag")
                        picture("Mark")
                    }
                    if grouped { ToolbarGroup { split("Send") } } else { split("Send") }
                }
                .pageTitle("Notes")
        } destination: { _ in
            Text("Note")
        }
    }

    private func split(_ title: String) -> Button {
        Button(title) {}.menu { Button("\(title) a copy") }
    }

    private func picture(_ title: String) -> Button {
        Button(label: { Label(title, icon: "test_wide.png") })
    }
}

/// A page with a button holding a menu behind each bar's More, an entry of it in a submenu; choosing counts.
private struct ExportsBehindMore: View {
    @Binding var exported: Int
    @Binding var pinned: Bool
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Exported \(exported)")
                .toolbar { export("Export") }
                .toolbar(.bottom) { export("Send") }
                .pageTitle("Notes")
        } destination: { _ in
            Text("Note")
        }
    }

    private func export(_ title: String) -> Placed<Menu> {
        Menu(title) {
            Button("As text") { exported += 1 }
            Menu("More") {
                Button("As PDF") { exported += 10 }
            }
            MenuToggle("Pinned", isOn: $pinned)
        }
        .placement(at: .overflow)
    }
}

/// What GTK draws of a group's box just under its top, where a button's corner would round, and under its buttons.
private struct Ground: CustomStringConvertible {
    /// The columns between its outer corners it leaves to the bar.
    var clear: [Int] = []
    /// How many columns it draws there.
    var drawn = 0
    /// What it draws at its two outer corners.
    var corners: [UInt32] = []
    /// The color under each button, a split button's halves each, above their words.
    var fills: [UInt32] = []

    var description: String {
        "clear \(clear), drawn \(drawn), corners \(corners), fills \(fills.map { String($0, radix: 16) })"
    }
}

@MainActor
final class GTKBarButtonsTests: XCTestCase {
    /// A split button in a group its author declares stands on the group's ground on the header bar as the buttons
    /// beside it do - in both directions, in a group of one too, as the group comes and goes - and one standing
    /// alone stays bare; AT THE FOOT EVERY BUTTON STANDS BARE, flat, on no group's ground and none of its own.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    func testASplitButtonInAGroupStandsOnItsGround() throws {
        try onUIThread {
            let grouped = State(wrappedValue: false)
            let host = GTKRuntime.running { SplitsOnBars(grouped: grouped.projectedValue) }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            let foot = try XCTUnwrap(bars.bottomToolbar)
            let standing = { bars.buttons.count == 3 && foot.buttons.count == 5 ? (bars.buttons, foot.buttons) : nil }
            defer { gtk_widget_set_default_direction(GTK_TEXT_DIR_LTR) }

            for direction in [GTK_TEXT_DIR_LTR, GTK_TEXT_DIR_RTL] {
                gtk_widget_set_default_direction(direction)
                for isGrouped in [false, true, false] {
                    grouped.wrappedValue = isGrouped
                    host.settle { standing().map { Self.isLinked(Self.box(of: $0.0[2])) } == isGrouped }
                    host.layOut()
                    let (header, feet) = try XCTUnwrap(standing(), "three on the header bar, five at the foot")
                    let rightToLeft = direction == GTK_TEXT_DIR_RTL
                    let says = (rightToLeft ? "right to left" : "left to right") + (isGrouped ? ", grouped" : ", alone")

                    // The direction took: the foot's pair, and the split button's halves, stand mirrored.
                    XCTAssertEqual(Self.x(of: feet[2].widget) > Self.x(of: feet[3].widget), rightToLeft, says)
                    let halves = GTKTestHost.children(of: header[0].widget)
                    XCTAssertEqual(halves.count, 3, "a split button's two halves and its separator")
                    guard halves.count == 3 else { return }
                    XCTAssertEqual(Self.x(of: halves[0]) > Self.x(of: halves[2]), rightToLeft, says)

                    Self.assertOneGround(Self.box(of: header[0]), "the header bar's split button and picture, \(says)")
                    let box = Self.box(of: header[2])
                    XCTAssertEqual(Self.isLinked(box), isGrouped, "the header bar's own split button, \(says)")
                    XCTAssertEqual(gtk_widget_has_css_class(header[2].widget, "raised") != 0, isGrouped,
                                   "the header bar's own split button raised, \(says)")
                    if isGrouped {
                        Self.assertOneGround(box, "the header bar's split button in a group of one, \(says)")
                    } else {
                        let ground = Self.ground(of: box)
                        XCTAssertEqual(ground.drawn, 0, "the header bar's split button alone is bare, \(says): \(ground)")
                        XCTAssertEqual(Set(ground.fills), [0], "the header bar's split button alone, \(says): \(ground)")
                    }
                    for (index, button) in feet.enumerated() {
                        let box = Self.box(of: button)
                        let ground = Self.ground(of: box)
                        XCTAssertFalse(Self.isLinked(box), "the foot's \(index) on no group's ground, \(says)")
                        XCTAssertEqual(gtk_widget_has_css_class(button.widget, "raised"), 0, "the foot's \(index), \(says)")
                        XCTAssertEqual(ground.drawn, 0, "the foot's \(index) bare, \(says): \(ground)")
                        XCTAssertEqual(Set(ground.fills), [0], "the foot's \(index) bare, \(says): \(ground)")
                    }
                }
            }
        }
    }

    /// An entry chosen from a button's menu behind the header bar's More acts and closes More, the bar built or kept.
    func testAnEntryChosenBehindTheHeaderBarsMoreClosesIt() throws {
        try onUIThread {
            try Self.proveMoreCloses { bars in (bars.overflowListForTesting, { bars.overflowButtons }) }
        }
    }

    /// An entry chosen from a button's menu behind the foot's More acts and closes More, the bar built or kept.
    func testAnEntryChosenBehindTheFootsMoreClosesIt() throws {
        try onUIThread {
            try Self.proveMoreCloses { bars in
                let foot = try XCTUnwrap(bars.bottomToolbar)
                return (foot.moreListForTesting, { foot.overflowButtons })
            }
        }
    }

    /// Opens the More whose rows and buttons `more` gives, and chooses from the menu of the button behind it: once
    /// as the bar was built, once after the page built again and the bar kept its button, then a setting; the
    /// button's menu opened and closed with nothing chosen leaves More open.
    private static func proveMoreCloses(
        _ more: (GTKPageBars) throws -> (list: GTKWidget, buttons: () -> [GTKButtonView])
    ) throws {
        let (exported, pinned) = (State(wrappedValue: 0), State(wrappedValue: false))
        let host = GTKRuntime.running {
            ExportsBehindMore(exported: exported.projectedValue, pinned: pinned.projectedValue)
        }
        let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
        let (list, buttons) = try more(bars)
        let popover = try XCTUnwrap(gtk_widget_get_ancestor(list, gtk_popover_get_type()))
        let button = try XCTUnwrap(buttons().first, "the button behind More")
        let menu = try XCTUnwrap(button.menu)
        // Its entries' actions, in the order the menu was made.
        let entries = menu.items.keys.compactMap { Int($0.dropFirst()) }.sorted().map { "\(menu.group).e\($0)" }
        let own = try XCTUnwrap(gtk_menu_button_get_popover(button.widget.opaque))
        let shown = { (popover: GTKWidget) in gtk_widget_get_visible(popover) != 0 }
        // More opened as the user opens it: by its own button.
        let moreButton = try XCTUnwrap(gtk_widget_get_parent(popover))
        let open = {
            gtk_menu_button_popup(moreButton.opaque)
            host.step()
        }

        open()
        XCTAssertTrue(shown(popover), "More stands open")
        gtk_menu_button_popup(button.widget.opaque)
        host.step()
        XCTAssertTrue(shown(own.of(GtkWidget.self)), "the button's menu stands open")
        gtk_menu_button_popdown(button.widget.opaque)
        host.step()
        XCTAssertTrue(shown(popover), "nothing chosen: More stays open")

        XCTAssertNotEqual(gtk_widget_activate_action_variant(button.widget, entries[0], nil), 0)
        host.step()
        XCTAssertEqual(exported.wrappedValue, 1, "the entry acted")
        XCTAssertFalse(shown(popover), "an entry chosen as the bar was built: More closed")

        host.settle { host.views(GTKTextView.self).contains { $0.text == "Exported 1" } }
        XCTAssertTrue(buttons().first === button, "the bar kept its button as the page built again")
        open()
        XCTAssertTrue(shown(popover), "More stands open again")
        XCTAssertNotEqual(gtk_widget_activate_action_variant(button.widget, entries[1], nil), 0)
        host.step()
        XCTAssertEqual(exported.wrappedValue, 11, "the submenu's entry acted")
        XCTAssertFalse(shown(popover), "an entry chosen from the bar as it was kept: More closed")

        host.settle { host.views(GTKTextView.self).contains { $0.text == "Exported 11" } }
        let kept = try XCTUnwrap(buttons().first)
        open()
        XCTAssertNotEqual(gtk_widget_activate_action_variant(kept.widget, entries[2], nil), 0)
        host.step()
        XCTAssertTrue(pinned.wrappedValue, "the setting's entry acted")
        XCTAssertFalse(shown(popover), "a setting chosen: More closed")
    }

    /// The box `button` stands in on its bar: its group's.
    private static func box(of button: GTKButtonView) -> GTKWidget {
        gtk_widget_get_parent(button.widget)!
    }

    /// Whether `box` is libadwaita's linked one.
    private static func isLinked(_ box: GTKWidget) -> Bool {
        gtk_widget_has_css_class(box, "linked") != 0
    }

    /// Where `widget` starts across `ancestor`, its window where none is given.
    private static func x(of widget: GTKWidget, in ancestor: GTKWidget? = nil) -> Double {
        var bounds = graphene_rect_t()
        _ = gtk_widget_compute_bounds(widget, ancestor ?? gtk_widget_get_ancestor(widget, gtk_window_get_type()), &bounds)
        return Double(bounds.origin.x)
    }

    /// What GTK draws of `box`, a group's: just under its top between its outer corners, at those corners, and above
    /// the words of each button - a split button's halves each.
    private static func ground(of box: GTKWidget) -> Ground {
        let width = Int(gtk_widget_get_width(box))
        var centers: [Double] = []
        for child in GTKTestHost.children(of: box) {
            let isSplit = String(cString: gtk_widget_get_css_name(child)) == "splitbutton"
            for part in isSplit ? GTKTestHost.children(of: child) : [child]
            where String(cString: gtk_widget_get_css_name(part)) != "separator" {
                var bounds = graphene_rect_t()
                _ = gtk_widget_compute_bounds(part, box, &bounds)
                centers.append(Double(bounds.origin.x + bounds.size.width / 2))
            }
        }
        let columns = Array(9..<max(9, width - 9))
        let top = GTKTestHost.pixels(of: box, at: columns.map { (Double($0), 1) }).map { $0 >> 24 }
        var ground = Ground()
        ground.clear = zip(columns, top).filter { $0.1 == 0 }.map(\.0)
        ground.drawn = columns.count - ground.clear.count
        ground.corners = GTKTestHost.pixels(of: box, at: [(0, 0), (Double(width - 1), 0)]).map { $0 >> 24 }
        ground.fills = GTKTestHost.pixels(of: box, at: centers.map { ($0, 2) })
        return ground
    }

    /// `box` stands on one ground: nothing just under its top is left to the bar - its buttons' corners square
    /// where two meet - its outer corners are round, and every button, a split button's halves each, stands on the
    /// same color.
    private static func assertOneGround(
        _ box: GTKWidget, _ what: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let ground = ground(of: box)
        XCTAssertEqual(ground.clear, [], "\(what): left to the bar - \(ground)", file: file, line: line)
        XCTAssertGreaterThan(ground.drawn, 10, "\(what): \(ground)", file: file, line: line)
        XCTAssertEqual(ground.corners, [0, 0], "\(what): round outer corners - \(ground)", file: file, line: line)
        XCTAssertEqual(Set(ground.fills).count, 1, "\(what): one color under all - \(ground)", file: file, line: line)
        XCTAssertNotEqual(ground.fills.first, 0, "\(what): \(ground)", file: file, line: line)
    }
}
