// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// What VoiceOver meets of UIKit's views.
@MainActor
final class UIKitAccessibilityTests: XCTestCase {
    /// A control holding no children of the tree's - a date picker, a spinner - hidden from assistive technology
    /// hides the parts UIKit offers inside it too; a hidden layout keeps its children met.
    @MainActor
    func testAHiddenControlHidesItsOwnParts() throws {
        let host = UIKitRuntime.running {
            VStack {
                DatePicker(State(wrappedValue: CalendarDate(year: 2026, month: 9, day: 28)).projectedValue)
                    .accessibilityPresence(.hidden)
                Spinner(true).accessibilityPresence(.hidden)
                VStack { Text("Met") }.accessibilityPresence(.hidden)
            }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitDatePickerView.self).first)
        let spinner = try XCTUnwrap(host.views(UIKitSpinnerView.self).first)
        XCTAssertTrue(picker.accessibilityElementsHidden, "the picker's parts")
        XCTAssertTrue(spinner.accessibilityElementsHidden, "the spinner's")
        let layout = try XCTUnwrap(host.views(UIKitStackView.self).last)
        XCTAssertFalse(layout.accessibilityElementsHidden, "a hidden layout keeps its children met")
    }

    /// A stack given a label - or answering a tap - is one thing to VoiceOver, its label standing for all it holds,
    /// as on every host; a plain one is UIKit's own, its children met.
    @MainActor
    func testAStackWithWordsOfItsOwnIsOneThing() throws {
        let host = UIKitRuntime.running {
            VStack {
                VStack { Text("A"); Text("B") }.accessibilityLabel("Card")
                VStack { Text("C") }.onTapped {}
                VStack { Text("D") }
            }
        }
        defer { host.finish() }
        let stacks = host.views(UIKitStackView.self).dropFirst()

        XCTAssertEqual(stacks.map(\.isAccessibilityElement), [true, true, false])
    }

    /// A TEXT OF RUNS IS MET WITH ITS WORDS: VoiceOver meets it, as it does a text of its own words, its label the
    /// runs' words together - though it is made empty and its runs bring the words after it.
    @MainActor
    func testATextOfRunsIsMetWithItsWords() throws {
        let host = UIKitRuntime.running {
            VStack {
                Text {
                    TextSpan("Sold ")
                    TextSpan("out").fontWeight(.bold)
                }
            }
        }
        defer { host.finish() }
        let text = try XCTUnwrap(host.views(UIKitTextView.self).first)
        XCTAssertTrue(text.isAccessibilityElement, "met")
        XCTAssertEqual(text.accessibilityLabel, "Sold out")
    }

    /// A TEXT IS MET WHILE IT SHOWS WORDS, AS UIKIT'S LABEL IS: made empty it is met once words come, and it stops
    /// being met when they go - UIKit's own rule, the tree saying nothing of it.
    @MainActor
    func testATextIsMetWhileItShowsWords() throws {
        let words = State(wrappedValue: "")
        let host = UIKitRuntime.running {
            VStack { Text(words.wrappedValue).id("words") }
        }
        defer { host.finish() }
        let text = try XCTUnwrap(host.views(UIKitTextView.self).first)
        XCTAssertFalse(text.isAccessibilityElement, "empty, nothing to meet")

        words.wrappedValue = "Words"
        host.settle { text.isAccessibilityElement }
        XCTAssertTrue(text.isAccessibilityElement, "its words came")
        XCTAssertTrue(host.views(UIKitTextView.self).first === text, "the same view")

        words.wrappedValue = ""
        host.settle { !text.isAccessibilityElement }
        XCTAssertFalse(text.isAccessibilityElement, "its words went")
    }

    /// A TEXT THE TREE STOPS NAMING IS MET BY ITS WORDS: given a label while empty, then words, then the label taken
    /// back, it is met by the words it shows.
    @MainActor
    func testATextTheTreeStopsNamingIsMetByItsWords() throws {
        let said = State<String?>(wrappedValue: "Status")
        let words = State(wrappedValue: "")
        let host = UIKitRuntime.running {
            VStack {
                if let label = said.wrappedValue {
                    Text(words.wrappedValue).accessibilityLabel(label).id("words")
                } else {
                    Text(words.wrappedValue).id("words")
                }
            }
        }
        defer { host.finish() }
        let text = try XCTUnwrap(host.views(UIKitTextView.self).first)
        XCTAssertTrue(text.isAccessibilityElement, "named, met")

        words.wrappedValue = "Synced"
        said.wrappedValue = nil
        host.settle { text.accessibilityLabel == "Synced" && text.isAccessibilityElement }
        XCTAssertTrue(host.views(UIKitTextView.self).first === text, "the same view")
        XCTAssertEqual(text.accessibilityLabel, "Synced")
        XCTAssertTrue(text.isAccessibilityElement, "met by its words")
    }

    /// A view whose presence the tree stops saying stands as UIKit has it again.
    @MainActor
    func testAViewTheTreeStopsSayingOfStandsAsItsOwn() {
        let view = UIView()
        let own = view.isAccessibilityElement
        view.accessibility(
            AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: .element),
            holdingNoChildren: false, standing: own)
        XCTAssertTrue(view.isAccessibilityElement)

        view.accessibility(
            AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: nil),
            holdingNoChildren: false, standing: own)
        XCTAssertEqual(view.isAccessibilityElement, own)
    }

    /// A TEXT A STATE MAKES A HEADING IS MET AS ONE: VoiceOver meets it as a heading once the state says so, and as
    /// words again once it says none - the same view, its traits written again.
    @MainActor
    func testATextAStateMakesAHeadingIsMetAsOne() throws {
        let heading = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack { Text("Drawn large").accessibilityHeading(heading.wrappedValue ? .h1 : .none).id("words") }
        }
        defer { host.finish() }
        let text = try XCTUnwrap(host.views(UIKitTextView.self).first)
        XCTAssertFalse(text.accessibilityTraits.contains(.header), "made plain")

        heading.wrappedValue = true
        host.settle { text.accessibilityTraits.contains(.header) }
        XCTAssertTrue(text.accessibilityTraits.contains(.header), "a heading once the state says so")
        XCTAssertTrue(host.views(UIKitTextView.self).first === text, "the same view")

        heading.wrappedValue = false
        host.settle { !text.accessibilityTraits.contains(.header) }
        XCTAssertFalse(text.accessibilityTraits.contains(.header), "words again")
    }
}
