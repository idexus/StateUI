// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A place chosen anew - a direction turned, an alignment a state moved - travels there from where the child stood,
/// though the browser stands it there at once. The browser draws, so the suite runs it in a browser.
@MainActor
final class WebChosenPlaceTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// Where the view named `id` stands from the window's start, once the host shows it.
    private func start(of id: String, in host: WebRuntime) throws -> () throws -> Double {
        let node = { (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let view = try XCTUnwrap(node())
        return { try WebBrowser.number("e.getBoundingClientRect().left", on: view) ?? -1 }
    }

    /// A DIRECTION TURNED CARRIES A ZSTACK'S CHILD ACROSS: halfway at half the motion, from the start to the end.
    func testATurnedDirectionCarriesTheChildAcross() throws {
        let (clock, turned) = (DriverClock(), State(wrappedValue: false))
        let host = WebRuntime.running(clock: clock) {
            ZStack {
                Text("start").id("badge").alignment(horizontal: .start, vertical: .top)
            }
            .layoutDirection(turned.wrappedValue ? .rightToLeft : .leftToRight)
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .height(100)
            .alignment(horizontal: .start, vertical: .top)
        }
        let left = try start(of: "badge", in: host)
        let before = try left()

        turned.wrappedValue = true
        host.step()
        clock.now += 100
        host.frame()
        let midway = try left()
        clock.now += 200
        host.frame()
        host.step()
        let after = try left()

        XCTAssertGreaterThan(after, before + 100, "the badge stands at the end")
        XCTAssertEqual(midway, (before + after) / 2, accuracy: 2, "halfway, from \(before) to \(after)")
    }

    /// AN ALIGNMENT A STATE MOVED CARRIES ITS VIEW THERE: no body is built, and the view travels as a patch's would.
    func testABoundAlignmentCarriesItsViewThere() throws {
        let (clock, side) = (DriverClock(), State(wrappedValue: HorizontalAlignment.start))
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Text("Where am I?").id("words").alignment(horizontal: side.projectedValue)
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .alignment(horizontal: .start, vertical: .top)
        }
        let left = try start(of: "words", in: host)
        let before = try left()

        side.wrappedValue = .end
        host.step()
        clock.now += 100
        host.frame()
        let midway = try left()
        clock.now += 200
        host.frame()
        host.step()
        let after = try left()

        XCTAssertGreaterThan(after, before + 100, "the words stand at the end")
        XCTAssertEqual(midway, (before + after) / 2, accuracy: 2, "halfway, from \(before) to \(after)")
    }
}
