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

        func perform(_ call: HostActCall) {
            guard call.act == .focus else { return }
            do {
                reached.append(try runtime.tree.aimed(call))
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

        XCTAssertTrue(try runtime.tree.aimed(call(seen: made)) === field, "the message that made it is seen")
        XCTAssertTrue(try runtime.tree.aimed(call(seen: made &+ 3)) === field, "and so is every later one")
        XCTAssertTrue(try runtime.tree.aimed(call(seen: nil)) === field, "an act no handle sent names a place alone")
        XCTAssertThrowsError(try runtime.tree.aimed(call(seen: made &- 1)), "its caller saw the tree before it")

        let whole = runtime.core.render(baseline: 0)
        XCTAssertTrue(whole.complete)
        runtime.intake.take(whole.root, generation: whole.generation) { runtime.tree.apply($0, complete: true) }

        XCTAssertTrue(runtime.tree.root?.first(id: .named("editor")) === field, "a whole message makes no view anew")
        XCTAssertTrue(try runtime.tree.aimed(call(seen: made)) === field)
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
                if self.shown {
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
