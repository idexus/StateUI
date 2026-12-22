// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How the window's rectangle reads its frame: into the first state (0), into the second (1), nowhere (2) or by a
/// closure (3) - and what the closure was handed.
@MainActor
private enum Measuring {
    static var first = State(wrappedValue: Rect.zero)
    static var second = State(wrappedValue: Rect.zero)
    static var way = State(wrappedValue: 0)
    static var heard: [Rect] = []
}

private struct MeasuringApplication: Application {
    var body: some Scene { WindowGroup { Measured().id("measured") } }
}

/// A rectangle reading its frame as `Measuring.way` says.
private struct Measured: View {
    var body: some View {
        let way = Measuring.way.wrappedValue
        var view = Rectangle().width(100).height(60)
        if way == 0 { view = view.samples(\.layoutFrame, into: Measuring.first.projectedValue) }
        if way == 1 { view = view.samples(\.layoutFrame, into: Measuring.second.projectedValue) }
        if way == 3 { view = view.samples(\.layoutFrame) { Measuring.heard.append($0) } }
        return view
    }
}

/// Where an element stands, handed to what reads it by key: once to each reader, and again as it changes.
@MainActor
final class FrameReportsTests: XCTestCase {
    private let standing: [Double] = [10, 20, 100, 60, 110, 120, 110, 80]

    /// The host says where `view` stands, as its layout pass does: its reports, then the readings told.
    private func stands(_ view: MountedElement, in runtime: HostRuntime) {
        view.reportFrame(standing, in: runtime)
        runtime.displayCycle.tellReadings()
        runtime.pump.turn()
    }

    /// The application running, its rectangle read once into the first state.
    private func measured() throws -> (runtime: HostRuntime, view: MountedElement) {
        Measuring.first = State(wrappedValue: .zero)
        Measuring.second = State(wrappedValue: .zero)
        Measuring.way = State(wrappedValue: 0)
        Measuring.heard = []
        MeasuringApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let view = try XCTUnwrap(runtime.tree.root?.first(id: .named("measured")))
        stands(view, in: runtime)
        XCTAssertEqual(Measuring.first.wrappedValue, Rect(x: 10, y: 20, width: 100, height: 60))
        return (runtime, view)
    }

    /// A state named since by a reading of the frame is handed where the view stands, the view standing still and
    /// its host saying nothing: the render that named it is enough.
    func testAStateNamedSinceIsHandedTheStandingFrame() throws {
        let (runtime, view) = try measured()
        Measuring.way.wrappedValue = 1
        runtime.pump.turn()
        XCTAssertTrue(runtime.tree.root?.first(id: .named("measured")) === view, "the same element")
        XCTAssertEqual(Measuring.second.wrappedValue, Rect(x: 10, y: 20, width: 100, height: 60))
    }

    /// A closure reading the frame since is handed where the view stands, the view standing still.
    func testAClosureAddedSinceIsHandedTheStandingFrame() throws {
        let (runtime, view) = try measured()
        Measuring.way.wrappedValue = 3
        runtime.pump.turn()
        stands(view, in: runtime)
        XCTAssertEqual(Measuring.heard, [Rect(x: 10, y: 20, width: 100, height: 60)])
    }

    /// The same reader is handed the same frame no more: what the application wrote onto the state stands, and
    /// where the element stands is known all the same.
    func testTheSameReaderIsHandedTheSameFrameNoMore() throws {
        let (runtime, view) = try measured()
        Measuring.first.wrappedValue = .zero
        stands(view, in: runtime)
        XCTAssertEqual(Measuring.first.wrappedValue, .zero)
        XCTAssertEqual(view.standingFrame?.layout, standing)
    }
}
