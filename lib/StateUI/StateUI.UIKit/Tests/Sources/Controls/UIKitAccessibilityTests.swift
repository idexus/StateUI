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
                DatePicker(State(wrappedValue: LocalDate(year: 2026, month: 9, day: 28)).projectedValue)
                    .accessibilityPresence(.hidden)
                Spinner(true).accessibilityPresence(.hidden)
                VStack { Text("Met") }.accessibilityPresence(.hidden)
            }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.views(UIKitDatePickerView.self).first)
        let spinner = try XCTUnwrap(host.views(UIKitSpinnerView.self).first)
        XCTAssertTrue(picker.accessibilityElementsHidden, "the picker's parts")
        XCTAssertTrue(spinner.indicator.accessibilityElementsHidden, "the spinner's")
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
                    TextSpan("out").font(.weight(.bold))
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

    /// EVERY CONTROL IS MET AS ITSELF, whatever it was before its words came: a button is no element to UIKit while it shows
    /// nothing, and a host keeping that answer would leave the user its words and no button.
    @MainActor
    func testEveryControlIsMetAsItself() throws {
        let (words, on, amount) = (State(wrappedValue: "Words"), State(wrappedValue: true), State(wrappedValue: 1.0))
        let day = State(wrappedValue: LocalDate(year: 2026, month: 12, day: 24))
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Button("Button") {}.id("button")
                Button(action: {}, label: { Label("Pictured", icon: .home) }).id("pictured")
                Link("Link", address: "https://stateui.dev").id("link")
                Toggle("Switch", isOn: on.projectedValue).id("switch")
                Toggle("Check box", isOn: on.projectedValue).kind(.checkbox).id("checkbox")
                Toggle("Toggle button", isOn: on.projectedValue).kind(.button).id("toggle button")
                Slider(amount.projectedValue).id("slider")
                Stepper(amount.projectedValue).id("stepper")
                Picker(["One", "Two"], selection: State(wrappedValue: "One").projectedValue).id("picker")
                TextField(words.projectedValue).id("field")
                TextEditor(words.projectedValue).id("editor")
                SearchField(words.projectedValue).id("search")
                DatePicker(day.projectedValue).id("date")
                Text("Text").id("text")
            }
        }
        defer { host.finish() }
        // UIKit answers for its controls once its accessibility bundles are loaded, a while after the first page shows.
        host.settle { UISlider().isAccessibilityElement }
        for name in [
            "button", "pictured", "link", "switch", "checkbox", "toggle button", "slider", "stepper", "picker", "field", "editor",
            "search", "date", "text",
        ] {
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named(name)), name)
            let met = UIKitDriver.met(try XCTUnwrap((element.native as? UIKitElement)?.view, name))
            XCTAssertEqual(met.isAccessibilityElement, !["date", "stepper"].contains(name), "the \(name)")
            XCTAssertEqual(try UIKitDriver.viewHolds(.accessibilityPresence, met, nil), AccessibilityPresence.element.memberValue, name)
        }
    }

    /// A CONTROL MET BY ITS PARTS KEEPS THEM WHATEVER IS SAID OF IT: named, a stepper is still its two buttons and a row of
    /// choices each of its choices, and a split button its words and its arrow, the words doing what the button does; hidden,
    /// none is met.
    @MainActor
    func testAControlOfPartsKeepsThemNamedAndHidesThemHidden() throws {
        // UIKit gives a stepper its two elements as it is made, once its accessibility bundles are loaded.
        for _ in 0..<150 {
            guard !UISlider().isAccessibilityElement else { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        let (hidden, enabled) = (State(wrappedValue: false), State(wrappedValue: true))
        var saved = 0
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Stepper(State(wrappedValue: 1.0).projectedValue).accessibilityLabel("Celsius").id("stepper")
                Picker(["One", "Two"], selection: State(wrappedValue: "One").projectedValue).kind(.segmented)
                    .accessibilityLabel("Size").id("segments")
                Picker(["One", "Two"], selection: State(wrappedValue: "One").projectedValue).kind(.radio)
                    .accessibilityLabel("Color").id("radios")
                Button("Save") { saved += 1 }.menu { Button("Save as") {} }.accessibilityLabel("Save draft").isEnabled(enabled.wrappedValue).id("split")
            }
            .accessibilityPresence(hidden.wrappedValue ? .hiddenWithContents : .hidden)
        }
        defer { host.finish() }
        host.layOut()
        func parts(_ node: NSObject) -> [String] {
            guard !node.accessibilityElementsHidden, (node as? UIView)?.isHidden != true else { return [] }
            if node.isAccessibilityElement { return [node.accessibilityLabel ?? ""] }
            // Asked for one by one, as VoiceOver asks: a stepper makes its elements then.
            let count = node.accessibilityElementCount()
            let held = count == NSNotFound ? [] : (0..<count).compactMap { node.accessibilityElement(at: $0) as? NSObject }
            return (held.isEmpty ? (node as? UIView)?.subviews ?? [] : held).flatMap(parts)
        }
        for (name, met) in [
            ("stepper", ["Celsius, Decrement", "Celsius, Increment"]), ("segments", ["One", "Two"]), ("radios", ["One", "Two"]),
            ("split", ["Save draft", ButtonMenu.arrowWords(for: .arrow)]),
        ] {
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named(name)), name)
            let view = try XCTUnwrap((element.native as? UIKitElement)?.view)
            XCTAssertEqual(parts(view), met, name)
            // The name of a group is spoken as VoiceOver comes into it; a stepper's and a split button's parts say theirs.
            XCTAssertEqual(view.accessibilityContainerType == .semanticGroup, ["segments", "radios"].contains(name), name)
        }
        let split = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let words = try XCTUnwrap(split.accessibilityElement(at: 0) as? UIAccessibilityElement)
        XCTAssertTrue(words.accessibilityTraits.contains(.button))
        XCTAssertTrue(words.accessibilityActivate())
        XCTAssertEqual(saved, 1, "a double tap on its words is the button's")
        XCTAssertFalse(words.accessibilityFrameInContainerSpace.isEmpty)
        XCTAssertLessThan(words.accessibilityFrameInContainerSpace.width, split.bounds.width, "clear of the arrow")

        enabled.wrappedValue = false
        host.settle { !split.isEnabled }
        XCTAssertTrue(words.accessibilityTraits.contains(.notEnabled), "disabled, said dimmed")
        XCTAssertFalse(words.accessibilityActivate())
        XCTAssertEqual(saved, 1, "and doing nothing")

        hidden.wrappedValue = true
        host.settle { parts(host.views(UIKitStepperView.self)[0].superview!).isEmpty }
        XCTAssertEqual(parts(host.views(UIKitStepperView.self)[0].superview!), [])
    }

    /// A PROGRESS BAR GIVEN A NAME STILL SAYS HOW FAR IT WENT: VoiceOver meets UIKit's own bar, named or not.
    @MainActor
    func testANamedProgressBarStillSaysHowFarItWent() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                ProgressBar(0.4).accessibilityLabel("Upload")
                Spinner(true).accessibilityLabel("Loading")
            }
        }
        defer { host.finish() }
        host.settle { UISlider().isAccessibilityElement }
        let bar = UIKitDriver.met(try XCTUnwrap(host.views(UIKitProgressBarView.self).first))
        XCTAssertTrue(bar.isAccessibilityElement)
        XCTAssertEqual(bar.accessibilityLabel, "Upload")
        XCTAssertNotNil(bar.accessibilityValue, "how far it went is told to nobody")
        let spinner = UIKitDriver.met(try XCTUnwrap(host.views(UIKitSpinnerView.self).first))
        XCTAssertTrue(spinner is UIActivityIndicatorView, "UIKit's own spinner is met")
        XCTAssertEqual(spinner.accessibilityLabel, "Loading")
    }

    /// A PROGRESS BAR THAT ANSWERS NOTHING IS SAID DIMMED: whether it answers stands on what VoiceOver meets, not on the view
    /// around it.
    @MainActor
    func testADisabledProgressBarIsSaidDimmed() throws {
        let enabled = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack { ProgressBar(0.4).accessibilityLabel("Upload").isEnabled(enabled.wrappedValue) }
        }
        defer { host.finish() }
        let met = UIKitDriver.met(try XCTUnwrap(host.views(UIKitProgressBarView.self).first))
        XCTAssertTrue(met.accessibilityTraits.contains(.notEnabled), "disabled, and VoiceOver hears nothing of it")
        enabled.wrappedValue = true
        host.settle { !met.accessibilityTraits.contains(.notEnabled) }
        XCTAssertFalse(met.accessibilityTraits.contains(.notEnabled))
    }

    /// EVERY ROW OF PARTS IS A GROUP WHILE IT IS NAMED, and as UIKit has it while it is not.
    @MainActor
    func testEveryRowOfPartsIsAGroupOnlyWhileNamed() throws {
        let day = State(wrappedValue: LocalDate(year: 2026, month: 12, day: 24))
        let one = State(wrappedValue: "One")
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                DatePicker(day.projectedValue).id("date")
                DatePicker(day.projectedValue).accessibilityLabel("Due").id("named date")
                Picker(["One", "Two"], selection: one.projectedValue).kind(.tabBar).id("tabs")
                Picker(["One", "Two"], selection: one.projectedValue).kind(.tabBar).accessibilityLabel("Size").id("named tabs")
            }
        }
        defer { host.finish() }
        host.settle { UISlider().isAccessibilityElement }
        let type = { (name: String) throws -> UIAccessibilityContainerType in
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named(name)), name)
            return try XCTUnwrap((element.native as? UIKitElement)?.view, name).accessibilityContainerType
        }
        let date = UIDatePicker()
        date.preferredDatePickerStyle = .compact
        XCTAssertEqual(try type("date"), date.accessibilityContainerType)
        XCTAssertEqual(try type("tabs"), UITabBar().accessibilityContainerType)
        XCTAssertEqual(try type("named date"), .semanticGroup)
        XCTAssertEqual(try type("named tabs"), .semanticGroup)
    }

    /// WHAT A HOST READS OF A CONTROL EARLY IS NOT KEPT AS ITS OWN: its kind stands as a fresh control's once UIKit's bundles
    /// are loaded, and again after the tree said another and took it back.
    @MainActor
    func testAControlsKindIsAFreshOnesOnceUIKitAnswers() throws {
        let role = State<AccessibilityRole?>(wrappedValue: nil)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                if let role = role.wrappedValue {
                    Slider(State(wrappedValue: 1.0).projectedValue).accessibilityRole(role).id("slider")
                } else {
                    Slider(State(wrappedValue: 1.0).projectedValue).id("slider")
                }
                Button("Save") {}
                TextField(State(wrappedValue: "Words").projectedValue)
            }
        }
        defer { host.finish() }
        host.settle { UISlider().isAccessibilityElement }
        let button = UIButton(configuration: .plain())
        button.setTitle("Save", for: .normal)
        let slider = host.views(UIKitSliderView.self)[0]
        for (own, fresh) in [
            (slider, UISlider()), (host.views(UIKitButtonView.self)[0], button), (host.views(UIKitTextFieldView.self)[0], UITextField()),
        ] as [(UIView, UIView)] {
            XCTAssertEqual(own.accessibilityTraits, fresh.accessibilityTraits, "\(type(of: own))")
        }

        role.wrappedValue = .button
        host.settle { slider.accessibilityTraits.contains(.button) }
        XCTAssertTrue(slider.accessibilityTraits.contains(.button))
        role.wrappedValue = nil
        host.settle { !slider.accessibilityTraits.contains(.button) }
        XCTAssertTrue(host.views(UIKitSliderView.self)[0] === slider, "the same view")
        XCTAssertEqual(slider.accessibilityTraits, UISlider().accessibilityTraits, "its own kind again")
    }

    /// A view whose presence the tree stops saying stands as UIKit has its kind again: a control met, a view not.
    @MainActor
    func testAViewTheTreeStopsSayingOfStandsAsItsOwn() {
        for (view, own) in [(UIView(), false), (UISlider(), true), (UIButton(type: .system), true), (UIProgressView(), true)] {
            for (presence, wasSaid, met) in [
                (AccessibilityPresence.element, false, true), (nil, true, own), (.hidden, false, false), (nil, true, own),
            ] {
                view.accessibility(
                    AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: presence),
                    holdingNoChildren: false, wasSaid: wasSaid)
                XCTAssertEqual(view.isAccessibilityElement, met, "\(type(of: view)) \(String(describing: presence))")
            }
        }
    }

    /// A split button's words carry its identifier and its language.
    func testASplitButtonsWordsKeepTheirIdentifierAndLanguage() throws {
        let host = UIKitRuntime.running {
            Button("Zapisz") {}
                .menu { Button("Zapisz jako") {} }
                .accessibilityIdentifier("save")
        }
        defer { host.finish() }

        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let words = try XCTUnwrap(
            button.accessibilityElement(at: 0) as? UIAccessibilityElement)
        button.accessibilityLanguage = "pl-PL"

        XCTAssertEqual(words.accessibilityIdentifier, "save",
                       "the actionable part lost its identifier")
        XCTAssertEqual(words.accessibilityLanguage, "pl-PL",
                       "the words lost their language")

        button.accessibilityLanguage = "de-DE"
        XCTAssertEqual(words.accessibilityLanguage, "de-DE")
    }

    /// The driver meets a split button by its parts, though it holds its menu's slot.
    func testTheDriverMeetsASplitButtonThroughItsParts() throws {
        let host = UIKitRuntime.running {
            Button("Save") {}
                .menu { Button("Save as") {} }
                .id("split")
        }
        defer { host.finish() }
        let element = try XCTUnwrap(
            host.runtime.tree.root?.first(id: .named("split")))
        let native = try XCTUnwrap(element.native as? UIKitElement)
        let button = try XCTUnwrap(native.view as? UIKitButtonView)

        XCTAssertTrue(button.isSplit)
        XCTAssertFalse(element.holdsShownElements)
        XCTAssertEqual(
            try UIKitDriver.viewHolds(.accessibilityPresence, button, native),
            AccessibilityPresence.element.memberValue,
            "the menu slot made a visible split button hidden to the driver")
    }
}
