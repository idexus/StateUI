// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// What assistive technology meets of a control as its window shows it: what the element says, whatever WinUI's
/// control writes of its own as it is loaded or changes.
/// Design: docs/design/platforms/winui/controls.md#what-assistive-technology-meets
final class WinUIPresenceTests: XCTestCase {
    /// A control left out with its contents as it is made is met by none once its window is shown: neither the
    /// control nor the words or the picture it shows - a button with words, one showing its picture alone - and a
    /// turning spinner is not met itself.
    func testAControlLeftOutAsItIsMadeIsMetByNone() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Save") {}.accessibilityLabel("Save the file").accessibilityPresence(.hiddenWithContents)
                    Button {} label: { Label("Share", icon: .share) }.shows(.iconOnly)
                        .accessibilityLabel("Share the file").accessibilityPresence(.hiddenWithContents)
                    Spinner(true).accessibilityLabel("Loading").accessibilityPresence(.hiddenWithContents)
                }
            }
            for _ in 0..<5 { host.step() }
            let views: [WinUIView] = host.views(WinUIButtonView.self) + host.views(WinUISpinnerView.self)
            XCTAssertEqual(views.count, 3)
            for (view, said) in zip(views, ["words", "picture", "spinner"]) {
                let facts = view.automationFacts
                XCTAssertFalse(facts.isControl || facts.isContent, "the \(said) control met")
                // A spinner's ring is its template's drawing, which stays met (its register's partial).
                if said != "spinner" { XCTAssertEqual(facts.children, 0, "what the \(said) control shows met") }
            }
        }
    }

    /// A split button left out with its contents as it is made is met by none: neither the split nor its words nor
    /// its arrow.
    func testASplitLeftOutAsItIsMadeIsMetByNone() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Save") {}.menu { Button("Save as") {} }.accessibilityPresence(.hiddenWithContents)
                }
            }
            for _ in 0..<5 { host.step() }
            let split = host.views(WinUIButtonView.self)[0]
            XCTAssertEqual(split.opening, .arrow, "a split")
            let facts = split.automationFacts
            XCTAssertFalse(facts.isControl || facts.isContent, "the split met")
            XCTAssertEqual(facts.children, 0, "what the split holds met")
        }
    }

    /// A button left out with its contents keeps its words out as they are shown anew: a line break the state
    /// changes makes WinUI's words again.
    func testAButtonLeftOutKeepsItsWordsOutAsTheyAreShownAnew() {
        onUIThread {
            let lineBreak = State(wrappedValue: LineBreak.noWrap)
            let host = WinUIRuntime.running {
                VStack {
                    Button("Save") {}.lineBreak(lineBreak.projectedValue).accessibilityPresence(.hiddenWithContents)
                }
            }
            for _ in 0..<5 { host.step() }
            let button = host.views(WinUIButtonView.self)[0]
            XCTAssertEqual(button.automationFacts.children, 0, "its words met as it is made")

            lineBreak.wrappedValue = .wordWrap
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(button.automationFacts.children, 0, "its words met as they are shown anew")
        }
    }

    /// A spinner is met as its element says while WinUI's ring turns and stops - left out, met, or as the ring's
    /// own rule has it where it says nothing: met while it turns, left out while it stands still.
    func testASpinnerIsMetAsItsElementSaysAsItTurnsAndStops() {
        onUIThread {
            let (running, identifier) = (State(wrappedValue: false), State(wrappedValue: "loading"))
            let host = WinUIRuntime.running {
                VStack {
                    Spinner(running.projectedValue).accessibilityLabel("Out").accessibilityPresence(.hiddenWithContents)
                    Spinner(running.projectedValue).accessibilityLabel("Met").accessibilityPresence(.element)
                    Spinner(running.projectedValue).accessibilityIdentifier(identifier.wrappedValue)
                }
            }
            for _ in 0..<5 { host.step() }
            let spinners = host.views(WinUISpinnerView.self)
            XCTAssertEqual(spinners.count, 3)
            @MainActor func met() -> [Bool] {
                spinners.map { $0.automationFacts.isControl || $0.automationFacts.isContent }
            }
            XCTAssertEqual(met(), [false, true, false], "still")

            identifier.wrappedValue = "stillLoading"
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(met(), [false, true, false], "still, its identifier written anew")

            running.wrappedValue = true
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(met(), [false, true, true], "turning")

            running.wrappedValue = false
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(met(), [false, true, false], "stopped")
        }
    }
}
