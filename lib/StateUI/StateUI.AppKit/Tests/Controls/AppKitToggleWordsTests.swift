// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A toggle's words out of sight as AppKit holds them: the control alone, as small as its control, named still.
@MainActor
final class AppKitToggleWordsTests: XCTestCase {

    func testASegmentedPickerChangesTheMountedToggleAndKeepsItsValue() throws {
        let kind = State(wrappedValue: ToggleKind.automatic)
        let on = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            VStack {
                Toggle("Sound", isOn: on.projectedValue).kind(kind.wrappedValue).id("sound")
                Picker(ToggleKind.allCases, selection: kind.projectedValue) { String(describing: $0) }
                    .kind(.segmented)
            }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.nativeViews(AppKitSegmentedPickerView.self).first)
        for next in [ToggleKind.switch, .checkbox, .button, .automatic] {
            picker.selectedSegment = Int(next.rawValue)
            XCTAssertTrue(picker.sendAction(picker.action, to: picker.target))
            host.runtime.pump.turn()
            host.displayFrameForTesting()
            host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
            let toggle = try XCTUnwrap(host.viewForTesting(id: .named("sound")) as? any AppKitToggling)
            XCTAssertEqual(kind.wrappedValue, next)
            XCTAssertEqual(toggle.form.kind, next == .automatic ? .checkbox : next)
            XCTAssertNotNil(toggle.window)
            XCTAssertTrue(on.wrappedValue)
        }
    }

    /// WORDS OUT OF SIGHT FROM A STATE STILL NAME THE TOGGLE: `.shows($shown)` turned to its control alone and back,
    /// the words leave the check box and come back, and VoiceOver's name follows - the host's channel presents the
    /// value, and the element's words for assistive technology are put on again.
    func testWordsOutOfSightFromAStateStillNameTheToggle() throws {
        let shown = State(wrappedValue: TextAndIconShown.automatic)
        let host = AppKitRuntime.running {
            VStack { Toggle("Sound", isOn: true).kind(.checkbox).shows(shown.projectedValue).id("sound") }
        }
        defer { host.finish() }
        let box = try XCTUnwrap(host.viewForTesting(id: .named("sound")) as? AppKitCheckBoxView)
        XCTAssertEqual(box.title, "Sound")

        shown.wrappedValue = .iconOnly
        host.runtime.pump.turn()
        host.displayFrameForTesting()
        XCTAssertEqual(box.title, "", "its words out of sight")
        XCTAssertEqual(box.accessibilityLabel(), "Sound", "they name it still")

        shown.wrappedValue = .automatic
        host.runtime.pump.turn()
        host.displayFrameForTesting()
        XCTAssertEqual(box.title, "Sound", "its words back")
    }

    /// AN AUTHOR'S LABEL NAMES A TOGGLE IN EVERY FORM: the control itself - what a reader's server asks of a control
    /// and its cell as one - answers the author's label over its words, shown or out of sight, and with none; with no
    /// label, its words out of sight name it, as they name a button.
    func testAnAuthorsLabelNamesTheControlInEveryForm() throws {
        let host = AppKitRuntime.running {
            VStack {
                Toggle(true).kind(.button).accessibilityLabel("Italic").id("bare")
                Toggle("Underline", isOn: true).kind(.button).accessibilityLabel("Underlined").id("worded")
                Toggle(isOn: false) { Label("Lock", icon: "save.png") }.kind(.button).shows(.iconOnly)
                    .accessibilityLabel("Locked").id("pictured")
                Toggle(isOn: false) { Label("Strike", icon: "save.png") }.kind(.button).shows(.iconOnly).id("unlabelled")
                Toggle("Bold", isOn: false).kind(.checkbox).accessibilityLabel("Heavy").id("box")
                Button("Save") {}.accessibilityLabel("Store").id("button")
            }
        }
        defer { host.finish() }
        let named = [
            "bare": "Italic", "worded": "Underlined", "pictured": "Locked", "unlabelled": "Strike", "box": "Heavy",
            "button": "Store",
        ]
        for (id, label) in named.sorted(by: <) {
            let control = try XCTUnwrap(host.viewForTesting(id: .named(id)), id)
            XCTAssertEqual(control.accessibilityLabel(), label, id)
        }
    }

    /// A TOGGLE STANDING ALONE IS AS SMALL AS ITS CONTROL: in a stack that does not fill, said its control alone - by a
    /// value or from a state - it measures as its box or its switch, and grows back with its words.
    func testAToggleStandingAloneIsAsSmallAsItsControl() throws {
        let shown = State(wrappedValue: TextAndIconShown.iconOnly)
        let host = AppKitRuntime.running {
            VStack {
                HStack {
                    Toggle("Sound and every other noise", isOn: true).kind(.checkbox).shows(.iconOnly).id("box")
                    Toggle("Sound and every other noise", isOn: true).kind(.switch).shows(shown.projectedValue).id("switch")
                }
            }
        }
        defer { host.finish() }
        let box = try XCTUnwrap(host.viewForTesting(id: .named("box")))
        let slider = try XCTUnwrap(host.viewForTesting(id: .named("switch")) as? AppKitSwitchView)
        let layOut = {
            host.displayFrameForTesting()
            for controller in host.windowsForTesting { controller.window?.contentView?.layoutSubtreeIfNeeded() }
        }
        layOut()
        XCTAssertGreaterThan(box.frame.width, 10, "laid out")
        XCTAssertLessThan(box.frame.width, 30, "the box alone")
        XCTAssertEqual(slider.frame.width, slider.control.intrinsicContentSize.width, accuracy: 1, "the switch alone")

        shown.wrappedValue = .automatic
        host.runtime.pump.turn()
        layOut()
        XCTAssertGreaterThan(slider.frame.width, slider.control.intrinsicContentSize.width + 50, "its words back beside it")
    }

    /// A SWITCH'S WORDS AND A CHECK BOX'S STAND ON MORE LINES, as wide as they are offered and as tall as those take.
    func testLongWordsStandOnMoreLines() {
        let long = "Read the rectangle the page measured into the second state too"
        let toggle = AppKitSwitchView()
        toggle.apply(toggled: true, enabled: true, text: long, textColor: nil)
        let box = AppKitCheckBoxView()
        box.apply(checked: true, enabled: true, tint: nil, text: long, textColor: nil)
        let line = NSFont.systemFont(ofSize: NSFont.systemFontSize).boundingRectForFont.height
        for view in [toggle, box] as [NSView & AppKitWidthConstrainedMeasuring] {
            let natural = view.fittingContentSize(width: nil)
            XCTAssertGreaterThan(natural.width, 300, "\(type(of: view))")
            let narrow = view.fittingContentSize(width: 200)
            XCTAssertEqual(narrow.width, 200, "\(type(of: view))")
            XCTAssertGreaterThan(narrow.height, line * 2, "\(type(of: view)): \(narrow), natural \(natural)")
        }
        toggle.frame = NSRect(origin: .zero, size: toggle.fittingContentSize(width: 200))
        toggle.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(toggle.caption.frame.height, line * 2, "its words have the room of their lines")
    }
}
