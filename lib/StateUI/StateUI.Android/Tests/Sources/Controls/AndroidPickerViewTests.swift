// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidPickerViewTests: XCTestCase {
    static var allTests: [(String, (AndroidPickerViewTests) -> () throws -> Void)] {
        [
            ("testColoredTabsStillDistinguishTheSelection", testColoredTabsStillDistinguishTheSelection),
            ("testTheFieldShowsTheSelectionOrTheTitleWithoutOne", testTheFieldShowsTheSelectionOrTheTitleWithoutOne),
            ("testAUsersSelectionIsReportedAndTheProgramsIsNot", testAUsersSelectionIsReportedAndTheProgramsIsNot),
            ("testARadioGroupOffersTheValuesAndTellsTheUsersCheck", testARadioGroupOffersTheValuesAndTellsTheUsersCheck),
            ("testAChoicesLookComesGoesAndReachesNewOptions", testAChoicesLookComesGoesAndReachesNewOptions),
            ("testSegmentsThatDoNotFitARowStandOneAboveAnother", testSegmentsThatDoNotFitARowStandOneAboveAnother),
            ("testATabsIconIsDrawnInTheThemesColorUnlessItIsGivenOne", testATabsIconIsDrawnInTheThemesColorUnlessItIsGivenOne),
            ("testABarAtItsNaturalWidthCutsNoTabsWords", testABarAtItsNaturalWidthCutsNoTabsWords),
            ("testAPictureStandsWithItsWordsInWiderRoom", testAPictureStandsWithItsWordsInWiderRoom),
            ("testAClosedFieldOfItsOwnWidthShowsItsWordsWhole", testAClosedFieldOfItsOwnWidthShowsItsWordsWhole),
        ]
    }

    /// The first row is the title: none selected shows it, a selection shows the row after its index.
    func testTheFieldShowsTheSelectionOrTheTitleWithoutOne() throws {
        try onMainActor {
            let selected = State<String?>(wrappedValue: nil)
            let host = AndroidRuntime.running {
                Picker(["S", "M", "L"], selection: selected.projectedValue).placeholder("Size")
            }
            host.layOut()
            let picker = try XCTUnwrap(host.views(AndroidPickerView.self).first)
            XCTAssertEqual(Self.shown(by: picker), "Size")

            selected.wrappedValue = "L"
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertEqual(Self.shown(by: picker), "L")
        }
    }

    /// Android's echo of the program's selection - sent as it measures, or after its next layout - is kept back;
    /// the user's selection lands on the state as its value.
    func testAUsersSelectionIsReportedAndTheProgramsIsNot() throws {
        try onMainActor {
            let selected = State(wrappedValue: "S")
            let heard = Received<String>()
            let sizes = ["S", "M", "L"]
            let host = AndroidRuntime.running {
                Picker(sizes, selection: selected.projectedValue)
                    .onSelectionChanged { heard.values.append(selected.wrappedValue) }
            }
            host.layOut()
            let picker = try XCTUnwrap(host.views(AndroidPickerView.self).first)
            XCTAssertEqual(heard.values, [], "Android's echo of the program's selection of S, as it measured")

            // What an application's first layout sends: the row a spinner starts on, then the program's again.
            Self.select(row: 0, on: picker)
            Self.select(row: 1, on: picker)
            XCTAssertEqual(heard.values, [], "a report of the row the program's selection stands on is its echo")

            Self.select(row: 3, on: picker)
            XCTAssertEqual(heard.values, ["L"])
            XCTAssertEqual(selected.wrappedValue, "L")
        }
    }

    /// A picker offered as radio buttons is a radio group of the values, the program's check standing and the
    /// user's told as the value.
    func testARadioGroupOffersTheValuesAndTellsTheUsersCheck() throws {
        try onMainActor {
            let selected = State(wrappedValue: "M")
            let host = AndroidRuntime.running {
                Picker(["S", "M", "L"], selection: selected.projectedValue).kind(.radio)
            }
            host.layOut()
            let picker = try XCTUnwrap(host.views(AndroidPickerView.self).first)
            XCTAssertEqual(picker.kind, .radio)
            XCTAssertEqual(Java.callStaticInt(AndroidDriver.testPicker, AndroidDriver.chosenPlace, .object(picker.reference)), 1)

            Java.callStatic(AndroidDriver.testPicker, AndroidDriver.tapChoice, .object(picker.reference), .int(2))
            XCTAssertEqual(selected.wrappedValue, "L")
        }
    }

    /// Segments - radio buttons, Android having no segmented control - stand in a row while their own widths fit the
    /// picker's room, and one above another where they would not, each option's words whole on one line.
    func testSegmentsThatDoNotFitARowStandOneAboveAnother() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Picker(["Automatic", "Switch", "Checkbox", "Button"], selection: State(wrappedValue: "Switch").projectedValue)
                        .kind(.segmented)
                        .width(160)
                    Picker(["S", "M", "L"], selection: State(wrappedValue: "M").projectedValue)
                        .kind(.segmented)
                        .width(300)
                }
                .alignment(horizontal: .start)
            }
            host.layOut()
            let pickers = host.views(AndroidPickerView.self)
            XCTAssertEqual(pickers.count, 2)
            guard pickers.count == 2 else { return }
            let orientation = Java.method(JavaAPI.choices, "getOrientation", "()I")
            let lines = Java.method(Java.findClass("android/widget/TextView"), "getLineCount", "()I")

            XCTAssertEqual(Java.callInt(pickers[0].reference, orientation), 1, "one above another: the row would not fit")
            XCTAssertEqual(Java.callInt(pickers[1].reference, orientation), 0, "a row: it fits")
            for index in 0..<Java.callInt(pickers[0].reference, TestJava.getChildCount) {
                Java.frame {
                    guard let option = Java.callObject(pickers[0].reference, TestJava.getChildAt, .int(index)) else { return }
                    XCTAssertEqual(Java.callInt(option, lines), 1, "option \(index)'s words on one line")
                }
            }
        }
    }

    /// Radio buttons and segments take the words' size and color they are given, the platform's again once they are
    /// given none, and options that come after take the look given.
    func testAChoicesLookComesGoesAndReachesNewOptions() throws {
        try onMainActor {
            for kind in [PickerKind.radio, .segmented] {
                let host = AndroidRuntime.running {
                    Picker(["S", "M"], selection: State(wrappedValue: "S").projectedValue).kind(kind)
                }
                let picker = try XCTUnwrap(host.views(AndroidPickerView.self).first)
                @MainActor func looks() -> [String] {
                    let count = Java.callInt(picker.reference, TestJava.getChildCount)
                    return (0..<count).map { index in
                        Java.frame {
                            guard let button = Java.callObject(picker.reference, TestJava.getChildAt, .int(index)) else {
                                return "none"
                            }
                            let size = Java.callFloat(button, TestJava.getTextSize)
                            let color = UInt32(bitPattern: Java.callInt(button, TestJava.getCurrentTextColor))
                            return "\(Int(size)) #\(String(color, radix: 16))"
                        }
                    }
                }
                let platform = looks()
                var big = TextLook()
                big.size = 30
                big.color = .color(red: 255, green: 0, blue: 0, alpha: 255)

                picker.setLook(big, alignment: .start)
                let given = looks()
                XCTAssertTrue(given.allSatisfy { $0.hasSuffix("#ffff0000") }, "\(kind) given: \(given)")
                XCTAssertNotEqual(given, platform)
                picker.setLook(TextLook(), alignment: .start)
                XCTAssertEqual(looks(), platform, "\(kind): the platform's again")

                picker.setLook(big, alignment: .start)
                picker.setOptions(["S", "M", "L"].map { ShownChoice($0, picture: nil) }, selectedIndex: 0, writeSelection: true, title: "")
                XCTAssertEqual(looks(), [given[0], given[0], given[0]], "\(kind): new options take the look")
            }
        }
    }

    /// A tab's icon - on a picker's bar and on a tabbed view's row - is drawn as a radio button's is, in the theme's color for a
    /// control's icon, in the color the words are given, and in the theme's again once they are given none.
    func testATabsIconIsDrawnInTheThemesColorUnlessItIsGivenOne() {
        onMainActor {
            let pictures = ["S", "M"].map { ShownChoice($0, picture: .icon(.home)) }
            let ink = { (view: AndroidView) in
                (0..<2).map { UInt32(bitPattern: Java.callStaticInt(TestJava.testPictures, TestJava.choiceInk, .object(view.reference), .int(Int32($0)))) }
            }
            let radio = AndroidPickerView(kind: .radio)
            radio.setOptions(pictures, selectedIndex: 0, writeSelection: true, title: "")
            let theme = ink(radio)
            XCTAssertEqual(theme.count { $0 & 0xFFFFFF != 0 }, 2, "\(theme.map { String($0, radix: 16) })")

            let row = AndroidTabsView()
            var tabs = AndroidTabView.Row()
            tabs.tabs = pictures
            row.show(tabs, selected: 0)
            XCTAssertEqual(ink(row), theme, "a tabbed view's")

            let bar = AndroidPickerView(kind: .tabBar)
            bar.setOptions(pictures, selectedIndex: 0, writeSelection: true, title: "")
            XCTAssertEqual(ink(bar), theme, "a picker's")
            var red = TextLook()
            red.color = .color(red: 255, green: 0, blue: 0, alpha: 255)
            bar.setLook(red, alignment: .start)
            XCTAssertEqual(ink(bar), [0xFFFF0000, 0xFFFF0000], "in the words' color")
            bar.setLook(TextLook(), alignment: .start)
            XCTAssertEqual(ink(bar), theme, "the theme's again")
        }
    }

    /// A bar standing at the width it asks shares it equally among its tabs, so it asks for as many of the widest as it has:
    /// no tab's words break or are cut.
    func testABarAtItsNaturalWidthCutsNoTabsWords() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                HStack {
                    Picker(["A", "A much longer name"], selection: State(wrappedValue: "A").projectedValue).kind(.tabBar)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let bar = try XCTUnwrap(host.views(AndroidPickerView.self).first)
            let (lines, asked, given) = Java.frame {
                let tab = Java.callObject(bar.reference, TestJava.getChildAt, .int(1))!
                let given = Java.callInt(tab, TestJava.getWidth)
                let lines = Java.callInt(tab, TestJava.getLineCount)
                Java.call(tab, JavaAPI.measure, .int(0), .int(0))
                return (lines, Java.callInt(tab, TestJava.getMeasuredWidth), given)
            }
            XCTAssertEqual(lines, 1)
            XCTAssertGreaterThanOrEqual(given, asked, "as wide as its words")
        }
    }

    /// A picture stands with its words in room wider than the two: in the closed field on every side of them, and before or
    /// after a tab's, in the tab's middle.
    func testAPictureStandsWithItsWordsInWiderRoom() throws {
        try onMainActor {
            for (kind, sides) in [(PickerKind.menu, IconSide.allCases), (.tabBar, [.start, .end])] {
                let side = State(wrappedValue: sides[0])
                let host = AndroidRuntime.running {
                    VStack {
                        Picker(["A", "B"], selection: State(wrappedValue: "A").projectedValue) {
                            Label($0, icon: .home).iconSide(side.projectedValue)
                        }
                        .kind(kind).width(300)
                    }
                }
                for next in sides {
                    side.wrappedValue = next
                    host.layOut()
                    let picker = try XCTUnwrap(host.views(AndroidPickerView.self).first)
                    let spare = Java.callStaticInt(
                        AndroidDriver.testPicker, AndroidDriver.spare, .object(picker.reference), .int(0))
                    XCTAssertLessThanOrEqual(abs(spare), 2, "\(kind), \(next)")
                }
            }
        }
    }

    /// A CLOSED FIELD NARROWER THAN ITS ROOM SHOWS ITS WORDS WHOLE, whichever option it stands on: a row beside a spacer
    /// gives it the width it asks for, and it asks for what its words take.
    func testAClosedFieldOfItsOwnWidthShowsItsWordsWhole() throws {
        try onMainActor {
            let (chosen, path) = (State(wrappedValue: 0), State(wrappedValue: [Int]()))
            let words = ["Rising", "Growing", "From outside"]
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    Text("Root")
                } destination: { _ in
                    ScrollView {
                        VStack {
                            HStack {
                                Picker(Array(words.indices), selection: chosen.projectedValue) { words[$0] }
                                Spacer()
                            }
                        }
                        .padding(40)
                    }
                }
            }
            defer { host.finish() }
            host.layOut()
            path.wrappedValue = [1]
            host.runtime.pump.turn()
            host.layOut()
            let picker = try XCTUnwrap(host.views(AndroidPickerView.self).first)
            for place in words.indices {
                chosen.wrappedValue = place
                host.runtime.pump.turn()
                host.layOut()
                let cut = Java.callStaticInt(AndroidDriver.testPicker, AndroidDriver.cut, .object(picker.reference))
                XCTAssertEqual(cut, 0, "\(words[place]) is cut")
            }
        }
    }

    /// The words the closed field shows.
    @MainActor
    private static func shown(by picker: AndroidPickerView) -> String? {
        Java.frame {
            guard let field = Java.callObject(picker.reference, TestJava.getSelectedView) else { return nil }
            return Java.text(Java.callObject(field, JavaAPI.getText).flatMap { Java.callObject($0, JavaAPI.toString) })
        }
    }

    /// Android's report that `row` is selected, as it sends it after a layout.
    @MainActor
    private static func select(row: Int32, on picker: AndroidPickerView) {
        Java.call(
            picker.reference, TestJava.onItemSelected, .object(nil), .object(nil), .int(row), .long(Int64(row)))
    }

    func testColoredTabsStillDistinguishTheSelection() throws {
        try onMainActor {
            let selected = State(wrappedValue: "Home")
            let host = AndroidRuntime.running(reducesMotion: true) {
                Picker(["Home", "Search"], selection: selected.projectedValue) {
                    Label($0, icon: $0 == "Home" ? .home : .search)
                }
                .kind(.tabBar).textColor(.red)
            }
            defer { host.finish() }
            host.layOut()
            let bar = try XCTUnwrap(host.views(AndroidPickerView.self).first)

            @MainActor func alpha(_ index: Int32) -> Float {
                Java.frame {
                    let tab = Java.callObject(
                        bar.reference, TestJava.getChildAt, .int(index))!
                    return Java.callFloat(tab, JavaAPI.getAlpha)
                }
            }

            XCTAssertGreaterThan(alpha(0), alpha(1),
                                 "a written color erased the selected tab")
            selected.wrappedValue = "Search"
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertGreaterThan(alpha(1), alpha(0),
                                 "the visible mark follows the selection")
        }
    }
}
