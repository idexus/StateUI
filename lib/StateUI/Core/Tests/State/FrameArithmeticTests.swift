// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// The arithmetic that works a frame out commands no channel: an engine's run and a layout's placements are
/// refused, thrown and said, and a handler commands as it did.
/// Design: docs/design/core/channels.md#a-bindings-channel
@MainActor
final class FrameArithmeticTests: XCTestCase {
    func testAHandlerRunsOutsideTheDrawingEvenWhenRaisedByIt() async {
        let heard = WindowDiagnostics()
        let posted = State(wrappedValue: 0)
        heard.observing {
            FrameArithmetic.run(as: .canvas) {
                FrameArithmetic.outside { posted.projectedValue.post(5) }
                posted.projectedValue.post { $0 + 1 }
            }
        }
        _ = await settle()
        XCTAssertEqual(posted.wrappedValue, 5)
        XCTAssertEqual(heard.complaints.map(\.code), [.stateWriteRefused])
    }

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// AN ENGINE'S RUN IS REFUSED A CHANNEL'S COMMAND: thrown, said - its closure throws nothing, so a refusal
    /// alone would pass unseen - and nothing is sent; outside the run the same command is taken.
    func testAnEngineCommandsNoChannel() throws {
        let (level, shade) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var refusals: [String] = []
        let renders = Renders()
        renders.render(VStack {
            Rectangle().opacity(shade.projectedValue)
            Text("at").engine(following: level.projectedValue) { _ in
                do { _ = try shade.projectedValue.motionChannel?.move(to: 1) } catch { refusals.append("\(error)") }
                do { try shade.projectedValue.motionChannel?.stop() } catch { refusals.append("\(error)") }
            }
        }.node)
        Renderer.shared.board.cycle(now: 0, reducesMotion: false)

        XCTAssertEqual(refusals.count, 2, "the movement and the stop: \(refusals)")
        XCTAssertTrue(refusals.allSatisfy { $0.contains("an engine commands no channel") }, "\(refusals)")
        XCTAssertTrue(hasComplained("A channel was commanded from an engine"))
        XCTAssertEqual(shade.wrappedValue, 0, "nothing was sent")

        XCTAssertNotNil(try shade.projectedValue.motionChannel?.move(to: 1), "a handler commands it")
        XCTAssertEqual(shade.wrappedValue, 1)
        _ = renders
    }

    /// A HANDLER BEGUN WHILE A LAYOUT IS WORKED OUT IS A HANDLER STILL: an event a view raises as it is measured
    /// starts its handler at once, and that handler commands a channel as any does.
    func testAHandlerBegunWhileALayoutIsWorkedOutCommandsAChannel() throws {
        let (phase, shade) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var refusals: [String] = []
        var clicked: Int?
        let bench = LayoutBench()
        let renders = Renders()
        let patch = renders.render(VStack {
            Rectangle().opacity(shade.projectedValue)
            Button("go") {
                do { _ = try shade.projectedValue.motionChannel?.move(to: 1) } catch { refusals.append("\(error)") }
            }
            Layout([0], parameters: phase.projectedValue) { _ in Rectangle() } placements: { _, _ in
                if let handler = clicked {
                    clicked = nil
                    _ = renders.fire(handler)
                }
                return [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
        }.node)
        bench.takes(patch)
        bench.room(100, 100)
        clicked = try XCTUnwrap(patch.first(.button)?.events?[.clicked])
        bench.cycle()
        _ = bench.answer

        XCTAssertNil(clicked, "the handler was begun inside the arithmetic")
        XCTAssertEqual(refusals, [], "a handler was refused its channel")
        XCTAssertEqual(shade.wrappedValue, 1)
    }

    /// A LAYOUT'S PLACEMENTS ARE REFUSED IT TOO, asked as the host asks them, outside any cycle.
    func testALayoutsArithmeticCommandsNoChannel() throws {
        let (phase, shade) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var refusals: [String] = []
        let bench = LayoutBench()
        let renders = Renders()
        let patch = renders.render(VStack {
            Rectangle().opacity(shade.projectedValue)
            Layout([0], parameters: phase.projectedValue) { _ in Rectangle() } placements: { _, _ in
                do { _ = try shade.projectedValue.motionChannel?.move(to: 1) } catch { refusals.append("\(error)") }
                return [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
        }.node)
        bench.takes(patch)
        bench.room(100, 100)
        bench.cycle()
        _ = bench.answer

        XCTAssertFalse(refusals.isEmpty, "the arithmetic was asked")
        XCTAssertTrue(refusals.allSatisfy { $0.contains("a layout's arithmetic commands no channel") }, "\(refusals)")
        XCTAssertTrue(hasComplained("A channel was commanded from a layout's arithmetic"))
        XCTAssertEqual(shade.wrappedValue, 0, "nothing was sent")
        _ = renders
    }

    /// A HANDLER A RENDER FINDS WHILE A LAYOUT IS WORKED OUT IS A HANDLER TOO: a view made in that render starts
    /// its `onCreated` at once, and it commands a channel.
    func testAHandlerARenderBeginsWhileALayoutIsWorkedOutCommandsAChannel() throws {
        let (phase, shade) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var refusals: [String] = []
        var renderNow = true
        let bench = LayoutBench()
        let (renders, other) = (Renders(), Renders())
        let patch = renders.render(VStack {
            Rectangle().opacity(shade.projectedValue)
            Layout([0], parameters: phase.projectedValue) { _ in Rectangle() } placements: { _, _ in
                if renderNow {
                    renderNow = false
                    other.render(Text("made").onCreated {
                        do { _ = try shade.projectedValue.motionChannel?.move(to: 1) } catch { refusals.append("\(error)") }
                    }.node)
                }
                return [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
        }.node)
        bench.takes(patch)
        bench.room(100, 100)
        bench.cycle()
        _ = bench.answer

        XCTAssertFalse(renderNow, "the render was begun inside the arithmetic")
        XCTAssertEqual(refusals, [], "a handler was refused its channel")
        XCTAssertEqual(shade.wrappedValue, 1)
        _ = (renders, other)
    }

    /// A LAYOUT'S CURVE BETWEEN ITS KEYFRAMES IS ITS ARITHMETIC TOO: one that reaches the UI thread's state and
    /// commands a channel is refused and said, as its placements are.
    func testALayoutsCurveCommandsNoChannel() throws {
        let (phase, shade) = (State(wrappedValue: 0.5), State(wrappedValue: 0.0))
        let bench = LayoutBench()
        let renders = Renders()
        let layout = Layout([0], parameters: phase.projectedValue) { _ in Rectangle() } placements: { _, phase in
            [Placement(Rect(x: phase * 10, y: 0, width: 10, height: 10))]
        }
        let patch = renders.render(VStack {
            Rectangle().opacity(shade.projectedValue)
            layout.axis(range: 0...2, keyframes: .every(1)).interpolation(CommandingCurve())
        }.node)
        curveCommands = { try shade.projectedValue.motionChannel?.move(to: 1) }
        defer { curveCommands = nil }
        curveRefusals = []
        bench.takes(patch)
        bench.room(100, 100)
        bench.cycle()
        _ = bench.answer

        XCTAssertFalse(curveRefusals.isEmpty, "the curve was asked")
        XCTAssertTrue(
            curveRefusals.allSatisfy { $0.contains("a layout's arithmetic commands no channel") }, "\(curveRefusals)")
        XCTAssertEqual(shade.wrappedValue, 0, "nothing was sent")
        _ = renders
    }

    /// AND WHAT A CURVE SAYS OF ITS REACH IS ASKED UNDER THE SAME MARK.
    func testALayoutsCurvesReachCommandsNoChannel() throws {
        let (phase, shade) = (State(wrappedValue: 1.0), State(wrappedValue: 0.0))
        let bench = LayoutBench()
        let renders = Renders()
        let layout = Layout([0], parameters: phase.projectedValue) { _ in Rectangle() } placements: { _, phase in
            [Placement(Rect(x: phase * 10, y: 0, width: 10, height: 10))]
        }
        let patch = renders.render(VStack {
            Rectangle().opacity(shade.projectedValue)
            layout.axis(range: 0...2, keyframes: .every(1)).interpolation(ReachingCurve())
        }.node)
        curveCommands = { try shade.projectedValue.motionChannel?.move(to: 1) }
        defer { curveCommands = nil }
        curveRefusals = []
        bench.takes(patch)
        bench.room(100, 100)
        bench.cycle()
        _ = bench.answer

        XCTAssertFalse(curveRefusals.isEmpty, "the reach was asked")
        XCTAssertEqual(shade.wrappedValue, 0, "nothing was sent")
        _ = renders
    }
}

/// What the curve under test commands, and what it was refused.
@MainActor private var curveCommands: (() throws -> MotionRun?)?
@MainActor private var curveRefusals: [String] = []

/// A curve that reaches for a channel as it is asked how far it reads.
private struct ReachingCurve: LayoutInterpolation {
    var reach: Int {
        MainActor.assumeIsolated {
            do { _ = try curveCommands?() } catch { curveRefusals.append("\(error)") }
        }
        return 0
    }

    func value(at place: Double, segment: Int, knots: [Double], values: [Double]) -> Double {
        LayoutCurve.linear.value(at: place, segment: segment, knots: knots, values: values)
    }
}

/// A curve that reaches for a channel as it is asked - straight lines between the keyframes otherwise.
private struct CommandingCurve: LayoutInterpolation {
    var reach: Int { 0 }

    func value(at place: Double, segment: Int, knots: [Double], values: [Double]) -> Double {
        MainActor.assumeIsolated {
            do { _ = try curveCommands?() } catch { curveRefusals.append("\(error)") }
        }
        return LayoutCurve.linear.value(at: place, segment: segment, knots: knots, values: values)
    }
}
