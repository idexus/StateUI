// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import StateUIConformance
import XCTest

/// A value in a range on UIKit's controls, by the host layer's arithmetic (`RangeArithmetic`).
@MainActor
final class UIKitValueControlsTests: XCTestCase {
    /// A range the tree gives the wrong way round stands the lower end first, and a step that is no positive number
    /// moves by one - as on every host.
    @MainActor
    func testAReversedRangeStandsInOrderAndAStepThatCannotMoveIsOne() {
        let slider = UIKitSliderView()
        slider.apply(value: 5, minimum: 10, maximum: 0)
        XCTAssertEqual([slider.minimumValue, slider.maximumValue], [0, 10])

        let stepper = UIKitStepperView()
        stepper.apply(value: 5, minimum: 10, maximum: 0, step: .infinity)
        XCTAssertEqual([stepper.minimumValue, stepper.maximumValue, stepper.stepValue], [0, 10, 1])
    }

    /// A slider whose end stands past what a float counts stands at the float's reach, its thumb on the screen:
    /// UIKit's slider counts in floats, and a span of none placed its thumb at NaN.
    @MainActor
    func testASliderEndPastAFloatsReachStandsItsThumbOnTheScreen() throws {
        let host = UIKitRuntime.running { Slider(0.5).minimum(1e300) }
        defer { host.finish() }
        host.settle { false }
        let slider = try XCTUnwrap(host.views(UIKitSliderView.self).first)

        XCTAssertTrue(slider.minimumValue.isFinite && slider.maximumValue.isFinite)
        XCTAssertTrue((slider.maximumValue - slider.minimumValue).isFinite)
    }

    /// A switch and a check box say the words the tree gives them, in their case: the check box as its own title;
    /// the switch's beside it at its start, the switch at its end, naming it for VoiceOver and flipping it at a tap.
    @MainActor
    func testATogglesWordsStandBesideIt() throws {
        let on = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack {
                Toggle("Wi-Fi", isOn: on.projectedValue).kind(.switch)
                Toggle("agree", isOn: true).kind(.checkbox).textCase(.uppercase)
            }
        }
        defer { host.finish() }
        let toggle = try XCTUnwrap(host.views(UIKitSwitchView.self).first)
        let box = try XCTUnwrap(host.views(UIKitCheckBoxView.self).first)

        XCTAssertEqual(box.configuration?.title, "AGREE")
        XCTAssertEqual(toggle.caption.text, "Wi-Fi")
        XCTAssertEqual(toggle.control.accessibilityLabel, "Wi-Fi", "the switch named by its words")
        toggle.frame = CGRect(x: 0, y: 0, width: 300, height: 40)
        toggle.layoutIfNeeded()
        XCTAssertEqual(toggle.control.frame.maxX, 300, "the switch at the end")
        XCTAssertEqual(toggle.caption.frame.minX, 0, "the words from the start")

        toggle.tapWordsForTesting()
        host.settle { on.wrappedValue }
        XCTAssertTrue(on.wrappedValue, "a tap on the words flips it")
    }

    /// A toggle is made as iOS's own for a setting - a switch - where it says no form, and as the one it says
    /// otherwise; another form makes it anew on its state, its words kept, and the new control's flip lands once.
    @MainActor
    func testAToggleIsASwitchWhereUnsaidAndAnotherFormIsMadeAnew() throws {
        XCTAssertEqual(UIKitRealization.platformToggle, .switch)
        let on = State(wrappedValue: false)
        let form = State<ToggleKind?>(wrappedValue: nil)
        let heard = Received<Bool>()
        let host = UIKitRuntime.running {
            VStack {
                if let kind = form.wrappedValue {
                    Toggle("Wi-Fi", isOn: on.projectedValue).kind(kind).onToggled { heard.values.append($0) }.id("t")
                } else {
                    Toggle("Wi-Fi", isOn: on.projectedValue).onToggled { heard.values.append($0) }.id("t")
                }
            }
        }
        defer { host.finish() }
        XCTAssertNotNil(host.views(UIKitSwitchView.self).first, "unsaid, the switch")

        form.wrappedValue = .checkbox
        host.settle { host.views(UIKitSwitchView.self).isEmpty }
        let box = try XCTUnwrap(host.views(UIKitCheckBoxView.self).first, "made anew as a check box")
        XCTAssertEqual(box.configuration?.title, "Wi-Fi", "its words kept")

        box.sendActions(for: .primaryActionTriggered)
        host.settle { on.wrappedValue }
        XCTAssertTrue(on.wrappedValue)
        XCTAssertEqual(heard.values, [true], "the new control's flip, once")
    }

    /// A slider pressed is released however the touch ends - lifted inside, outside, or taken by the system's own
    /// gesture: no press stands with no release after it.
    @MainActor
    func testASliderPressedIsReleasedHoweverTheTouchEnds() {
        for ending: UIControl.Event in [.touchUpInside, .touchUpOutside, .touchCancel] {
            let slider = UIKitSliderView()
            var heard: [String] = []
            slider.onPressed = { heard.append("pressed") }
            slider.onReleased = { heard.append("released") }

            slider.sendActions(for: .touchDown)
            slider.sendActions(for: ending)

            XCTAssertEqual(heard, ["pressed", "released"], "ended by \(ending.rawValue)")
        }
    }

    /// A picker is made as its presentation's control - a pop-up button, a segmented control, a column of buttons
    /// marked as radio buttons - each offering the values and taking the user's choice as its value.
    @MainActor
    func testEachPresentationMakesItsOwnControl() throws {
        let size = State<String?>(wrappedValue: nil)
        let host = UIKitRuntime.running {
            VStack {
                Picker(["Small", "Medium", "Large"], selection: size.projectedValue)
                Picker(["One", "Two"], selection: size.projectedValue).kind(.segmented)
                Picker(["Small", "Medium", "Large"], selection: size.projectedValue).kind(.radio)
            }
        }
        defer { host.finish() }

        XCTAssertEqual(host.views(UIKitPickerView.self).map { $0.options.map(\.words) }, [["Small", "Medium", "Large"]])
        let segments = try XCTUnwrap(host.views(UIKitSegmentedPickerView.self).first)
        XCTAssertEqual((0..<segments.numberOfSegments).map { segments.titleForSegment(at: $0) }, ["One", "Two"])
        let radio = try XCTUnwrap(host.views(UIKitRadioPickerView.self).first)
        XCTAssertEqual(radio.arrangedSubviews.count, 3)
        host.layOut()
        let rows = radio.arrangedSubviews.map(\.frame)
        XCTAssertTrue(zip(rows, rows.dropFirst()).allSatisfy { $0.maxY <= $1.minY + 0.5 }, "one under another: \(rows)")

        radio.userSelected(1)
        XCTAssertEqual(size.wrappedValue, "Medium")
        host.settle { radio.selectedIndex == 1 }
        let marked = radio.arrangedSubviews.compactMap { ($0 as? UIButton)?.accessibilityTraits.contains(.selected) }
        XCTAssertEqual(marked, [false, true, false], "the one the user selected reads as selected")
    }

    /// A toggle's words stand in the system's body font, following the user's text size, where the tree says none,
    /// and a font said larger stands them larger, the control measured anew, in every form.
    func testAToggleSaysItsWordsInTheSystemsFontUnlessToldAnother() {
        var small = TextLook(), large = TextLook()
        small.size = 14
        large.size = 28

        let toggle = UIKitSwitchView()
        toggle.setWords("Grid", look: TextLook())
        XCTAssertEqual(toggle.caption.font, .preferredFont(forTextStyle: .body))
        XCTAssertTrue(toggle.caption.adjustsFontForContentSizeCategory)
        let forms: [any UIKitToggling] = [toggle, UIKitCheckBoxView(), UIKitToggleButtonView()]
        for form in forms {
            form.setWords("Grid", look: small)
            let before = form.intrinsicContentSize
            form.setWords("Grid", look: large)
            form.layoutIfNeeded()
            XCTAssertGreaterThan(form.intrinsicContentSize.height, before.height, "\(type(of: form))")
        }
    }
}
