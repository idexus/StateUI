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
                    ControlGroup {
                        split("Save")
                        picture("Add")
                    }
                    if grouped { ControlGroup { split("Keep") } } else { split("Keep") }
                }
                .toolbar(.bottom) {
                    ControlGroup {
                        picture("Pin")
                        split("Store")
                    }
                    ControlGroup {
                        picture("Flag")
                        picture("Mark")
                    }
                    if grouped { ControlGroup { split("Send") } } else { split("Send") }
                }
                .pageTitle("Notes")
        } destination: { _ in
            Text("Note")
        }
    }

    private func split(_ title: String) -> ToolbarButton {
        ToolbarButton(title).menu(.split) { MenuItem("\(title) a copy") }
    }

    private func picture(_ title: String) -> ToolbarButton {
        ToolbarButton(title).icon("test_wide.png")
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
    /// A split button in a group its author declares stands on the group's ground as the buttons beside it do - on
    /// the header bar and at the foot, in both directions, in a group of one too, as the group comes and goes -
    /// and one standing alone stays bare.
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
                    Self.assertOneGround(Self.box(of: feet[0]), "the foot's picture and split button, \(says)")
                    Self.assertOneGround(Self.box(of: feet[2]), "the foot's two pictures, \(says)")
                    for (split, bar) in [(header[2], "the header bar's"), (feet[4], "the foot's")] {
                        let box = Self.box(of: split)
                        XCTAssertEqual(Self.isLinked(box), isGrouped, "\(bar) own split button, \(says)")
                        XCTAssertEqual(gtk_widget_has_css_class(split.widget, "raised") != 0, isGrouped,
                                       "\(bar) own split button raised, \(says)")
                        if isGrouped {
                            Self.assertOneGround(box, "\(bar) split button in a group of one, \(says)")
                        } else {
                            let ground = Self.ground(of: box)
                            XCTAssertEqual(ground.drawn, 0, "\(bar) split button alone is bare, \(says): \(ground)")
                            XCTAssertEqual(Set(ground.fills), [0], "\(bar) split button alone, \(says): \(ground)")
                        }
                    }
                }
            }
        }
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
