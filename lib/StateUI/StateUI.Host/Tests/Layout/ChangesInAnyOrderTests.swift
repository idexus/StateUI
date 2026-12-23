// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// Presentation changes made over a custom layout while anything else happens to it, in an order a seed draws: writes and
/// commands of two numbers, stops, a hand, items reordered, put in and taken away, a room that moves or goes, the layout
/// itself leaving. Whatever the order, once everything has come to rest every change is answered and nothing of one is left.
/// Design: docs/design/host/motion.md#a-change-and-what-it-started
@MainActor
final class ChangesInAnyOrderTests: XCTestCase {
    /// The same numbers for the same seed, on every machine.
    private struct Draw {
        var state: UInt64

        mutating func next(_ bound: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(bound))
        }
    }

    private struct At: LayoutParameters {
        var x = 0.0
        var y = 0.0

        static var axes: [WritableKeyPath<At, Double>] { [\.x, \.y] }
    }

    /// A page of a layout two numbers move, its room told as a toolkit's pass would, and what a seed does to it.
    @MainActor
    private final class Scene {
        var draw: Draw
        let at = State(wrappedValue: At())
        let items = State(wrappedValue: [0, 1, 2])
        let shown = State(wrappedValue: true)
        let faded = State(wrappedValue: 1.0)
        let panel = Control<Stack>()
        let clock = WoundClock()
        let toolkit = QuietToolkit()
        private(set) var runtime: HostRuntime!
        var less = false
        var room = 400.0
        private var fresh = 3

        init(seed: UInt64) {
            draw = Draw(state: seed)
            let bodies: [LayoutBody] = [
                .onChange(response: .milliseconds(200)), .followsLayout(response: .milliseconds(300)), .none,
            ]
            let (every, own) = (bodies[draw.next(3)], bodies[draw.next(3)])
            let law: MotionLaw = draw.next(2) == 0 ? .none : .eased(.milliseconds(160), curve: .linear)
            // Where anything reads a frame, a change is answered with the frame after the one that rested it.
            let read = draw.next(2) == 0
            let (at, items, shown, faded, panel) = (at, items, shown, faded, panel)
            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    if shown.wrappedValue {
                        Layout(items.wrappedValue, parameters: at.projectedValue) { item in
                            if item == 0 { Text("\(item)").layoutBody(own) } else { Text("\(item)") }
                        } placements: { context, at, start in
                            context.subviews.indices.map {
                                // The first by one number, the second by the other, the third by whichever is more.
                                Placement(Rect(
                                    x: Double($0) * context.bounds.width / 4 + ($0 == 1 ? 0 : $0 == 2 ? max(at.x, at.y) : at.x),
                                    y: ($0 == 0 ? 0 : at.y) + start.x * 5, width: 10, height: 10))
                            }
                        }
                        .layoutBodies(every)
                    }
                    let beside = Text("beside").opacity(faded.projectedValue)
                    if read { beside.samples(\.presentationFrame) { _ in } } else { beside }
                }
                .motionLaw(law, for: at.projectedValue)
                .control(panel)
            })
            runtime = HostRuntime(
                clock: clock, reducesMotion: { [unowned self] in less }, makeNative: { _ in NoView() }, log: { _ in })
            runtime.toolkit = toolkit
            runtime.connectWindow()
            runtime.pump.turn()
            frames(2)
        }

        var layout: MountedElement? { runtime.tree.root?.first(type: .layout) }

        /// Whether nothing moves: no number, no child, nothing a patch described.
        var rests: Bool {
            !runtime.stateChannels.isActive && !runtime.tree.layoutBodiesMove && !runtime.animator.isMoving
        }

        func frames(_ count: Int) {
            for _ in 0..<count {
                runtime.pump.turn()
                layout?.reportFrame([0, 0, room, 200, 0, 0, 0, 0], in: runtime)
                clock.time += 16
                runtime.displayCycle.frame(now: clock.time)
            }
        }

        func write() {
            switch draw.next(7) {
            case 0: at.wrappedValue.x = Double(draw.next(4)) * 50
            case 1: at.wrappedValue.y = Double(draw.next(4)) * 50
            case 2: at.wrappedValue = At(x: Double(draw.next(4)) * 50, y: Double(draw.next(4)) * 50)
            case 3: items.wrappedValue.reverse()
            case 4:
                items.wrappedValue.insert(fresh, at: draw.next(items.wrappedValue.count + 1))
                fresh += 1
            case 5: if !items.wrappedValue.isEmpty { items.wrappedValue.remove(at: draw.next(items.wrappedValue.count)) }
            default: faded.wrappedValue = Double(draw.next(3)) / 2
            }
        }

        func change() throws -> PresentationChange {
            try panel.presentationChange { for _ in 0...draw.next(2) { write() } }
        }

        /// Lets go of what a hand holds, or takes one of the numbers in it.
        func hand(lettingGo: Bool = false) {
            guard let state = layout?.driven[.parameters]?.state else { return }

            let (channels, lane) = (runtime.stateChannels, draw.next(2))
            let held = channels.held(state)
            if lettingGo || held.contains(lane) {
                let lanes = (lettingGo ? held : [lane]).map { ReleasedLane(lane: $0, from: 20, destination: 60, velocity: 0) }
                channels.release(state, lanes, now: clock.time, reducesMotion: less)
            } else {
                channels.hold(state, [HeldLane(lane: lane, value: 20, destination: 60)], defers: draw.next(2) == 0)
            }
        }

        /// One thing of all that may happen; a change where it is one.
        func act(_ act: Int) throws -> PresentationChange? {
            switch act {
            case 0...3: return try change()
            case 4: write()
            case 5:
                _ = try? at.projectedValue.x.motionChannel?
                    .move(to: Double(draw.next(5)) * 40, .eased(.milliseconds(400), curve: .linear))
            case 6: try? (draw.next(2) == 0 ? at.projectedValue.x : at.projectedValue.y).motionChannel?.stop()
            case 7: room = [0, 300, 400, 900][draw.next(4)]
            case 8: if draw.next(3) == 0 { shown.wrappedValue.toggle() }
            case 9: less = draw.next(4) == 0
            case 10: hand()
            default: runtime.pump.turn()
            }
            return nil
        }
    }

    /// EVERY CHANGE IS ANSWERED ONCE NOTHING MORE IS DONE, AND NOTHING OF IT IS LEFT: no way, no wait, no frame asked for -
    /// and, where a number somebody else moves plays on and on, answered all the same.
    func testEveryChangeIsAnsweredWhateverHappens() throws {
        for seed in 1...40 {
            let scene = Scene(seed: UInt64(seed))
            var (changes, done): ([PresentationChange], [Int]) = ([], [])
            for _ in 0..<40 {
                done.append(scene.draw.next(12))
                if let change = try scene.act(done[done.count - 1]) { changes.append(change) }
                scene.frames(scene.draw.next(4))
            }
            scene.hand(lettingGo: true)
            let plays = seed.isMultiple(of: 2)
            if plays {
                scene.less = false
                _ = try? scene.at.projectedValue.x.motionChannel?.move(to: 100_000, .eased(.seconds(600), curve: .linear))
            }
            scene.frames(700)

            let (said, waits) = ("seed \(seed), acts \(done)", scene.runtime.tree.changes)
            XCTAssertEqual(changes.filter { $0.answered.applied == nil || $0.answered.settled == nil }.count, 0, said)
            XCTAssertEqual(waits.waitingCount, 0, said)
            XCTAssertEqual(scene.layout?.programPresentation.waysWaitedFor ?? 0, 0, said)
            guard !plays else { continue }
            XCTAssertEqual(waits.entries, 0, said)
            XCTAssertTrue(scene.rests, said)
            XCTAssertFalse(scene.clock.held, said)
        }
    }

    /// A CHANGE ALONE IS ANSWERED AS EVERYTHING IT STARTED HAS COME TO REST: never while a thing still moves, and with the
    /// frame that finds all at rest, or the one after.
    func testAChangeAloneIsAnsweredAsEverythingRests() throws {
        for seed in 1...40 {
            let scene = Scene(seed: UInt64(seed))
            for step in 1...12 {
                let change = try scene.change()
                var (rested, answered): (Int?, Int?)
                for frame in 1...700 where answered == nil {
                    scene.frames(1)
                    if scene.rests { rested = rested ?? frame } else { rested = nil }
                    if change.answered.settled != nil { answered = frame }
                }
                let said = "seed \(seed), change \(step)"
                let (rest, answer) = (try XCTUnwrap(rested, "answered while something moved: \(said)"), try XCTUnwrap(answered, said))
                XCTAssertLessThanOrEqual(answer - rest, 2, said)
                XCTAssertEqual(change.answered.settled, .settled, "nobody else did anything: \(said)")
                scene.frames(3)
            }
        }
    }

    /// A page of what moves with no layout: a view that comes and goes by a transition, moved by a state nothing else shows, a
    /// property its body reads, a state shown converted from another by a scale the body reads, one an engine of the
    /// application's animates.
    @MainActor
    private final class Page {
        var draw: Draw
        let shown = State(wrappedValue: true)
        let dimmed = State(wrappedValue: false)
        let part = State(wrappedValue: 0.0)
        let scale = State(wrappedValue: 100.0)
        let offset = State(wrappedValue: 0.0)
        let driven = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        let clock = WoundClock()
        let toolkit = QuietToolkit()
        private(set) var runtime: HostRuntime!

        init(seed: UInt64) {
            draw = Draw(state: seed)
            let (shown, dimmed, part, scale, offset) = (shown, dimmed, part, scale, offset)
            let (driven, panel) = (driven, panel)
            Renderer.shared.setApplication(OneWindowApplication {
                let across = scale.wrappedValue
                VStack {
                    if shown.wrappedValue {
                        Text("comes and goes")
                            .translationX(offset.projectedValue)
                            .transition(Transition(enter: .opacity, exit: .opacity))
                            .motionLaw(.eased(.milliseconds(120), curve: .linear))
                            .id("comes")
                    }
                    Text("dims")
                        .opacity(dimmed.wrappedValue ? 0.2 : 1)
                        .motionLaw(.eased(.milliseconds(200), curve: .linear))
                    Text("converted").translationX(part.projectedValue.convert { $0 * across })
                    Text("driven").translationY(driven.projectedValue)
                }
                .engine(animating: driven.projectedValue) { _, motion in
                    let left = motion.destination - motion.value
                    guard abs(left) > 10 else {
                        motion.finish()
                        return .wait
                    }
                    motion.update(value: motion.value + (left > 0 ? 10 : -10), velocity: 600)
                    return .again
                }
                .motionLaw(.eased(.milliseconds(160), curve: .linear), for: part.projectedValue)
                .motionLaw(.eased(.milliseconds(240), curve: .linear), for: offset.projectedValue)
                .control(panel)
            })
            runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in
                let view = NoView()
                view.animatesProperties = true
                view.keepsExits = true
                return view
            }, log: { _ in })
            runtime.toolkit = toolkit
            runtime.connectWindow()
            runtime.pump.turn()
            frames(2)
        }

        func frames(_ count: Int) {
            for _ in 0..<count {
                runtime.pump.turn()
                clock.time += 16
                runtime.displayCycle.frame(now: clock.time)
            }
        }

        /// Whether nothing moves: nothing the animator advances, no view on its way out, no engine short of its destination.
        var rests: Bool {
            !runtime.animator.isMoving && !runtime.stateChannels.isActive
                && runtime.tree.root?.first(type: .stack)?.retainedExits.isEmpty != false
                && Renderer.shared.storage(of: driven.number)?.engineMovement?()?.ended != nil
        }

        func write() {
            switch draw.next(6) {
            case 4: scale.wrappedValue = Double(1 + draw.next(3)) * 100
            case 5: offset.wrappedValue = Double(draw.next(3)) * 40
            case 0: shown.wrappedValue.toggle()
            case 1: dimmed.wrappedValue.toggle()
            case 2: part.wrappedValue = Double(draw.next(4)) / 4
            default: driven.wrappedValue = Double(draw.next(4)) * 60
            }
        }

        func change() throws -> PresentationChange {
            try panel.presentationChange { for _ in 0...draw.next(2) { write() } }
        }
    }

    /// WHAT MOVES WITH NO LAYOUT IS WAITED FOR ALIKE: an entry, an exit, a property, a converted state, an engine's - each to
    /// its end and no further, by a change alone; and answered, whatever else is written meanwhile.
    func testAChangeOfWhatMovesWithNoLayoutEndsWithIt() throws {
        for seed in 1...40 {
            let page = Page(seed: UInt64(seed))
            for step in 1...12 {
                let change = try page.change()
                var (rested, answered): (Int?, Int?)
                for frame in 1...300 where answered == nil {
                    page.frames(1)
                    if page.rests { rested = rested ?? frame } else { rested = nil }
                    if change.answered.settled != nil { answered = frame }
                }
                let said = "seed \(seed), change \(step)"
                let (rest, answer) = (try XCTUnwrap(rested, "answered while something moved: \(said)"), try XCTUnwrap(answered, said))
                XCTAssertLessThanOrEqual(answer - rest, 2, said)
                XCTAssertEqual(change.answered.settled, .settled, "nobody else did anything: \(said)")
                page.frames(3)
            }

            var changes: [PresentationChange] = []
            for _ in 0..<40 {
                if page.draw.next(3) == 0 { page.write() } else { changes.append(try page.change()) }
                page.frames(page.draw.next(4))
            }
            page.frames(300)
            XCTAssertEqual(changes.filter { $0.answered.settled == nil }.count, 0, "seed \(seed)")
            XCTAssertEqual(page.runtime.tree.changes.entries, 0, "seed \(seed)")
            XCTAssertFalse(page.clock.held, "seed \(seed)")
        }
    }
}
