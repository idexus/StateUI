// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIApple
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitPickerViewTests: XCTestCase {
    func testNativeSegmentActionsUpdateTheOtherPresentationsOfTheSameValue() throws {
        let size = State<String?>(wrappedValue: "Medium")
        let options = ["Small", "Medium", "Large"]
        let host = AppKitRuntime.running {
            VStack {
                Picker(options, selection: size.projectedValue)
                Picker(options, selection: size.projectedValue).kind(.segmented)
                Picker(options, selection: size.projectedValue) { Label($0, icon: .star) }.kind(.segmented)
                Picker(options, selection: size.projectedValue).kind(.radio)
            }
        }
        defer { host.finish() }
        let controls = host.nativeViews(AppKitSegmentedPickerView.self)
        XCTAssertEqual(controls.count, 2)
        let menu = try XCTUnwrap(host.nativeViews(AppKitPickerView.self).first)
        let radio = try XCTUnwrap(host.nativeViews(AppKitRadioPickerView.self).first)
        for segments in controls {
            XCTAssertNotNil(segments.action)
            XCTAssertTrue(segments.target === segments)
            for index in [2, 0, 1] {
                segments.selectedSegment = index
                XCTAssertTrue(segments.sendAction(segments.action, to: segments.target))
                host.runtime.pump.turn()
                host.displayFrameForTesting()
                XCTAssertEqual(size.wrappedValue, options[index])
                XCTAssertEqual(menu.indexOfSelectedItem, index)
                XCTAssertEqual(radio.indexOfSelectedItem, index)
                XCTAssertEqual(controls.map(\.selectedSegment), [index, index])
            }
        }
    }

    @MainActor
    func testItemsPlaceholderAndSelectionFormOneNativeSnapshot() {
        let picker = AppKitPickerView()

        picker.apply(
            items: ["Small", "Medium", "Large"].map { ShownChoice($0, picture: nil) },
            selectedIndex: 1,
            writeSelection: true,
            title: "Size",
            font: .systemFont(ofSize: 15),
            textColor: .systemPurple,
            tint: .systemOrange,
            alignment: .center,
            enabled: false,
            open: false,
            writeOpen: false)

        XCTAssertEqual(picker.itemTitles, ["Small", "Medium", "Large"])
        XCTAssertEqual(picker.indexOfSelectedItem, 1)
        XCTAssertEqual(picker.titleOfSelectedItem, "Medium")
        XCTAssertEqual(picker.font?.pointSize, 15)
        XCTAssertFalse(picker.isEnabled)
        XCTAssertEqual(picker.contentTintForTesting, .systemOrange)
    }

    @MainActor
    func testNoSelectionUsesTheTitleWithoutInventingAnItem() {
        let picker = AppKitPickerView()

        picker.apply(
            items: ["One", "Two"].map { ShownChoice($0, picture: nil) },
            selectedIndex: -1,
            writeSelection: true,
            title: "Choose",
            font: .systemFont(ofSize: 13),
            textColor: .labelColor,
            tint: .systemOrange,
            alignment: .start,
            enabled: true,
            open: false,
            writeOpen: false)

        XCTAssertEqual(picker.itemTitles, ["One", "Two"])
        XCTAssertEqual(picker.indexOfSelectedItem, -1)
        XCTAssertEqual(picker.title, "Choose")
    }

    /// A field is one line tall: a picture asked over its words, or under them, stands before them and inside it, and one
    /// asked after them there.
    func testAFieldsPictureStaysInItsLine() {
        let picker = AppKitPickerView()
        picker.picture = { _ in NSImage(size: NSSize(width: 16, height: 16)) }
        let positions: [(IconSide, NSControl.ImagePosition)] = [
            (.automatic, .imageLeading), (.start, .imageLeading), (.end, .imageTrailing),
            (.top, .imageLeading), (.bottom, .imageLeading),
        ]
        for (side, position) in positions {
            picker.apply(
                items: [ShownChoice("Home", picture: HostPicture(ImageSource.home, dark: false), side: side)], selectedIndex: 0, writeSelection: true, title: "",
                font: .systemFont(ofSize: 13), textColor: .labelColor, tint: nil, alignment: .start, enabled: true,
                open: false, writeOpen: false)
            XCTAssertEqual((picker.presentedControl as? NSPopUpButton)?.imagePosition, position, "\(side)")
            XCTAssertEqual((picker.presentedControl as? NSPopUpButton)?.imageHugsTitle, true, "beside its words, not across the field")
        }
    }

    /// Over a radio button's words, or under them, its picture stands in their middle.
    func testARadioButtonsPictureStandsInTheMiddleOfItsWords() {
        let glyph = NSAttributedString(attachment: NSTextAttachment())
        for side in IconSide.allCases {
            let face = ShownChoice("Home", picture: HostPicture(ImageSource.home, dark: false), side: side).face(glyph)
            let style = face.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
            XCTAssertEqual(style?.alignment == .center, side == .top || side == .bottom, "\(side)")
        }
    }

    @MainActor
    func testProgramWritesAreSilentAndUserSelectionReportsOnce() {
        let picker = AppKitPickerView()
        var selections: [Int] = []
        picker.onSelectionChanged = { selections.append($0) }

        picker.apply(
            items: ["One", "Two", "Three"].map { ShownChoice($0, picture: nil) },
            selectedIndex: 0,
            writeSelection: true,
            title: nil,
            font: .systemFont(ofSize: 13),
            textColor: .labelColor,
            tint: nil,
            alignment: .start,
            enabled: true,
            open: false,
            writeOpen: false)
        picker.chooseForTesting(index: 2)

        XCTAssertEqual(selections, [2])
        XCTAssertEqual(picker.indexOfSelectedItem, 2)
    }

    @MainActor
    func testReplacingItemsClampsAnInvalidSelectionToNone() {
        let picker = AppKitPickerView()
        picker.apply(
            items: ["One", "Two", "Three"].map { ShownChoice($0, picture: nil) },
            selectedIndex: 2,
            writeSelection: true,
            title: nil,
            font: .systemFont(ofSize: 13),
            textColor: .labelColor,
            tint: nil,
            alignment: .start,
            enabled: true,
            open: false,
            writeOpen: false)

        picker.apply(
            items: ["Only"].map { ShownChoice($0, picture: nil) },
            selectedIndex: 2,
            writeSelection: false,
            title: "Choose",
            font: .systemFont(ofSize: 13),
            textColor: .labelColor,
            tint: nil,
            alignment: .start,
            enabled: true,
            open: false,
            writeOpen: false)

        XCTAssertEqual(picker.indexOfSelectedItem, -1)
        XCTAssertEqual(picker.title, "Choose")
    }

    @MainActor
    func testUserMenuLifecycleReportsOpenThenClose() {
        let picker = AppKitPickerView()
        let menu = NSMenu()
        var events: [String] = []
        picker.onOpened = { events.append("opened") }
        picker.onClosed = { events.append("closed") }

        picker.menuWillOpen(menu)
        picker.menuDidClose(menu)

        XCTAssertEqual(events, ["opened", "closed"])
    }

    /// A picker's values become the native items of the control its presentation makes: a pop-up button's, a
    /// segmented control's segments, a column of radio buttons.
    @MainActor
    func testEachPresentationMakesItsOwnControl() throws {
        let size = State<String?>(wrappedValue: nil)
        let host = AppKitRuntime.running {
            VStack {
                Picker(["Small", "Medium", "Large"], selection: size.projectedValue)
                Picker(["One", "Two"], selection: size.projectedValue).kind(.segmented)
                Picker(["A", "B", "C"], selection: size.projectedValue).kind(.radio)
            }
        }
        defer { host.finish() }

        XCTAssertEqual(host.nativeViews(AppKitPickerView.self).map(\.itemTitles), [["Small", "Medium", "Large"]])
        XCTAssertEqual(host.nativeViews(AppKitSegmentedPickerView.self).map(\.itemTitles), [["One", "Two"]])
        XCTAssertEqual(host.nativeViews(AppKitRadioPickerView.self).map(\.itemTitles), [["A", "B", "C"]])
    }

    /// The item a user selects lands on the state as the value at its place, in every presentation.
    @MainActor
    func testTheUsersSelectionLandsAsItsValue() throws {
        let size = State<String?>(wrappedValue: nil)
        let host = AppKitRuntime.running {
            VStack {
                Picker(["Small", "Medium", "Large"], selection: size.projectedValue)
                Picker(["Small", "Medium", "Large"], selection: size.projectedValue).kind(.radio)
            }
        }
        defer { host.finish() }

        try XCTUnwrap(host.nativeViews(AppKitPickerView.self).first).chooseForTesting(index: 2)
        XCTAssertEqual(size.wrappedValue, "Large")
        try XCTUnwrap(host.nativeViews(AppKitRadioPickerView.self).first).chooseForTesting(index: 0)
        XCTAssertEqual(size.wrappedValue, "Small")
    }

    /// A picker told to open asks its native menu to open, once it stands in a
    /// window. The test stands in for the pop-up button's click, whose menu
    /// tracking would hold the run loop until a user ended it.
    @MainActor
    func testAPickerToldToOpenOpensItsNativeMenu() throws {
        var opened: [AppKitPickerView] = []
        AppKitPickerView.opensMenuForTesting = { opened.append($0) }
        defer { AppKitPickerView.opensMenuForTesting = nil }

        let host = AppKitRuntime.running {
            Picker(["Small", "Medium", "Large"], selection: State<String?>(wrappedValue: nil).projectedValue).isOpen(true)
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.nativeViews(AppKitPickerView.self).first)

        // The menu opens on a later turn of the main queue: turns of the run loop, not the time a busy machine takes.
        for _ in 0..<300 {
            guard opened.isEmpty else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }

        XCTAssertEqual(opened.count, 1)
        XCTAssertTrue(opened.first === picker)
    }

    /// A list the program opened is no opening of the user's, but the user's
    /// closing it is heard: the handbook's picker reports the user's close.
    @MainActor
    func testTheUsersCloseOfAListTheProgramOpenedIsHeard() throws {
        var opened: [AppKitPickerView] = []
        AppKitPickerView.opensMenuForTesting = { opened.append($0) }
        defer { AppKitPickerView.opensMenuForTesting = nil }

        let host = AppKitRuntime.running {
            Picker(["Small", "Medium", "Large"], selection: State<String?>(wrappedValue: nil).projectedValue).isOpen(true)
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.nativeViews(AppKitPickerView.self).first)
        for _ in 0..<300 {
            guard opened.isEmpty else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        var events: [String] = []
        picker.onOpened = { events.append("opened") }
        picker.onClosed = { events.append("closed") }

        let menu = NSMenu()
        picker.menuWillOpen(menu)
        picker.menuDidClose(menu)

        XCTAssertEqual(events, ["closed"])
    }

    /// Where a picker's text stands reaches its native pop-up button and each
    /// of its items.
    @MainActor
    func testAPickersTextAlignmentComesThroughTheHost() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var picker = HostPatch(id: .named("picker"), type: .picker)
        picker.properties = [
            .options: .strings(["One", "Two"]),
            .horizontalTextAlignment: .enumeration(TextAlignment.center.rawValue),
        ]
        host.applyForTesting(tree(picker))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("picker")))
        let button = try XCTUnwrap(native.subviews.compactMap { $0 as? NSPopUpButton }.first)
        XCTAssertEqual(button.alignment, .center)
        XCTAssertEqual(
            button.itemArray.map {
                ($0.attributedTitle?.attribute(.paragraphStyle, at: 0, effectiveRange: nil)
                    as? NSParagraphStyle)?.alignment
            },
            [.center, .center])
    }
}

#endif
