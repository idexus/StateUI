// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A field removed and another of its name put in its place: nothing of the first reaches the second.
@MainActor
final class ReturningIdentityTests: XCTestCase {
    /// A handle whose field left is on no view: the field put in its place wearing another handle is that handle's
    /// alone.
    func testAHandleWhoseFieldLeftReachesNoFieldInItsPlace() async throws {
        let fields = Fields()
        let runtime = fields.open()
        let old = try fields.editor(in: runtime)
        let first = try await focus(fields.original, in: runtime)
        XCTAssertTrue(first === old)

        fields.stage = .empty
        runtime.pump.turn()
        XCTAssertNil(runtime.tree.root?.first(id: .named("editor")))
        fields.stage = .replacement
        runtime.pump.turn()
        let new = try fields.editor(in: runtime)
        XCTAssertFalse(old === new)
        let live = try await focus(fields.current, in: runtime)
        XCTAssertTrue(live === new)

        do {
            let target = try await focus(fields.original, in: runtime)
            XCTFail(target === new ? "The removed field's focus act reached its replacement"
                                   : "The removed field's focus act succeeded")
        } catch StateUIError.controlOnNoView {}
        XCTAssertTrue(fields.original.places.isEmpty)
    }

    /// AN IDENTITY SCOPE CARRIES NO ITEM FROM ONE BAR TO ANOTHER, though it names it: a bar holds its items in native views of
    /// its own - as the item's edge changes, from one toolbar of the page's to another, and between a toolbar in content and the
    /// page's own.
    func testAScopedItemIsAnotherOnAnotherBar() throws {
        let query = State(wrappedValue: "")
        let field = { SearchField(query.projectedValue).id("search") }
        let tools = { ToolbarGroup { Button("Add") {} }.id("tools") }
        let pages: [(road: String, page: (Bool) -> any View)] = [
            ("the edge changes", { away in Text("Page").toolbar(away ? .bottom : .top) { field() } }),
            ("another toolbar of the page's", { away in
                Text("Page").toolbar { if !away { field() } }.toolbar(.bottom) { if away { field() } }
            }),
            ("a toolbar in content", { away in
                VStack { if away { Toolbar { field() } } }.toolbar { if !away { field() } }
            }),
            ("a group, the edge the same", { away in
                VStack { if away { Toolbar { tools() } } }.toolbar(.bottom) { if !away { tools() } }
            }),
        ]
        for (road, page) in pages {
            let away = State(wrappedValue: false)
            Renderer.shared.setApplication(OneWindowApplication {
                VStack { AnyView(page(away.wrappedValue)) }.identityScope(keeping: ["search", "tools"])
            })
            let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
            runtime.connectWindow()
            runtime.pump.turn()
            let shown = { runtime.tree.root?.first(type: .toolbarSearchField) ?? runtime.tree.root?.first(type: .toolbarGroup) }
            var standing = try XCTUnwrap(shown(), road)
            for moved in [true, false] {
                away.wrappedValue = moved
                runtime.pump.turn()
                let item = try XCTUnwrap(shown(), road)
                XCTAssertFalse(item === standing, "\(road), away: \(moved)")
                standing = item
            }
        }
    }

    /// A removed field's late edit changes neither the binding it shared nor what its replacement heard.
    func testALateEditOfARemovedFieldReachesNothing() throws {
        let fields = Fields()
        let runtime = fields.open()
        let old = try fields.editor(in: runtime)
        func edit(_ element: MountedElement, _ text: String) {
            element.reportUserChange(.text, .textChanged, .string(text), in: runtime)
        }
        edit(old, "before")
        XCTAssertEqual(fields.text, "before")
        XCTAssertEqual(fields.edits, ["old before"])

        fields.stage = .empty
        runtime.pump.turn()
        XCTAssertNil(runtime.tree.root?.first(id: .named("editor")))
        fields.stage = .replacement
        runtime.pump.turn()
        let new = try fields.editor(in: runtime)
        XCTAssertFalse(old === new)
        edit(old, "late")
        XCTAssertEqual(fields.text, "before")
        XCTAssertEqual(fields.edits, ["old before"])
        edit(new, "after")
        XCTAssertEqual(fields.text, "after")
        XCTAssertEqual(fields.edits, ["old before", "new after"])
    }

    private func focus(_ handle: Control<TextField>, in runtime: HostRuntime) async throws -> MountedElement? {
        let request = Task.immediate { @MainActor in try await handle.focus() }
        var focused: MountedElement?
        for call in runtime.core.takeActCalls() {
            XCTAssertEqual(call.act, .focus)
            do {
                focused = try runtime.tree.element(for: call)
                runtime.core.reply(call, [.bool(true)])
            } catch {
                runtime.core.fail(call, error.reason, log: { _ in })
            }
        }
        _ = try await request.value
        return focused
    }

    @MainActor
    private final class Fields {
        enum Stage { case original, empty, replacement }
        @State var stage = Stage.original
        @State var text = "editor"
        let original = Control<TextField>()
        let current = Control<TextField>()
        var edits: [String] = []

        func open() -> HostRuntime {
            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    if self.stage == .original {
                        TextField(self.$text).control(self.original).id("editor")
                            .onTextChanged { self.edits.append("old " + $0) }
                    } else if self.stage == .replacement {
                        TextField(self.$text).control(self.current).id("editor")
                            .onTextChanged { self.edits.append("new " + $0) }
                    }
                }
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            return runtime
        }

        func editor(in runtime: HostRuntime) throws -> MountedElement {
            try XCTUnwrap(runtime.tree.root?.first(id: .named("editor")))
        }
    }

    /// A KEPT BUTTON GOES ON, words and action, as the layout around it turns from a stack into a grid of the same name.
    func testAReplacementLayoutKeepsTheSameButtonAndItsAction() throws {
        let grid = State(wrappedValue: false)
        let presses = State(wrappedValue: 0)

        @ViewBuilder func action(_ available: Bool) -> some View {
            if available {
                Button("Edit") { presses.wrappedValue += 1 }
            } else {
                Text("Wait")
            }
        }
        func note() -> some View {
            action(true).id("note").onCreated {}
        }

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if grid.wrappedValue {
                    Grid { note() }.id("pane")
                } else {
                    VStack { note() }.id("pane")
                }
            }
            .identityScope(keeping: ["note"])
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let before = try XCTUnwrap(runtime.tree.root?.first(type: .button))

        grid.wrappedValue = true
        runtime.pump.turn()
        let after = try XCTUnwrap(runtime.tree.root?.first(type: .button),
                                  "the new grid has no Edit button")
        XCTAssertIdentical(after, before)
        after.send(.clicked, [], in: runtime)
        XCTAssertEqual(presses.wrappedValue, 1, "Edit lost its handler")
    }

    /// A VIEW GONE AND BACK WITHIN ONE MESSAGE is told nothing it has: a document is not loaded again.
    func testAnOpeningReturningWithinOneMessageDoesNotReloadItsSource() throws {
        let stage = State(wrappedValue: 0)

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if stage.wrappedValue == 1 {
                    Text("Choosing an opening")
                        .onCreated { stage.wrappedValue = 2 }
                } else {
                    WebView(html: "<input value='original'>").id("document")
                }
            }
            .identityScope(keeping: ["document"])
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        let editor = try XCTUnwrap(
            runtime.tree.root?.first(type: WebViewContract.nodeType))
        let native = try XCTUnwrap(editor.native as? NoView)
        let source = WebViewContract.source.token
        XCTAssertNotNil(editor.properties[source])
        native.appliedChanges = []

        stage.wrappedValue = 1
        runtime.pump.turn()

        XCTAssertEqual(stage.wrappedValue, 2)
        XCTAssertIdentical(
            runtime.tree.root?.first(type: WebViewContract.nodeType), editor)
        XCTAssertFalse(native.appliedChanges.contains {
            $0.changed.contains(source)
        }, "the unchanged document was loaded again on its return")
    }

    /// A SCOPE'S PARKING PLACE IS ITS OWN: a stack its content comes to be is another.
    func testTheParkingPlaceCannotBecomeTheVisibleStack() throws {
        let ready = State(wrappedValue: false)
        let draft = State(wrappedValue: "Draft")
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                let view = ready.wrappedValue
                    ? AnyView(ZStack { TextField(draft.projectedValue).id("field") })
                    : AnyView(Text("Loading").id("loading"))
                view.identityScope(keeping: ["loading"])
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        func parking() throws -> MountedElement {
            func hidden(_ element: MountedElement) -> MountedElement? {
                element.type == .zStack && element.value(.isVisible) == .bool(false) ? element : element.held.lazy.compactMap(hidden).first
            }
            return try XCTUnwrap(runtime.tree.root.flatMap(hidden), "no parking place")
        }
        let before = try parking()

        ready.wrappedValue = true
        runtime.pump.turn()

        let field = try XCTUnwrap(runtime.tree.root?.first(id: .named("field")))
        XCTAssertTrue(field.standsInSight)
        XCTAssertIdentical(try parking(), before, "the parking place is another")
        XCTAssertNotIdentical(field.parent, before, "the visible stack is the old parking place")
        XCTAssertNotEqual(field.presented(.isEnabled), .bool(false),
                          "the new field was presented disabled")
    }

    private struct DocumentPanel: View {
        var body: some View {
            VStack {
                WebView(html: "<input id='draft'>").id("document")
            }
        }
    }

    /// A KEPT EDITOR SHOWN WITHOUT ITS KEPT PANEL, AND SET ASIDE AGAIN, IS THE SAME EDITOR as often as it goes and comes.
    func testAnEditorTakenOutOfAParkedPanelCanBeParkedAgain() throws {
        let stage = State(wrappedValue: 0)

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if stage.wrappedValue == 0 {
                    DocumentPanel().id("panel")
                }
                if stage.wrappedValue == 2 {
                    WebView(html: "<input id='draft'>").id("document")
                }
            }
            .identityScope(keeping: ["panel", "document"])
        })

        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        let original = try XCTUnwrap(
            runtime.tree.root?.first(type: WebViewContract.nodeType))

        for next in [1, 2, 1, 2, 0] {
            stage.wrappedValue = next
            runtime.pump.turn()

            let editor = try XCTUnwrap(
                runtime.tree.root?.first(type: WebViewContract.nodeType),
                "the reserved document disappeared at stage \(next)")
            XCTAssertIdentical(editor, original,
                               "the reserved document was remade")
            XCTAssertEqual(editor.standsInSight, next != 1)
        }
    }

    /// AN EDITOR SET ASIDE KEEPS THE DOCUMENT IT SHOWED LAST, whatever a panel that once held it still says.
    func testParkingAnEditorDoesNotRestoreItsFormerPanelsSource() throws {
        let stage = State(wrappedValue: 0)
        let document = State(wrappedValue: "<p>Loading</p>")

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                let html = document.wrappedValue

                if stage.wrappedValue == 0 {
                    VStack {
                        WebView(html: html).id("draft")
                    }
                    .id("panel")
                }

                if stage.wrappedValue == 1 {
                    VStack {
                        WebView(html: html).id("draft")
                    }
                }
            }
            .identityScope(keeping: ["draft", "panel"])
        })

        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        let editor = try XCTUnwrap(
            runtime.tree.root?.first(type: WebViewContract.nodeType))
        let source = WebViewContract.source.token
        let loading = try XCTUnwrap(editor.properties[source])

        stage.wrappedValue = 1
        runtime.pump.turn()
        document.wrappedValue = "<input id='draft' value='original'>"
        runtime.pump.turn()

        let loaded = try XCTUnwrap(editor.properties[source])
        XCTAssertNotEqual(loaded, loading)
        let native = try XCTUnwrap(editor.native as? NoView)
        native.appliedChanges = []

        for next in [2, 1] {
            stage.wrappedValue = next
            runtime.pump.turn()

            XCTAssertIdentical(
                runtime.tree.root?.first(type: WebViewContract.nodeType),
                editor)
            XCTAssertEqual(editor.properties[source], loaded,
                           "parking restored the former panel's document")
        }

        XCTAssertFalse(native.appliedChanges.contains {
            $0.changed.contains(source)
        }, "the edited document was loaded again")
    }
}
