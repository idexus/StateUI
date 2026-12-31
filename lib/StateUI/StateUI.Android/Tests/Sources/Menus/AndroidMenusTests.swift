// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidMenusTests: XCTestCase {
    static var allTests: [(String, (AndroidMenusTests) -> () throws -> Void)] {
        [
            ("testAContextMenuIsWrittenAsTheUserAsksAndItsItemsRun", testAContextMenuIsWrittenAsTheUserAsksAndItsItemsRun),
            ("testAViewWhoseMenuGoesOffersNone", testAViewWhoseMenuGoesOffersNone),
            ("testAViewWhoseLongPressAndMenuGoTakesNone", testAViewWhoseLongPressAndMenuGoTakesNone),
            ("testEveryRowOfAShownMenuShowsItsWords", testEveryRowOfAShownMenuShowsItsWords),
            ("testAHeadingStandsAsTheLinePartingItsSection", testAHeadingStandsAsTheLinePartingItsSection),
        ]
    }

    /// A view with a context menu takes a long press; the menu is written as the user asks for it - an item, a
    /// submenu with an item that cannot be chosen, a line, a destructive item, and one that cannot be chosen
    /// shown as such rather than in the error color - and an item chosen runs.
    func testAContextMenuIsWrittenAsTheUserAsksAndItsItemsRun() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                Text("Row").contextMenu {
                    Button("Duplicate") { heard.values.append("duplicate") }
                    Menu("Move") {
                        Button("To the top") { heard.values.append("top") }.isEnabled(false)
                    }
                    Separator()
                    Button("Remove") { heard.values.append("remove") }.role(.destructive)
                    Button("Erase") { heard.values.append("erase") }.role(.destructive).isEnabled(false)
                }
            }
            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            XCTAssertTrue(Java.callBool(label.reference, JavaAPI.isLongClickable))

            let menu = TestMenus.empty()
            label.opensMenu(menu.reference)
            XCTAssertEqual(TestMenus.describe(menu), "Duplicate, Move [To the top (off)] | Remove (red), Erase (off)")

            for words in ["Duplicate", "To the top", "Remove", "Erase"] { TestMenus.choose(menu, words) }
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["duplicate", "remove"])
        }
    }

    /// A menu's heading stands on Android as the line parting its section - Android's menus head none - its words
    /// left out.
    func testAHeadingStandsAsTheLinePartingItsSection() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Text("Row").contextMenu {
                    Button("Copy") {}
                    Text("Size")
                    Button("Fit") {}
                }
            }
            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            let menu = TestMenus.empty()
            label.opensMenu(menu.reference)
            XCTAssertEqual(TestMenus.describe(menu), "Copy | Fit")
        }
    }

    /// The same view once its menu goes: no longer long-pressed for one, and written none.
    func testAViewWhoseMenuGoesOffersNone() throws {
        try onMainActor {
            let offers = State(wrappedValue: true)
            let host = AndroidRuntime.running {
                if offers.wrappedValue { return Text("Row").contextMenu { Button("Duplicate") } }
                return Text("Row")
            }
            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)

            offers.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertTrue(host.views(AndroidTextView.self).first === label, "the same view")
            XCTAssertFalse(Java.callBool(label.reference, JavaAPI.isLongClickable))
            let menu = TestMenus.empty()
            label.opensMenu(menu.reference)
            XCTAssertEqual(TestMenus.describe(menu), "")
        }
    }

    /// A view held, then given a menu, then neither - whichever went first - takes no long press: it is a text again.
    func testAViewWhoseLongPressAndMenuGoTakesNone() throws {
        try onMainActor {
            let holds = State(wrappedValue: true)
            let offers = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                switch (holds.wrappedValue, offers.wrappedValue) {
                case (true, false): return Text("Row").onLongPressed {}
                case (true, true): return Text("Row").onLongPressed {}.contextMenu { Button("Duplicate") }
                case (false, true): return Text("Row").contextMenu { Button("Duplicate") }
                case (false, false): return Text("Row")
                }
            }
            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            for (held, offered) in [(true, true), (false, true), (false, false)] {
                (holds.wrappedValue, offers.wrappedValue) = (held, offered)
                host.runtime.pump.turn()
                XCTAssertTrue(host.views(AndroidTextView.self).first === label, "the same view")
                XCTAssertEqual(Java.callBool(label.reference, JavaAPI.isLongClickable), held || offered,
                    "held \(held), a menu \(offered)")
            }

            (holds.wrappedValue, offers.wrappedValue) = (false, true)
            host.runtime.pump.turn()
            (holds.wrappedValue, offers.wrappedValue) = (true, true)
            host.runtime.pump.turn()
            (holds.wrappedValue, offers.wrappedValue) = (true, false)
            host.runtime.pump.turn()
            (holds.wrappedValue, offers.wrappedValue) = (false, false)
            host.runtime.pump.turn()
            XCTAssertFalse(Java.callBool(label.reference, JavaAPI.isLongClickable), "the menu first, then the hold")
        }
    }

    /// A menu shown with lines between its groups shows every row's words, the first row of a group included.
    func testEveryRowOfAShownMenuShowsItsWords() throws {
        try onMainActor {
            let host = AndroidRuntime.running { Text("Row") }
            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            let popup = TestMenus.over(TestContext.window)
            Java.frame {
                let menu = Java.callObject(popup.reference, JavaAPI.popupMenuItems)!
                AndroidMenus.fill(menu, view: label, [
                    .item(AndroidMenus.Item(text: "Duplicate")), .separator,
                    .menu("File", isEnabled: true, [.item(AndroidMenus.Item(text: "Open"))]), .separator,
                    .item(AndroidMenus.Item(text: "Remove")),
                ])
            }
            Java.call(popup.reference, JavaAPI.showPopupMenu)
            // The menu comes in as the window's animations let it: its rows read once each shows its words.
            var rows = TestMenus.shownRows(popup)
            for _ in 0..<150 {
                guard rows == "(no menu)" || rows.contains("(none)") else { break }
                TestWindow.run(for: 20)
                rows = TestMenus.shownRows(popup)
            }
            Java.call(popup.reference, TestMenus.dismiss)
            XCTAssertEqual(rows, "Duplicate, File, Remove")
        }
    }
}

/// Android's own menus, read back as words and chosen from by their words: `TestMenus.java`.
@MainActor
enum TestMenus {
    private static let owner = Java.findClass("stateui/android/test/TestMenus")
    private static let newMenu = Java.staticMethod(owner, "empty", "(Landroid/content/Context;)Landroid/view/Menu;")
    private static let describeMenu = Java.staticMethod(
        owner, "describe", "(Landroid/content/Context;Landroid/view/Menu;)Ljava/lang/String;")
    private static let chooseItem = Java.staticMethod(owner, "choose", "(Landroid/view/Menu;Ljava/lang/String;)Z")
    static let getMenu = Java.method(Java.findClass("android/widget/Toolbar"), "getMenu", "()Landroid/view/Menu;")
    private static let barActions = Java.staticMethod(owner, "onBar", "(Landroid/view/ViewGroup;)Ljava/lang/String;")
    private static let barForeground = Java.staticMethod(
        owner, "foreground", "(Landroid/widget/Toolbar;)Ljava/lang/String;")

    /// The actions standing on `bar` as it lays them out: each one's words and whether they are drawn "light" or
    /// "dark", or "picture" and the color it is drawn in, as ARGB in hexadecimal.
    static func onBar(_ bar: AndroidView) -> String {
        Java.frame { Java.callStaticObject(owner, barActions, .object(bar.reference)).map { Java.text($0) } ?? "" }
    }

    /// The bar's entries as Android lays them out, a line each in its menu's order: id, group, on the bar, words
    /// shown, enabled.
    static func laidOut(_ bar: AndroidView) -> [String] {
        let menu = JavaObject(Java.callObject(bar.reference, getMenu)!)
        let said = withExtendedLifetime(menu) {
            Java.frame {
                Java.callStaticObject(owner, barLaidOut, .object(bar.reference), .object(menu.reference)).map { Java.text($0) }
            }
        } ?? ""
        return said.split(separator: "\n").map(String.init)
    }

    private static let barLaidOut = Java.staticMethod(
        owner, "laidOut", "(Landroid/view/ViewGroup;Landroid/view/Menu;)Ljava/lang/String;")

    /// The color the bar's title stands in and its overflow's picture is drawn in.
    static func foreground(of bar: AndroidView) -> String {
        Java.frame { Java.callStaticObject(owner, barForeground, .object(bar.reference)).map { Java.text($0) } ?? "" }
    }

    private static let overWindow = Java.staticMethod(
        owner, "over", "(Landroid/app/Activity;)Landroid/widget/PopupMenu;")
    private static let rowsShown = Java.staticMethod(owner, "shownRows", "(Landroid/widget/PopupMenu;)Ljava/lang/String;")
    /// Takes a shown menu away.
    static let dismiss = Java.method(JavaAPI.popupMenu, "dismiss", "()V")

    /// A menu popping up over the activity's window, empty until a test writes it.
    static func over(_ activity: JavaObject) -> JavaObject {
        JavaObject(Java.callStaticObject(owner, overWindow, .object(activity.reference))!)
    }

    /// The words each row of the shown menu shows within the row, ", " between rows, "(none)" for a row showing
    /// none, "(no menu)" where none shows a row.
    static func shownRows(_ popup: JavaObject) -> String {
        Java.frame { Java.callStaticObject(owner, rowsShown, .object(popup.reference)).map { Java.text($0) } ?? "" }
    }

    /// An empty menu, as a context menu is before its view writes it.
    static func empty() -> JavaObject {
        JavaObject(Java.callStaticObject(owner, newMenu, .object(TestContext.context.reference))!)
    }

    /// Each entry's words: a submenu's in brackets, ", " within a group, " | " between groups; " (off)",
    /// " (red)" and " (picture)" where an item cannot be chosen, is destructive, or has a picture - " (dimmed
    /// picture)" where it is drawn translucent.
    static func describe(_ menu: JavaObject) -> String {
        Java.frame {
            Java.callStaticObject(
                owner, describeMenu, .object(TestContext.context.reference), .object(menu.reference)
            ).map { Java.text($0) } ?? ""
        }
    }

    /// Chooses the item that says `words`, as a touch does.
    @discardableResult
    static func choose(_ menu: JavaObject, _ words: String) -> Bool {
        let text = Java.string(words)
        defer { Java.release(local: text) }
        return Java.callStaticBool(owner, chooseItem, .object(menu.reference), .object(text))
    }
}
