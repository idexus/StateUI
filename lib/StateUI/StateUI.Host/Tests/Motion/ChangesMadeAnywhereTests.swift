// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// One presentation change of one number, made from everywhere a change is made, after whatever was sent before it, shown by its
/// panel alone or beside it too: its answer is the same. Each way is compared with the plainest, so no way needs its answer said.
/// Design: docs/design/host/motion.md#a-change-and-what-it-started
@MainActor
final class ChangesMadeAnywhereTests: XCTestCase {
    /// Where the change is made: by an event of the user's, by a handler a render runs, by one of the panel that render brings,
    /// of a panel put in place of another by the same name, or of one an identity scope carries to another parent.
    private enum Place: CaseIterable { case event, handler, created, replaced, carried }

    /// What the same handler sent the number by before the change.
    private enum Earlier: CaseIterable { case nothing, put, sent, putAndSent }

    /// What happens to it some frames later: nothing, the view showing it is taken from the panel, or it is sent on.
    private enum Later: CaseIterable { case nothing, takenAway, sentOn }

    /// What the change was answered, and after how many frames.
    private struct Answer: Equatable, CustomStringConvertible {
        let result: PresentationResult?
        let frame: Int
        var description: String { "\(result.map { "\($0)" } ?? "nothing") at \(frame)" }
    }

    /// The runtime knows it weakly.
    private let toolkit = QuietToolkit()

    private func answer(
        _ place: Place, _ earlier: Earlier, _ later: Later, beside: Bool, travels: Bool, held: Bool, after frames: Int
    ) throws -> Answer {
        let (shift, stage, visible) = (State(wrappedValue: 0.0), State(wrappedValue: 0), State(wrappedValue: true))
        let (panel, clock) = (Control<Stack>(), WoundClock())
        var made: PresentationChange?
        func make() {
            let channel = shift.projectedValue.motionChannel
            if earlier == .put || earlier == .putAndSent { _ = try? channel?.move(to: -100, .none) }
            if earlier == .sent || earlier == .putAndSent {
                _ = try? channel?.move(to: -60, .eased(.milliseconds(80), curve: .linear))
            }
            made = try? panel.presentationChange { shift.wrappedValue = 100 }
        }
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if place != .created || stage.wrappedValue > 0 {
                    let content = VStack {
                        Text("panel")
                        if visible.wrappedValue { Text("shows it").translationX(shift.projectedValue) }
                    }
                    if place == .replaced, stage.wrappedValue == 0 {
                        ZStack { content }.id("panel")
                    } else if place == .carried {
                        let panel = content.control(panel).id("panel")
                        HStack { if stage.wrappedValue == 0 { panel } }
                        HStack { if stage.wrappedValue > 0 { panel } }
                    } else {
                        content.control(panel).id("panel").onCreated { if place == .created || place == .replaced { make() } }
                    }
                }
                if beside || held { Text("beside").translationX(shift.projectedValue) }
            }
            .identityScope(keeping: ["panel"])
            .onChanged(stage.wrappedValue) { if place == .handler || place == .carried { make() } }
            .motionLaw(travels ? .eased(.milliseconds(160), curve: .linear) : .none, for: shift.projectedValue)
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        func frame() {
            runtime.pump.turn()
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
        }
        for _ in 0..<3 { frame() }
        if held { XCTAssertTrue(runtime.stateChannels.hold(shift.number, [HeldLane(lane: 0, value: 20, destination: 20)], defers: true)) }

        if place == .event { make() } else { stage.wrappedValue = 1 }
        for each in 1...60 {
            if each == frames {
                switch later {
                case .nothing: break
                case .takenAway: visible.wrappedValue = false
                case .sentOn: shift.wrappedValue = 40
                }
            }
            if held, each == 4 {
                runtime.stateChannels.release(
                    shift.number, [ReleasedLane(lane: 0, from: 20, destination: 20, velocity: 0)], now: clock.time, reducesMotion: false)
            }
            frame()
            if let result = made?.answered.settled {
                XCTAssertEqual(made?.answered.applied, true)
                return Answer(result: result, frame: each)
            }
        }
        return Answer(result: nil, frame: 60)
    }

    /// WHERE A CHANGE IS MADE, WHAT WAS SENT BEFORE IT, AND WHO ELSE SHOWS WHAT IT SENT CHANGE NOTHING OF ITS ANSWER: neither what
    /// it is, nor the frame it comes with, but for the one a render's own handler sends it later.
    func testAChangesAnswerIsTheSameWhereverItIsMade() throws {
        for later in Later.allCases {
            for (travels, held) in [(true, false), (false, false), (true, true)] {
                for frames in [2, 7] {
                    let plain = try answer(.event, .nothing, later, beside: false, travels: travels, held: held, after: frames)
                    XCTAssertNotNil(plain.result)
                    for place in Place.allCases {
                        for earlier in Earlier.allCases {
                            for beside in [false, true] {
                                let each = try answer(
                                    place, earlier, later, beside: beside, travels: travels, held: held, after: frames)
                                let said = "\(place), before it \(earlier), later \(later) after \(frames), beside \(beside), "
                                    + "travels \(travels), held \(held): \(each), and plainly \(plain)"
                                XCTAssertEqual(each.result, plain.result, said)
                                XCTAssertLessThanOrEqual(abs(each.frame - plain.frame), 1, said)
                            }
                        }
                    }
                }
            }
        }
    }
}
