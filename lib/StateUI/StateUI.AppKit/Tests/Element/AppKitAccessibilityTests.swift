// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance
import XCTest

@MainActor
final class AppKitAccessibilityTests: XCTestCase {
    @MainActor
    func testAuthoredIdentityWordsAndHeadingReachTheNativeElement() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("heading"), type: .text)
        label.properties = [
            .text: .string("Visible title"),
            .accessibilityIdentifier: .string("semantics.heading"),
            .accessibilityLabel: .string("Accessible title"),
            .accessibilityHint: .string("Opens the section"),
            .accessibilityHeading: .enumeration(2),
        ]

        host.applyForTesting(tree(label))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("heading")))
        XCTAssertEqual(native.accessibilityIdentifier(), "semantics.heading")
        XCTAssertEqual(native.accessibilityLabel(), "Accessible title")
        XCTAssertEqual(native.accessibilityHelp(), "Opens the section")
        XCTAssertEqual(
            native.accessibilityRole(),
            NSAccessibility.Role(rawValue: "AXHeading"))
        XCTAssertTrue(native.isAccessibilityElement())
    }

    @MainActor
    func testClearingAuthoredSemanticsRestoresTheNativeDefaults() throws {
        let untouched = AppKitShapeView(kind: .rectangle)
        let originalIdentifier = untouched.accessibilityIdentifier()
        let originalLabel = untouched.accessibilityLabel()
        let originalHelp = untouched.accessibilityHelp()
        let originalRole = untouched.accessibilityRole()
        let originalElement = untouched.isAccessibilityElement()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var box = HostPatch(id: .named("box"), type: .rectangle)
        box.properties = [
            .accessibilityIdentifier: .string("decoration"),
            .accessibilityLabel: .string("Temporary"),
            .accessibilityHint: .string("Temporary hint"),
            .accessibilityHeading: .enumeration(1),
            .accessibilityPresence: AccessibilityPresence.element.memberValue,
        ]
        host.applyForTesting(tree(box))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("box")))

        var cleared = HostPatch(id: .named("box"), type: .rectangle)
        cleared.clearedProperties = [
            .accessibilityIdentifier,
            .accessibilityLabel,
            .accessibilityHint,
            .accessibilityHeading,
            .accessibilityPresence,
        ]
        host.applyForTesting(changedTree(cleared))

        XCTAssertEqual(native.accessibilityIdentifier(), originalIdentifier)
        XCTAssertEqual(native.accessibilityLabel(), originalLabel)
        XCTAssertEqual(native.accessibilityHelp(), originalHelp)
        XCTAssertEqual(native.accessibilityRole(), originalRole)
        XCTAssertEqual(native.isAccessibilityElement(), originalElement)
    }

    @MainActor
    func testExplicitExclusionWinsOverWordsAndCanHideAWholeNativeSubtree() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var child = HostPatch(id: .named("child"), type: .text)
        child.properties[.text] = .string("Skipped child")
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties = [
            .accessibilityLabel: .string("Skipped panel"),
            .accessibilityPresence: AccessibilityPresence.hiddenWithContents.memberValue,
        ]
        stack.children = .arranged([child])

        host.applyForTesting(tree(stack))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        XCTAssertFalse(native.isAccessibilityElement())
        XCTAssertEqual(native.accessibilityChildren()?.count, 0)
    }

    /// Contents left out of a screen reader's way and brought back are met again, walked from the window's content as
    /// VoiceOver walks it - and left out again.
    @MainActor
    func testContentsLeftOutAndBroughtBackAreMetAgainFromTheWindow() throws {
        let presence = State(wrappedValue: AccessibilityPresence.hiddenWithContents)
        let host = AppKitRuntime.running {
            VStack {
                Button("Beside") {}
                ZStack { Button("Inside") {} }.accessibilityPresence(presence.wrappedValue)
            }
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let content = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first?.window?.contentView)
        func met(_ node: Any) -> [String] {
            guard let element = node as? NSAccessibilityProtocol else { return [] }
            let own = element.isAccessibilityElement()
                ? [element.accessibilityLabel() ?? element.accessibilityTitle() ?? ""] : []
            return own + (element.accessibilityChildren() ?? []).flatMap(met)
        }
        func buttons() -> [String] { met(content).filter { ["Beside", "Inside"].contains($0) } }
        func settle() { for _ in 0..<5 { host.runtime.pump.turn() } }
        XCTAssertEqual(buttons(), ["Beside"], "left out with what it holds")

        presence.wrappedValue = .element
        settle()
        XCTAssertEqual(buttons(), ["Beside", "Inside"], "brought back with what it holds")

        presence.wrappedValue = .hiddenWithContents
        settle()
        XCTAssertEqual(buttons(), ["Beside"], "left out again")
    }

    /// Every view the host makes for an element - and every layout holding a button - is met by a screen reader,
    /// walked from the window as VoiceOver walks it, as the same view made in the presence it changed to: left out with
    /// what it holds, brought back, or left out alone. Left out with what it holds, it shows a reader nothing - but
    /// the parts AppKit keeps of a slider and a stepper, whose cell alone can be left out.
    @MainActor
    func testEveryElementsViewIsMetAsItsPresenceSays() throws {
        let turns: [(from: AccessibilityPresence, to: AccessibilityPresence)] = [
            (.hiddenWithContents, .element), (.hiddenWithContents, .hidden), (.element, .hiddenWithContents),
            (.hidden, .hiddenWithContents), (.hidden, .element),
        ]
        var walked: [String] = []
        var skipped: [String] = []
        var failed: [String] = []
        func met(_ node: Any) -> [String] {
            guard let element = node as? NSAccessibilityProtocol else { return [] }
            let own = element.isAccessibilityElement()
                ? ["\(element.accessibilityRole()?.rawValue ?? "?") \(element.accessibilityLabel() ?? "")"] : []
            return own + (element.accessibilityChildren() ?? []).flatMap(met)
        }
        func check(_ name: String, _ specimen: @escaping @MainActor ([any Worn]) -> AnyView) {
            let presences = turns.map { State(wrappedValue: $0.from) }
            let pair = { (index: Int) in
                AnyView(VStack {
                    VStack { specimen([Write(VisualElementContract.accessibilityPresence, presences[index].wrappedValue)]) }
                        .id("out\(index)")
                    VStack { specimen([Write(VisualElementContract.accessibilityPresence, turns[index].to)]) }
                        .id("kept\(index)")
                })
            }
            let host = AppKitRuntime.running { VStack { pair(0); pair(1); pair(2); pair(3); pair(4) } }
            defer { host.finish() }
            for _ in 0..<3 { host.runtime.pump.turn() }
            let wrapper = { (id: String) in host.viewForTesting(id: .named(id)) }
            guard turns.indices.allSatisfy({ wrapper("out\($0)")?.subviews.isEmpty == false
                && wrapper("kept\($0)")?.subviews.isEmpty == false }) else { return skipped.append(name) }
            let under = { (id: String) in (wrapper(id)?.accessibilityChildren() ?? []).flatMap(met) }
            for (index, turn) in turns.enumerated() {
                let made = turns.firstIndex { $0.to == turn.from }!
                if under("out\(index)") != under("kept\(made)") {
                    failed.append("\(name) made \(turn.from): \(under("out\(index)")) not \(under("kept\(made)"))")
                }
            }
            for (index, presence) in presences.enumerated() { presence.wrappedValue = turns[index].to }
            for _ in 0..<3 { host.runtime.pump.turn() }
            for (index, turn) in turns.enumerated() {
                if under("out\(index)") != under("kept\(index)") {
                    failed.append("\(name) \(turn.from) to \(turn.to): \(under("out\(index)")) not \(under("kept\(index)"))")
                }
                let kept = ["Slider": ["AXValueIndicator "], "Stepper": ["AXButton ", "AXButton "]][name] ?? []
                if turn.to == .hiddenWithContents, under("kept\(index)") != kept {
                    failed.append("\(name) left out with its contents shows \(under("kept\(index)"))")
                }
            }
            walked.append(name)
        }
        for element in Specimens.wearing(VisualElementContract.self) {
            check(element) { Specimens.view(element, $0) }
        }
        for layout in ["Grid", "ScrollView", "SplitView", "Stack", "ZStack", "Layout"] {
            check("\(layout) holding a button") { Specimens.holding(layout, Button("Inside") {}, $0) }
        }
        XCTAssertEqual(skipped, [], "each element's view found")
        XCTAssertGreaterThan(walked.count, 40, "each element's view walked")
        XCTAssertEqual(failed, [], "\(failed.count) failed of \(walked.count)")
    }

    @MainActor
    func testAViewThatAnswersATapIsPressedByAssistiveTechnology() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }
        var caption = HostPatch(id: .named("caption"), type: .text)
        caption.properties[.text] = .string("Motion")
        caption.events = .replace([.tapped: 301])
        var card = HostPatch(id: .named("card"), type: .stack)
        card.properties[.accessibilityLabel] = .string("Motion sample")
        card.events = .replace([.tapped: 300])
        card.children = .arranged([caption])

        host.applyForTesting(tree(card))

        let nativeCard = try XCTUnwrap(host.viewForTesting(id: .named("card")))
        let nativeCaption = try XCTUnwrap(host.viewForTesting(id: .named("caption")))
        XCTAssertTrue(nativeCard.isAccessibilityElement())
        XCTAssertEqual(nativeCard.accessibilityRole(), .button)
        XCTAssertTrue(nativeCard.accessibilityPerformPress())
        XCTAssertTrue(nativeCaption.accessibilityPerformPress())

        var plain = HostPatch(id: .named("card"), type: .stack)
        plain.events = .replace([:])
        host.applyForTesting(changedTree(plain))

        XCTAssertFalse(nativeCard.accessibilityPerformPress())
        XCTAssertNotEqual(nativeCard.accessibilityRole(), .button)
    }

    @MainActor
    func testAButtonIsAButtonToAssistiveTechnologyWithOrWithoutAuthoredWords() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var captioned = HostPatch(id: .named("captioned"), type: .button)
        captioned.properties = [
            .text: .string("Save"),
            .accessibilityIdentifier: .string("save"),
        ]
        var described = HostPatch(id: .named("described"), type: .button)
        described.properties = [
            .icon: .string("favorite.png"),
            .accessibilityIdentifier: .string("semantics.described"),
            .accessibilityLabel: .string("Add to favorites"),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([captioned, described])

        host.applyForTesting(tree(stack))

        // What assistive technology meets is what AppKit presents under the
        // stack - for a button, its cell - not whichever view the host made.
        let stackView = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let save = try XCTUnwrap(presented("save", under: stackView))
        XCTAssertEqual(save.role, .button)
        let favorite = try XCTUnwrap(presented("semantics.described", under: stackView))
        XCTAssertEqual(favorite.role, .button)
        XCTAssertEqual(favorite.label, "Add to favorites")
    }

    @MainActor
    func testAWrappedControlCarriesItsWordsOnTheControlItWraps() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        func described(_ identifier: String, _ type: NodeType, _ words: String) -> HostPatch {
            var patch = HostPatch(id: .named(identifier), type: type)
            patch.properties = [
                .accessibilityIdentifier: .string(identifier),
                .accessibilityLabel: .string(words),
            ]
            return patch
        }
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([
            described("picker.size", .picker, "Size"),
            described("entry.name", .textField, "Name"),
            described("editor.notes", .textEditor, "Notes"),
        ])

        host.applyForTesting(tree(stack))

        let stackView = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let expected: [(identifier: String, role: NSAccessibility.Role, words: String)] = [
            ("picker.size", .popUpButton, "Size"),
            ("entry.name", .textField, "Name"),
            ("editor.notes", .textArea, "Notes"),
        ]
        for control in expected {
            let element = try XCTUnwrap(
                presented(control.identifier, under: stackView), control.identifier)
            XCTAssertEqual(element.role, control.role, control.identifier)
            XCTAssertEqual(element.label, control.words, control.identifier)
        }
    }

    @MainActor
    func testAPasswordFieldKeepsItsWordsWhenItsNativeFieldIsReplaced() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var entry = HostPatch(id: .named("entry"), type: .textField)
        entry.properties = [
            .text: .string(""),
            .accessibilityIdentifier: .string("entry.password"),
            .accessibilityLabel: .string("Password"),
        ]
        host.applyForTesting(tree(entry))

        var secure = HostPatch(id: .named("entry"), type: .textField)
        secure.properties[.isPassword] = .bool(true)
        host.applyForTesting(changedTree(secure))

        let field = try XCTUnwrap(host.viewForTesting(id: .named("entry")))
        let element = try XCTUnwrap(presented("entry.password", under: field))
        XCTAssertEqual(element.role, .textField)
        XCTAssertEqual(element.label, "Password")
    }

    @MainActor
    func testAHiddenViewIsNoElementAndAnUnhiddenContainerIsOne() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var hidden = HostPatch(id: .named("hidden"), type: .rectangle)
        hidden.properties = [
            .accessibilityLabel: .string("Decoration"),
            .accessibilityPresence: AccessibilityPresence.hidden.memberValue,
        ]
        var shown = HostPatch(id: .named("shown"), type: .stack)
        shown.properties[.accessibilityPresence] = AccessibilityPresence.element.memberValue
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([hidden, shown])

        host.applyForTesting(tree(stack))

        // Words would make the box an element; hiding it wins.
        let hiddenView = try XCTUnwrap(host.viewForTesting(id: .named("hidden")))
        XCTAssertFalse(hiddenView.isAccessibilityElement())
        // A plain container is none by itself; saying it is not hidden brings it in.
        let shownView = try XCTUnwrap(host.viewForTesting(id: .named("shown")))
        XCTAssertTrue(shownView.isAccessibilityElement())
    }

    /// The element AppKit presents to assistive technology under `view` with
    /// this identifier - a view, or the cell a control is presented through -
    /// however deep AppKit nests it.
    @MainActor
    private func presented(
        _ identifier: String,
        under view: NSView
    ) -> (role: NSAccessibility.Role?, label: String?)? {
        for child in view.accessibilityChildren() ?? [] {
            if let cell = child as? NSCell, cell.accessibilityIdentifier() == identifier {
                return (cell.accessibilityRole(), cell.accessibilityLabel())
            }
            if let element = child as? NSView {
                if element.accessibilityIdentifier() == identifier {
                    return (element.accessibilityRole(), element.accessibilityLabel())
                }
                if let found = presented(identifier, under: element) {
                    return found
                }
            }
        }
        return nil
    }
}

#endif
