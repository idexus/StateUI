// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// An act through a handle is for the view its caller saw: performed on the view standing since, refused for one a
/// later message made in its place.
/// Design: docs/design/host/runtime.md#an-act-is-for-the-view-its-caller-saw
@MainActor
final class ActForTheViewSeenTests: XCTestCase {
    /// A toolkit that finds each act's view as a host does, and answers it: the view it reached, or why none.
    private final class Performing: RuntimeToolkit {
        unowned let runtime: HostRuntime
        var reached: [MountedElement] = []
        var refused: [String] = []

        init(_ runtime: HostRuntime) { self.runtime = runtime }

        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func open(link address: String) {}
        func focus(_ element: MountedElement) {}

        /// What performs an act the toolkit does not itself; whether it took the act.
        var registered: ((HostActCall) -> Bool)?

        func perform(_ call: HostActCall) {
            if registered?(call) == true { return }
            guard call.act == .focus else { return }
            do {
                reached.append(try runtime.tree.element(for: call))
                runtime.core.reply(call, [.bool(true)])
            } catch {
                refused.append(error.reason)
                runtime.core.fail(call, error.reason, log: { _ in })
            }
        }
    }

    private func open(_ page: Page) async -> (HostRuntime, Performing) {
        Renderer.shared.setApplication(OneWindowApplication { page.view })
        let runtime = HostRuntime.still()
        let toolkit = Performing(runtime)
        runtime.toolkit = toolkit
        runtime.connectWindow()
        await turn(runtime)
        return (runtime, toolkit)
    }

    private var time = 0.0

    /// Turns until nothing is left to run: a handler's act is performed as the turn that took it is presented,
    /// and the handler it answers goes on once the main actor runs it.
    private func turn(_ runtime: HostRuntime) async {
        for _ in 0..<6 {
            runtime.pump.turn()
            runtime.displayCycle.frame(now: time)
            time += 16
            await Task.yield()
        }
    }

    /// A field focused by its own creation takes the act: its handler ran after the render that made it, and that
    /// render is the one it saw.
    func testAFieldFocusedAsItIsCreatedTakesTheAct() async throws {
        let page = Page()
        page.focusesAsCreated = true
        let (runtime, toolkit) = await open(page)
        let field = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))

        XCTAssertEqual(toolkit.refused, [])
        XCTAssertEqual(toolkit.reached.count, 1)
        XCTAssertTrue(toolkit.reached.first === field)
        XCTAssertEqual(page.answers, ["took"])
    }

    /// A field shown by a write takes the act of the handler that write's render runs: the handler saw the render
    /// that made the field, though its message was not sent yet.
    func testAFieldShownByAWriteTakesTheActOfThatRendersHandler() async throws {
        let page = Page()
        page.shown = false
        page.focusesAsShown = true
        let (runtime, toolkit) = await open(page)
        XCTAssertNil(runtime.tree.root?.first(id: .named("editor")))

        page.shown = true
        await turn(runtime)

        let field = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))
        XCTAssertEqual(toolkit.refused, [])
        XCTAssertTrue(toolkit.reached.first === field)
        XCTAssertEqual(page.answers, ["took"])
    }

    /// A field written in the breath that focuses it takes the act: the render changed it and made no other.
    func testAFieldChangedInTheSameBreathTakesTheAct() async throws {
        let page = Page()
        let (runtime, toolkit) = await open(page)
        let field = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))

        page.act { page.enabled = false }
        await turn(runtime)

        XCTAssertTrue(toolkit.reached.first === field, "the same view, changed")
        XCTAssertTrue(runtime.tree.root?.first(id: .named("editor")) === field)
        XCTAssertEqual(page.answers, ["took"])
    }

    /// A view made again in the breath that focuses it refuses the act - the caller saw the view before - and
    /// the next act through the handle it still wears reaches the new one.
    func testAViewMadeAgainRefusesTheActSentBeforeIt() async throws {
        let page = Page()
        let (runtime, toolkit) = await open(page)
        let old = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))

        page.act { page.other = true }
        await turn(runtime)

        let new = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))
        XCTAssertFalse(new === old, "another view stands under the same name")
        XCTAssertEqual(toolkit.reached.count, 0, "and the act sent before it reached neither")
        XCTAssertEqual(toolkit.refused.count, 1)
        XCTAssertTrue(toolkit.refused.first?.contains("was made after") == true, "\(toolkit.refused)")
        XCTAssertEqual(page.answers.count, 1)
        XCTAssertTrue(page.answers.first?.contains("was made after") == true, "\(page.answers)")

        page.act {}
        await turn(runtime)

        XCTAssertTrue(toolkit.reached.first === new, "the handle the new view wears reaches it")
        XCTAssertEqual(page.answers.last, "took")
    }

    /// A field turned to another kind in the breath that focuses it is another element made in its place: it refuses
    /// the act sent before it, and the next act through the handle reaches it, the search field now.
    func testAFieldOfAnotherKindRefusesTheActSentBeforeIt() async throws {
        let page = Page()
        page.flipsKind = true
        let (runtime, toolkit) = await open(page)
        let old = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))
        XCTAssertEqual(old.type, .textField)

        page.act { page.searching = true }
        await turn(runtime)

        let new = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))
        XCTAssertEqual(new.type, .searchField, "a search field made in its place")
        XCTAssertFalse(new === old)
        XCTAssertEqual(toolkit.reached.count, 0, "the act sent before it reached neither")
        XCTAssertTrue(toolkit.refused.first?.contains("was made after") == true, "\(toolkit.refused)")

        page.act {}
        await turn(runtime)

        XCTAssertTrue(toolkit.reached.first === new, "the handle reaches the search field")
        XCTAssertEqual(page.answers.last, "took")
    }

    /// A view taken away in the breath that focuses it refuses the act, though it is kept on screen as it leaves.
    func testAViewLeavingRefusesTheActSentBeforeIt() async throws {
        let page = Page()
        page.leavesFading = true
        let (runtime, toolkit) = await open(page)
        XCTAssertNotNil(runtime.tree.root?.first(id: .named("editor")))

        page.act { page.shown = false }
        await turn(runtime)

        XCTAssertEqual(toolkit.reached.count, 0)
        XCTAssertEqual(toolkit.refused.count, 1)
        XCTAssertTrue(toolkit.refused.first?.contains("there is no view") == true, "\(toolkit.refused)")
    }

    /// A view answers an act whose caller saw the message that made it or a later one, and one that says no
    /// message at all; it refuses one whose caller saw only an earlier message. A message describing the whole
    /// tree again makes no view anew, so an act sent before it still reaches the view standing.
    func testAViewAnswersWhoSawItMadeAndRefusesWhoDidNot() async throws {
        let page = Page()
        let (runtime, _) = await open(page)
        let field = try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))
        let made = try XCTUnwrap(field.madeIn, "a view a message made knows which")
        let place = try page.editor.address.target
        func call(seen: Int32?) -> HostActCall {
            HostActCall(act: .focus, arguments: [place], completion: nil, seen: seen)
        }

        XCTAssertTrue(try runtime.tree.element(for: call(seen: made)) === field, "the message that made it is seen")
        XCTAssertTrue(try runtime.tree.element(for: call(seen: made &+ 3)) === field, "and so is every later one")
        XCTAssertTrue(try runtime.tree.element(for: call(seen: nil)) === field, "an act no handle sent names a place alone")
        XCTAssertThrowsError(try runtime.tree.element(for: call(seen: made &- 1)), "its caller saw the tree before it")

        let whole = runtime.core.render(baseline: 0)
        XCTAssertTrue(whole.complete)
        runtime.intake.take(whole.root, generation: whole.generation) { runtime.tree.apply($0, complete: true) }

        XCTAssertTrue(runtime.tree.root?.first(id: .named("editor")) === field, "a whole message makes no view anew")
        XCTAssertTrue(try runtime.tree.element(for: call(seen: made)) === field)
    }

    /// An application's own control's act, registered on the host: a view made again before the act is received
    /// refuses it, and one made again after it was received and before its performer began fails it as left. The
    /// performer ran on neither, and the next act through the handle reaches the view standing.
    func testARegisteredActBeginsOnNoViewMadeInItsCallersPlace() async throws {
        let page = WheelPage()
        Renderer.shared.setApplication(OneWindowApplication { page.view })
        let runtime = HostRuntime.still()
        let acts = RegisteredActs<MountedElement>()
        var spun: [MountedElement] = []
        acts.add(SeenWheelContract.spin, control: { $0 }) { wheel in
            spun.append(wheel)
            return "spun"
        }
        let toolkit = Performing(runtime)
        var received = 0
        toolkit.registered = { call in
            received += 1
            return acts.perform(call, in: runtime.tree, core: runtime.core, view: { $0 }, log: { _ in })
        }
        runtime.toolkit = toolkit
        runtime.connectWindow()
        await turn(runtime)
        let first = try XCTUnwrap(runtime.tree.root?.first(id: .named("wheel")))

        // Made again in the breath that calls: the act is received for a view its caller never saw.
        page.spin { page.other = true }
        await turn(runtime)
        let second = try XCTUnwrap(runtime.tree.root?.first(id: .named("wheel")))
        XCTAssertFalse(second === first)
        XCTAssertEqual(received, 1)
        XCTAssertTrue(page.answers.last?.contains("was made after") == true, "\(page.answers)")

        // Received for the view standing, which is made again before the performer begins.
        page.spin {}
        runtime.pump.turn()
        runtime.displayCycle.frame(now: time)
        XCTAssertEqual(received, 2, "the act is received, its performer not begun")
        page.other = false
        runtime.pump.turn()
        XCTAssertFalse(runtime.tree.root?.first(id: .named("wheel")) === second, "another view stands in its place")
        await turn(runtime)
        XCTAssertTrue(page.answers.last?.contains("left before its act began") == true, "\(page.answers)")
        XCTAssertTrue(spun.isEmpty, "the performer began on no view its caller did not see")

        page.spin {}
        await turn(runtime)
        XCTAssertEqual(spun.count, 1)
        XCTAssertTrue(spun.first === runtime.tree.root?.first(id: .named("wheel")), "the handle reaches the view standing")
        XCTAssertEqual(page.answers.last, "spun")
    }

    /// A sample asked through a handle while its view moves is of one moment: what the movement has got the view
    /// to, and the rectangle drawn that far from where its layout puts it.
    func testASampleAskedMidMovementIsOfOneMoment() async throws {
        let page = MovingPage()
        Renderer.shared.setApplication(OneWindowApplication { page.view })
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        let toolkit = Performing(runtime)
        toolkit.registered = { call in
            guard call.act == .presentationSample else { return false }
            do {
                let sample = try XCTUnwrap(try runtime.tree.element(for: call).presentationSample)
                runtime.core.reply(call, [sample.memberValue])
            } catch {
                runtime.core.fail(call, "\(error)", log: { _ in })
            }
            return true
        }
        runtime.toolkit = toolkit
        runtime.connectWindow()
        func frame(_ at: Double) async {
            clock.time = at
            runtime.pump.turn()
            runtime.displayCycle.frame(now: at)
            await Task.yield()
        }
        await frame(0)
        let panel = try XCTUnwrap(runtime.tree.root?.first(id: .named("panel")))
        (panel.native as? NoView)?.frame = [20, 30, 100, 40, 20, 30, 20, 30]

        // Half of its two hundred milliseconds in, the sample is asked for.
        page.shift = 100
        await frame(16)
        await frame(116)
        page.ask()
        for time in [117.0, 118, 119] { await frame(time) }

        let sample = try XCTUnwrap(page.samples.first, "\(page.failures)")
        XCTAssertGreaterThan(sample.translation.x, 0, "the movement is under way")
        XCTAssertLessThan(sample.translation.x, 100)
        XCTAssertEqual(sample.layoutFrame, Rect(x: 20, y: 30, width: 100, height: 40), "its layout's place stands")
        XCTAssertEqual(
            sample.presentationFrame.x - sample.layoutFrame.x, sample.translation.x, accuracy: 0.001,
            "drawn as far from its place as the movement has got it")
    }

    /// The order of two messages holds across the counter's wrap, which skips zero.
    func testALaterMessageIsLaterAcrossTheWrap() {
        XCTAssertTrue(PatchIntake.isLater(6, than: 5))
        XCTAssertFalse(PatchIntake.isLater(5, than: 5))
        XCTAssertFalse(PatchIntake.isLater(4, than: 5))
        XCTAssertTrue(PatchIntake.isLater(.min, than: .max), "the counter wrapped")
        XCTAssertFalse(PatchIntake.isLater(.max, than: .min))
        XCTAssertTrue(PatchIntake.isLater(1, than: -1), "and skipped zero")
        XCTAssertFalse(PatchIntake.isLater(-1, than: 1))
    }

    /// A page of one field wearing a handle, and what each act through it answered.
    @MainActor
    private final class Page {
        @State var enabled = true
        @State var other = false
        @State var searching = false
        var flipsKind = false
        @State var shown = true
        @State var editor = Control<TextField>()
        @State var name = ""
        var focusesAsCreated = false
        var focusesAsShown = false
        var leavesFading = false
        var answers: [String] = []

        /// Writes, then focuses through the handle in the same breath.
        func act(_ write: () -> Void) {
            write()
            _ = Task.immediate { @MainActor in await self.focus() }
        }

        func focus() async {
            do {
                answers.append(try await editor.focus() ? "took" : "refused")
            } catch {
                answers.append("\(error)")
            }
        }

        var view: any View {
            VStack {
                if self.shown, self.flipsKind {
                    TextField(self.$name).kind(self.searching ? .search : .plain).control(self.editor).id("editor")
                } else if self.shown {
                    if self.other {
                        Second(name: self.$name, editor: self.editor).id("editor")
                    } else {
                        First(page: self).id("editor")
                    }
                }
            }
            .onChanged(self.shown, policy: .ignoreWhileRunning) {
                if self.focusesAsShown && self.shown { await self.focus() }
            }
        }
    }

    /// One kind of view showing the field.
    private struct First: View {
        let page: Page

        var body: some View {
            let field = TextField(page.$name).control(page.editor).isEnabled(page.enabled)
                .onCreated { if page.focusesAsCreated { await page.focus() } }
            return page.leavesFading ? AnyView(field.transition(.symmetric(.opacity))) : AnyView(field)
        }
    }

    /// Another kind of view showing a field: under one name it is made in the first one's place.
    private struct Second: View {
        @Binding var name: String
        let editor: Control<TextField>

        var body: some View {
            TextField($name).control(editor)
        }
    }
}

/// A control of an application's own, which its host performs an act on.
private enum SeenWheelContract: ElementContract {
    static let nodeType: NodeType = "Seen.Wheel"
    static let tiers: [any Tier.Type] = [ViewContract.self]

    static let spin = ElementAct<Self, Void, String>("spin")

    static let members: [any ContractMember] = [spin]
}

private struct SeenWheel: ElementView {
    var node = Node(contract: SeenWheelContract.self)
}

/// A page of one wheel wearing a handle, made by one kind of view or another, and what each act answered.
@MainActor
private final class WheelPage {
    @State var other = false
    @State var wheel = Control<SeenWheel>()
    var answers: [String] = []

    /// Writes, then spins through the handle in the same breath.
    func spin(_ write: () -> Void) {
        write()
        _ = Task.immediate { @MainActor in
            do {
                self.answers.append(try await self.wheel.call(SeenWheelContract.spin))
            } catch {
                self.answers.append("\(error)")
            }
        }
    }

    var view: any View {
        VStack {
            if self.other {
                Turned(wheel: self.wheel).id("wheel")
            } else {
                Standing(wheel: self.wheel).id("wheel")
            }
        }
    }

    private struct Standing: View {
        let wheel: Control<SeenWheel>

        var body: some View { SeenWheel().control(wheel) }
    }

    private struct Turned: View {
        let wheel: Control<SeenWheel>

        var body: some View { SeenWheel().control(wheel) }
    }
}

/// A page of one panel a state moves across, wearing a handle, and what each sample asked of it answered.
@MainActor
private final class MovingPage {
    @State var shift = 0.0
    @State var panel = Control<Rectangle>()
    var samples: [PresentationSample] = []
    var failures: [String] = []

    func ask() {
        _ = Task.immediate { @MainActor in
            do {
                self.samples.append(try await self.panel.presentationSample())
            } catch {
                self.failures.append("\(error)")
            }
        }
    }

    var view: any View {
        VStack {
            Rectangle()
                .translationX(self.$shift)
                .control(self.panel)
                .id("panel")
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear), for: self.$shift)
    }
}
