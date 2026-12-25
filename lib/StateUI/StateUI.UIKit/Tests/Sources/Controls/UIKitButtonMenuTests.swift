// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A button holding a menu says so with an arrow of the host's: pointing down after its words where a tap opens the
/// menu - not UIKit's up-and-down indicator, which says a choice - and of its own where the tap is the button's, since
/// UIKit draws no split button.
@MainActor
final class UIKitButtonMenuTests: XCTestCase {
    /// A button whose tap opens its menu wears an arrow pointing down after its words - a mark, the whole button
    /// taking the tap - not UIKit's up-and-down indicator, which says a choice.
    func testAButtonOpeningAMenuWearsAnArrowDown() throws {
        let host = UIKitRuntime.running {
            Menu("Share") { Button("Mail") }.padding(horizontal: 16, vertical: 8)
        }
        defer { host.finish() }

        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        XCTAssertTrue(button.showsMenuAsPrimaryAction)
        XCTAssertNotEqual(button.configuration?.indicator, .popup)
        button.frame = CGRect(x: 0, y: 0, width: 140, height: 44)
        button.layoutIfNeeded()
        let arrow = try XCTUnwrap(button.subviews.compactMap { $0 as? UIButton }.first)
        XCTAssertFalse(arrow.isUserInteractionEnabled, "the button takes the tap")
        XCTAssertNil(arrow.menu)
        XCTAssertEqual(arrow.frame.maxX, button.bounds.maxX - 16, accuracy: 0.5, "inside the padding: \(arrow.frame)")
    }

    /// A split button's tap is its own, and an arrow at its trailing edge - a button of its own, inside the room the
    /// button keeps for it - opens the menu with a tap.
    func testASplitButtonsArrowOpensItsMenu() throws {
        let host = UIKitRuntime.running {
            Button("Save") {}.menu {
                Button("Save as")
                Button("Save a copy")
            }
        }
        defer { host.finish() }

        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        XCTAssertFalse(button.showsMenuAsPrimaryAction, "the tap is the button's own")
        button.frame = CGRect(x: 0, y: 0, width: 160, height: 44)
        button.layoutIfNeeded()
        let arrow = try XCTUnwrap(button.subviews.compactMap { $0 as? UIButton }.first { $0.menu != nil })
        XCTAssertTrue(arrow.showsMenuAsPrimaryAction)
        XCTAssertEqual(arrow.menu?.children.map { $0.title }, ["Save as", "Save a copy"])
        XCTAssertEqual(arrow.frame.maxX, button.bounds.maxX, accuracy: 0.5, "\(arrow.frame)")
        XCTAssertGreaterThanOrEqual(
            button.configuration?.contentInsets.trailing ?? 0, arrow.frame.width, "the words keep clear of the arrow")
    }

    /// A split button's arrow says to VoiceOver what the library's words say of the menu behind it, in the system's
    /// language.
    func testASplitButtonsArrowIsNamedInTheSystemsLanguage() throws {
        let locale = StandardEnvironment.locale
        let before = HostUserLocale(
            language: locale.language, timeZone: locale.timeZone,
            uses24HourClock: locale.uses24HourClock, firstDayOfWeek: locale.firstDayOfWeek,
            isMetric: locale.isMetric, writingDirection: locale.writingDirection, languages: locale.languages)
        defer { HostBoundary.setUserLocale(before) }
        HostBoundary.setUserLocale(HostUserLocale(
            language: "pl-PL", timeZone: before.timeZone, uses24HourClock: true,
            firstDayOfWeek: before.firstDayOfWeek, isMetric: true, writingDirection: .leftToRight))
        let host = UIKitRuntime.running {
            Button("Save") {}.menu { Button("Save as") }
        }
        defer { host.finish() }

        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let arrow = try XCTUnwrap(button.subviews.compactMap { $0 as? UIButton }.first { $0.menu != nil })
        XCTAssertEqual(arrow.accessibilityLabel, "Więcej")
    }

    /// A button holding a context menu keeps its tap, holds no menu of its own and shows no arrow: UIKit offers the
    /// context menu as any view's, held; a button whose tap opens its menu may leave its arrow out.
    func testAButtonsContextMenuIsHeldAndAMenuMayLeaveItsArrowOut() throws {
        let host = UIKitRuntime.running {
            VStack {
                Button("Save") {}.contextMenu { Button("Save as") }
                Menu { Button("Mail") } label: { Label("More", icon: .more) }.shows(.iconOnly).showsMenuArrow(false)
            }
        }
        defer { host.finish() }

        let buttons = host.views(UIKitButtonView.self)
        XCTAssertFalse(buttons[0].showsMenuAsPrimaryAction, "the tap is the button's own")
        XCTAssertNil(buttons[0].menu, "no menu of its own")
        XCTAssertEqual(buttons[0].interactions.filter { $0 is UIContextMenuInteraction }.count, 1, "its context menu, held")
        XCTAssertFalse(buttons[0].subviews.contains { $0 is UIButton }, "no arrow")
        XCTAssertTrue(buttons[1].showsMenuAsPrimaryAction)
        XCTAssertFalse(buttons[1].subviews.contains { $0 is UIButton }, "the arrow left out")
    }

    /// An icon alone opening a menu is placed with room for its arrow, which stands clear of the picture.
    func testAnIconAlonesArrowStandsClearOfIt() throws {
        let shows = State(wrappedValue: true)
        let host = UIKitRuntime.running {
            HStack {
                Menu { Button("Mail") } label: { Label("More", icon: .more) }.shows(.iconOnly).showsMenuArrow(shows.wrappedValue)
                    .background(Color(hex: 0x8E6BF0)).shape(.capsule).padding(horizontal: 16, vertical: 11)
                Menu { Button("Mail") } label: { Label("More", icon: .more) }.shows(.iconOnly).showsMenuArrow(false)
                    .background(Color(hex: 0x8E6BF0)).shape(.capsule).padding(horizontal: 16, vertical: 11)
                Toggle(shows.projectedValue).kind(.switch)
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        host.layOut()

        let buttons = host.views(UIKitButtonView.self)
        let (with, without) = (buttons[0].frame.size, buttons[1].frame.size)
        XCTAssertEqual(with.width - without.width, 18, accuracy: 0.5, "the mark's room: \(with) and \(without)")
        let arrow = try XCTUnwrap(buttons[0].subviews.compactMap { $0 as? UIButton }.first)
        let picture = try XCTUnwrap(buttons[0].imageView)
        XCTAssertLessThanOrEqual(picture.frame.maxX, arrow.frame.minX, "\(picture.frame) beside \(arrow.frame)")
    }

    /// A split button holding a context menu keeps both: its arrow opens its menu, and the button held its context
    /// menu - an interaction of the button's alone, the arrow a control of its own.
    func testASplitButtonsContextMenuStandsBesideItsArrowsMenu() throws {
        let host = UIKitRuntime.running {
            Button("Save") {}.menu { Button("Save as") }.contextMenu { Button("Copy") }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let arrow = try XCTUnwrap(button.subviews.compactMap { $0 as? UIButton }.first)

        XCTAssertNil(button.menu, "the button's press its own")
        XCTAssertEqual(arrow.menu?.children.map { $0.title }, ["Save as"], "the arrow's menu")
        XCTAssertEqual(button.interactions.filter { $0 is UIContextMenuInteraction }.count, 1, "its context menu, held")
    }

    func testAMenuUsesOnlyTheButtonsOwnInteraction() throws {
        let host = UIKitRuntime.running {
            Menu("Share") { Button("Mail") {} }.contextMenu { Button("Copy") {} }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let own = try XCTUnwrap(button.contextMenuInteraction)
        XCTAssertTrue(button.showsMenuAsPrimaryAction)
        XCTAssertEqual(button.offeredMenu?.children.map { $0.title }, ["Mail"])
        XCTAssertEqual(button.interactions.compactMap { $0 as? UIContextMenuInteraction }, [own])
    }

    /// Taking a picker's context menu away leaves the picker opening its choices: UIKit opens them through an
    /// interaction of the picker's own, made once.
    func testTakingAContextMenuAwayLeavesThePickerOpening() throws {
        let offered = State(wrappedValue: true)
        let size = State<String?>(wrappedValue: nil)
        let host = UIKitRuntime.running {
            Picker(["Small", "Large"], selection: size.projectedValue)
                .contextMenu { if offered.wrappedValue { Button("Copy") } }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitPickerView.self).first)
        let own = try XCTUnwrap(picker.contextMenuInteraction, "the picker's own")

        offered.wrappedValue = false
        host.settle { picker.interactions.filter { $0 is UIContextMenuInteraction && $0 !== own }.isEmpty }

        XCTAssertTrue(picker.interactions.contains { $0 === own }, "the picker still opens its choices")
        XCTAssertTrue(picker.interactions.filter { $0 is UIContextMenuInteraction && $0 !== own }.isEmpty)
    }

    /// A dragged button whose tap opens its menu opens it as the tap ends: shown as UIKit's primary action, it would
    /// open on touch-down and take the long press the drag lifts on. Closed, the menu leaves the long press to the
    /// drag again; a button nobody drags keeps UIKit's primary action.
    func testADraggedMenuOpensAsItsTapEndsLeavingItsLongPressToTheDrag() throws {
        let drag = LocalDrag<Int>()
        let host = UIKitRuntime.running {
            ZStack {
                VStack {
                    Menu("Tabs") { Button("TODO.md"); Button("README.md") }.dragValue(1, in: drag)
                    Menu("Share") { Button("Mail") }
                }
            }
            .onLocalDropUpdated(in: drag) { _ in }
        }
        defer { host.finish() }
        let buttons = host.views(UIKitButtonView.self)
        let dragged = try XCTUnwrap(buttons.first { $0.configuration?.title == "Tabs" })
        let still = try XCTUnwrap(buttons.first { $0.configuration?.title == "Share" })

        XCTAssertFalse(dragged.showsMenuAsPrimaryAction, "a touch-down menu takes the drag's long press")
        XCTAssertNil(dragged.menu, "a menu of the button's own opens held, taking the long press too")
        XCTAssertEqual(dragged.offeredMenu?.children.map { $0.title }, ["TODO.md", "README.md"])
        XCTAssertTrue(still.showsMenuAsPrimaryAction, "a button nobody drags keeps UIKit's primary action")

        dragged.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(dragged.menu?.children.map { $0.title }, ["TODO.md", "README.md"], "opened as the tap ends")
        dragged.tapMenu.closed(dragged, animator: nil)
        XCTAssertNil(dragged.menu)
        XCTAssertFalse(dragged.showsMenuAsPrimaryAction)
    }

    /// A dragged picker opens its options as its tap ends, as a dragged button opens its menu.
    func testADraggedPickerOpensItsOptionsAsItsTapEnds() throws {
        let drag = LocalDrag<Int>()
        let size = State<String?>(wrappedValue: nil)
        let host = UIKitRuntime.running {
            ZStack {
                Picker(["Small", "Large"], selection: size.projectedValue).dragValue(1, in: drag)
            }
            .onLocalDropUpdated(in: drag) { _ in }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitPickerView.self).first)

        XCTAssertFalse(picker.showsMenuAsPrimaryAction, "a touch-down menu takes the drag's long press")
        XCTAssertNil(picker.menu)
        picker.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(picker.menu?.children.map { $0.title }, ["Small", "Large"], "opened as the tap ends")
    }


    /// UIKit keeps an open menu as it was opened: a row chooses the value it says though another took its place since, and one of
    /// a picker disabled since chooses nothing.
    func testAnOldPickerActionCannotChooseANewValue() throws {
        let choices = State(wrappedValue: ["A", "B", "C"])
        let choice = State(wrappedValue: "A")
        let enabled = State(wrappedValue: true)
        var heard: [String] = []
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Picker(choices.wrappedValue, selection: choice.projectedValue) {
                    Label($0, icon: .star)
                }
                .isEnabled(enabled.wrappedValue)
                .onSelectionChanged { heard.append(choice.wrappedValue) }
            }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitPickerView.self).first)
        let old = try XCTUnwrap(picker.menu?.children[1] as? UIAction)
        XCTAssertEqual(old.title, "B")

        choices.wrappedValue = ["A", "C", "B"]
        host.runtime.pump.turn()
        XCTAssertEqual(picker.menu?.children[1].title, "C")
        UIButton().sendAction(old)
        host.runtime.pump.turn()
        XCTAssertEqual(choice.wrappedValue, "B", "the action for B")
        XCTAssertEqual(heard, ["B"])

        let current = try XCTUnwrap(picker.menu?.children[1] as? UIAction)
        enabled.wrappedValue = false
        host.runtime.pump.turn()
        UIButton().sendAction(current)
        host.runtime.pump.turn()
        XCTAssertEqual(choice.wrappedValue, "B", "disabled while open")
        XCTAssertEqual(heard, ["B"])
    }

    /// A row of an open menu chooses the option it says, though another's caption changed since.
    func testARowIsChosenThoughAnothersCaptionChanged() throws {
        let inbox = State(wrappedValue: "Inbox (3)")
        let choice = State(wrappedValue: 0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Picker([0, 1], selection: choice.projectedValue) {
                    $0 == 0 ? Label(inbox.projectedValue, icon: nil) : Label("Sent", icon: .mail)
                }
            }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitPickerView.self).first)
        let sent = try XCTUnwrap(picker.menu?.children[1] as? UIAction)

        inbox.wrappedValue = "Inbox (4)"
        host.runtime.pump.turn()
        XCTAssertEqual(picker.options.first?.words, "Inbox (4)")
        UIButton().sendAction(sent)
        XCTAssertEqual(choice.wrappedValue, 1, "the user chose Sent, which never changed")
    }

    /// A row of an open menu chooses the value it was made for wherever that stands now, though others came before it and
    /// after it since; one whose value is gone chooses nothing, though a new value took its place.
    func testARowIsChosenWhereverItsValueStandsNow() throws {
        let printers = State(wrappedValue: ["Office", "Studio"])
        let choice = State<String?>(wrappedValue: nil)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack { Picker(printers.wrappedValue, selection: choice.projectedValue) { $0 } }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitPickerView.self).first)
        let studio = try XCTUnwrap(picker.menu?.children[1] as? UIAction)
        let office = try XCTUnwrap(picker.menu?.children[0] as? UIAction)

        printers.wrappedValue.append("Workshop")
        host.runtime.pump.turn()
        XCTAssertEqual(picker.menu?.children.count, 3)
        UIButton().sendAction(studio)
        XCTAssertEqual(choice.wrappedValue, "Studio", "another came after it")

        choice.wrappedValue = nil
        printers.wrappedValue = ["Attic", "Lobby", "Studio", "Workshop"]
        host.runtime.pump.turn()
        UIButton().sendAction(office)
        XCTAssertNil(choice.wrappedValue, "its value is gone")
        UIButton().sendAction(studio)
        XCTAssertEqual(choice.wrappedValue, "Studio", "others stand before it")
    }

    /// A row of an open menu chooses the value it was made for: two documents of one name that change places leave the rows alike,
    /// and the row of the second chooses the second.
    func testAnOldPickerRowCannotChooseAnotherDocumentOfTheSameName() throws {
        let documents = State(wrappedValue: ["Document#1", "Document#2"])
        let choice = State<String?>(wrappedValue: nil)
        var heard: [String?] = []
        let driver = UIKitDriver()
        _ = driver.start(clock: nil, reducesMotion: true) {
            VStack {
                Picker(documents.wrappedValue, selection: choice.projectedValue) {
                    _ in "Document"
                }
                .onSelectionChanged { heard.append(choice.wrappedValue) }
            }
        }
        defer { driver.close() }
        let host = try XCTUnwrap(driver.runtime)
        let picker = try XCTUnwrap(host.views(UIKitPickerView.self).first)
        let old = try XCTUnwrap(picker.menu?.children[1] as? UIAction)

        documents.wrappedValue.reverse()
        driver.turn()
        UIButton().sendAction(old)
        driver.turn()

        XCTAssertEqual(choice.wrappedValue, "Document#2", "the row of Document#2 chose Document#1")
        XCTAssertEqual(heard, ["Document#2"])

        let current = try XCTUnwrap(picker.menu?.children[1] as? UIAction)
        UIButton().sendAction(current)
        driver.turn()
        XCTAssertEqual(choice.wrappedValue, "Document#1")
        XCTAssertEqual(heard, ["Document#2", "Document#1"])
    }
}
