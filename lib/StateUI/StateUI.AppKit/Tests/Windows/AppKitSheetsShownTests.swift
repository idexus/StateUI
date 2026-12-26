// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

/// The sheets of a window really shown, where AppKit presents and ends them itself.
@MainActor
final class AppKitSheetsShownTests: XCTestCase {
    /// Turns the runtime and AppKit's own loop until `holds`, at most `limit` seconds.
    private func settle(_ host: AppKitRuntime, limit: Double = 5, until holds: () -> Bool) {
        let end = Date(timeIntervalSinceNow: limit)
        repeat {
            host.runtime.pump.turn()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
        } while !holds() && Date() < end
    }

    /// The sheets standing over `window`, the lowest first, as AppKit tells them.
    private func standing(over window: NSWindow) -> [NSWindow] {
        var (found, next) = ([NSWindow](), window.attachedSheet)
        while let sheet = next { found.append(sheet); next = sheet.attachedSheet }
        return found
    }

    /// A SHEET CLOSED BENEATH ANOTHER LEAVES THE ONE ABOVE ON SCREEN, and the page is free once that one goes too.
    func testASheetClosedBeneathAnotherLeavesTheOneAboveOnScreen() throws {
        let (lower, upper) = (State(wrappedValue: true), State(wrappedValue: false))
        Renderer.shared.setApplication(OneWindowApplication(page: {
            VStack {
                Text("One").sheet(isPresented: lower.projectedValue) { Text("Lower").pageTitle("Lower") }
                Text("Two").sheet(isPresented: upper.projectedValue) {
                    // More than its bar has room for: the bar of the sheet made again takes items away as it fits.
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Upper").pageTitle("An upper sheet with a long title").toolbar {
                            Button("Undo").placement(at: .start)
                            Button("Save")
                            Button("Add")
                            Button("Share")
                            Button("Export")
                            Button("Print")
                            Button("Delete").placement(at: .overflow)
                        }
                    } destination: { _ in Text("Pushed") }
                }
            }
        }))
        let host = testRuntime(presentsWindows: true)
        host.startForTesting()
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let upperTitle = "An upper sheet with a long title"
        let titles = { self.standing(over: window).map(\.title) }

        settle(host) { titles() == ["Lower"] }
        XCTAssertEqual(titles(), ["Lower"])
        upper.wrappedValue = true
        settle(host) { titles() == ["Lower", upperTitle] }
        XCTAssertEqual(titles(), ["Lower", upperTitle])

        lower.wrappedValue = false
        settle(host) { titles() == [upperTitle] && self.standing(over: window)[0].isVisible }
        XCTAssertEqual(titles(), [upperTitle], "the sheet above went with the one beneath it")
        XCTAssertEqual(standing(over: window).map(\.isVisible), [true])

        upper.wrappedValue = false
        settle(host) { titles().isEmpty }
        XCTAssertEqual(titles(), [], "the page is not free")
    }

    /// A QUESTION ASKED WHILE ANOTHER STANDS SHOWS AS THAT ONE IS ANSWERED, a sheet of its own on the window, and one
    /// asked after both shows too.
    func testAQuestionAskedWhileOneStandsShowsAfterIt() throws {
        let asks = State(wrappedValue: 0)
        let said = Received()
        Renderer.shared.setApplication(OneWindowApplication(page: { Asking(asks: asks, said: said) }))
        let host = testRuntime(presentsWindows: true)
        host.startForTesting()
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        /// The words of the question on screen, where AppKit shows one on the window itself.
        let shown = { () -> String? in
            guard let asked = host.actToolkit.showing, window.attachedSheet === asked.alert.window,
                  asked.alert.window.isVisible else { return nil }
            return asked.alert.messageText
        }

        asks.wrappedValue = 2
        settle(host) { shown() == "Question 1" }
        for number in 1...2 {
            XCTAssertEqual(shown(), "Question \(number)")
            XCTAssertTrue(host.actToolkit.showing?.pressForTesting(.accept, typing: nil) == true)
            settle(host, limit: 3) { said.values.contains("answered \(number)") && (number == 2 || shown() != nil) }
        }
        XCTAssertEqual(said.values, ["answered 1", "answered 2"])

        asks.wrappedValue = 3
        settle(host, limit: 3) { shown() == "Question 3" }
        XCTAssertEqual(shown(), "Question 3", "no question shows any more")
        XCTAssertTrue(host.actToolkit.showing?.pressForTesting(.accept, typing: nil) == true)
        settle(host, limit: 3) { window.attachedSheet == nil }
        XCTAssertNil(window.attachedSheet)
    }

    @MainActor
    private final class Received { var values: [String] = [] }

    /// A page asking a question for each number up to `asks`, at once.
    private struct Asking: View {
        let asks: State<Int>
        let said: Received
        @Environment(\.window) private var window

        var body: some View {
            VStack {
                ForEach(Array(1...3), id: \.self) { number in
                    Text("Asker \(number)").onChanged(asks.wrappedValue >= number, policy: .ignoreWhileRunning) {
                        try await window.alert("Question \(number)")
                        said.values.append("answered \(number)")
                    }
                }
            }
        }
    }
}
#endif
