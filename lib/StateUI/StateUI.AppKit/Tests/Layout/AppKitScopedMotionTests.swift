// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitScopedMotionTests: XCTestCase {
    func testVisibleContentTravelsToItsNewPanel() throws {
        for anchored in [false, true] {
            var time = 0.0
            let right = State(wrappedValue: false)
            // On an anchor, its lifetime heard and its root one of two, it travels as the view the anchor holds.
            @ViewBuilder func content(_ open: Bool) -> some View {
                if open { VStack { Surface(.blue).height(80).id("surface") } } else { Text("Closed") }
            }
            @ViewBuilder func tile() -> some View {
                if anchored {
                    content(true).id("opening").onCreated {}
                } else {
                    VStack { Surface(.blue).height(80).id("surface") }.id("opening")
                }
            }
            let host = AppKitRuntime.running(reducesMotion: false, clock: { time }) {
                SplitView(.horizontal) {
                    VStack { if !right.wrappedValue { tile() } }
                    VStack { if right.wrappedValue { tile() } }
                }
                .identityScope(keeping: ["opening"]).width(600).height(240)
            }
            defer { host.finish() }
            host.runtime.pump.turn()
            let room = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
            let view = try XCTUnwrap(host.viewForTesting(id: .named("surface")))
            func x() -> CGFloat {
                room.layoutSubtreeIfNeeded()
                return view.convert(view.bounds, to: room).minX
            }
            let from = x()
            XCTAssertGreaterThan(view.bounds.height, 0)
            right.wrappedValue = true
            host.runtime.pump.turn()
            let start = x()
            time = 100
            host.advanceAnimationsForTesting()
            let during = x()
            time = 5000
            host.advanceAnimationsForTesting()
            let end = x()
            XCTAssertGreaterThan(end - from, 100)
            XCTAssertEqual(start, from, accuracy: 1, "anchored \(anchored): start \(start), middle \(during), end \(end)")
            XCTAssertGreaterThan(during, from + 1)
            XCTAssertLessThan(during, end - 1)

            right.wrappedValue = false
            host.runtime.pump.turn()
            _ = x()
            time += 100
            host.advanceAnimationsForTesting()
            let returning = x()
            right.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(x(), returning, accuracy: 1)
            time += 5000
            host.advanceAnimationsForTesting()
            XCTAssertEqual(x(), end, accuracy: 1)
        }
    }

    func testAnOpeningReturningFromHiddenAppearsInItsDestinationImmediately() throws {
        var time = 0.0
        let position = State(wrappedValue: 0)
        func tile() -> some View { VStack { Surface(.blue).height(80).id("surface") }.id("opening") }
        let host = AppKitRuntime.running(reducesMotion: false, clock: { time }) {
            SplitView(.horizontal) {
                VStack { if position.wrappedValue == 0 { tile() } }
                VStack { if position.wrappedValue == 1 { tile() } }
            }
            .identityScope(keeping: ["opening"]).width(600).height(240)
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let view = try XCTUnwrap(host.viewForTesting(id: .named("surface")))
        let content = try XCTUnwrap(view.window?.contentView)
        content.layoutSubtreeIfNeeded()
        let from = view.convert(view.bounds, to: content).minX
        for place in [2, 1] {
            position.wrappedValue = place
            host.runtime.pump.turn()
            content.layoutSubtreeIfNeeded()
        }
        let shown = view.convert(view.bounds, to: content).minX
        XCTAssertGreaterThan(shown - from, 100)
        time += 5000
        host.advanceAnimationsForTesting()
        content.layoutSubtreeIfNeeded()
        XCTAssertEqual(view.convert(view.bounds, to: content).minX, shown, accuracy: 1)
    }

    /// WHERE NOTHING MOVES, A KEPT VIEW STANDS IN ITS NEW PANEL AT ONCE: no frame of it in the old place.
    func testAKeptViewStandsAtOnceWhereNothingMoves() throws {
        for reduced in [false, true] {
            let right = State(wrappedValue: false)
            func tile() -> some View { VStack { Surface(.blue).height(80).id("surface") }.id("opening") }
            let host = AppKitRuntime.running(reducesMotion: reduced, clock: { 0 }) {
                SplitView(.horizontal) {
                    VStack { if !right.wrappedValue { tile() } }
                    VStack { if right.wrappedValue { tile() } }
                }
                .identityScope(keeping: ["opening"]).width(600).height(240)
            }
            defer {
                HostBoundary.application.motionLaw = .standard
                host.finish()
            }
            if !reduced { HostBoundary.application.motionLaw = .none }
            host.runtime.pump.turn()
            let room = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
            let view = try XCTUnwrap(host.viewForTesting(id: .named("surface")))
            func x() -> CGFloat {
                room.layoutSubtreeIfNeeded()
                return view.convert(view.bounds, to: room).minX
            }
            let from = x()

            right.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertGreaterThan(x() - from, 100, "it waits a frame in its old place, less motion \(reduced)")
        }
    }
}
#endif
