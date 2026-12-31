// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

extension StyleKey where Target == Text {
    fileprivate static let chevron = StyleKey("Chevron")
}

/// A view holding a button, as a row an application composes does.
private struct TappedBadge: View {
    var body: some View { Button("Inside") {} }
}

/// A part composed of a view of its own, built once and carried while nothing it reads moves.
private struct Chevron: View {
    let builds: ControlContentTests.Count

    var body: some View {
        builds.built += 1
        return Text(">").controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
    }
}

/// A control's own content, and a part's look in the state of the control holding it.
/// Design: docs/design/views/controls.md#a-controls-own-content
@MainActor
final class ControlContentTests: XCTestCase {
    final class Count { var built = 0 }

    private func made(_ count: Count, _ words: String) -> Stack {
        count.built += 1
        return HStack {
            Text(words)
            Text(">").id("chevron").controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
        }
    }

    private func row(_ words: String, _ count: Count) -> Button {
        Button(words) {} content: { self.made(count, words) }.id(words)
    }

    /// The patches that say anything of a property.
    private func changed(_ patch: HostPatch) -> [HostPatch] {
        patch.subtree.filter { !$0.properties.isEmpty || !$0.clearedProperties.isEmpty }
    }

    /// Fires `event` of `patch`'s element and answers what the next clean walk says.
    private func fire(_ renders: Renders, _ patch: HostPatch, _ event: EventKey) throws -> HostPatch {
        let handler = try XCTUnwrap(patch.events?[event], "\(event.name) is heard")
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(handler))
        return renders.revisit(changed: Renderer.shared.pendingChanges)
    }

    private func said(since count: Int, _ words: String) -> [String] {
        SaidOnce.shared.everySaid.dropFirst(count).filter { $0.contains(words) }
    }

    override func tearDown() async throws {
        Renderer.shared.clearInvalidation()
    }

    // MARK: - The content

    /// THE CONTENT IS MADE ON A PAGE ALONE: a bar and a menu show the button's words, say `content` is left out,
    /// and never run its builder.
    func testTheContentIsMadeOnAPageAlone() throws {
        let before = SaidOnce.shared.everySaid.count
        let (page, bar, menu) = (Count(), Count(), Count())

        let shown = Renders().settled(VStack { self.row("Account", page) }.node)
        XCTAssertEqual(page.built, 1, "made once on a page")
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        XCTAssertEqual(slot.subtree.filter { $0.type == .text }.count, 2, "its views stand under the slot")

        let onBar = Renders().render(VStack { Text("Page").toolbar { self.row("Account", bar) } }.node)
        XCTAssertEqual(bar.built, 0, "a bar never makes it")
        XCTAssertNil(onBar.subtree.first { $0.type == .controlContent })
        let inMenu = Renders().render(VStack { Text("Page").contextMenu { self.row("Account", menu) } }.node)
        XCTAssertEqual(menu.built, 0, "a menu never makes it")
        XCTAssertNil(inMenu.subtree.first { $0.type == .controlContent })
        XCTAssertFalse(said(since: before, "content").isEmpty, "left out by name")
    }

    /// A CONTROL HOLDING CONTENT SAYS SO AND HEARS WHAT ITS PARTS MAY FOLLOW in its first patch - the press, the
    /// pointer, the keyboard - where one holding none says and hears nothing of them.
    func testAControlHoldingContentSaysSoAndHearsItsPartsFacts() throws {
        let first = Renders().settled(VStack { self.row("A", Count()); Button("Plain") {} }.node)
        let buttons = first.subtree.filter { $0.type == .button }
        let facts: [EventKey] = [.pressed, .released, .pointerEntered, .pointerExited, .isFocusedChanged]

        XCTAssertEqual(buttons[0].properties[.showsContent], .bool(true))
        XCTAssertEqual(facts.filter { buttons[0].events?[$0] == nil }, [], "every fact heard")
        XCTAssertNil(buttons[1].properties[.showsContent])
        XCTAssertEqual(facts.filter { buttons[1].events?[$0] != nil }, [], "a button of words alone hears none")
    }

    /// THE CONTENT IS DEAF AND OUT OF A SCREEN READER'S WAY: the hand reaches the control, which a reader meets
    /// alone.
    func testTheContentIsDeafAndOutOfAReadersWay() throws {
        let shown = Renders().settled(VStack { self.row("Account", Count()) }.node)
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        let root = try XCTUnwrap(slot.children.first)

        XCTAssertEqual(root.properties[.ignoresInput], .bool(true))
        XCTAssertEqual(root.properties[.accessibilityPresence], AccessibilityPresence.hiddenWithContents.memberValue)
    }

    /// AN EMPTY ACTION IS AN ACTION, NOT CONTENT: a button's first closure runs when it is chosen, whatever it
    /// holds - nothing, a call, an assignment - and stands no content; content is the closure written after it.
    func testAnEmptyActionIsAnActionNotContent() {
        var taps = 0
        let buttons = [Button("Save") {}, Button("Save") { taps += 1 }, Button("Save", policy: .ignoreWhileRunning) {}]
        for button in buttons {
            XCTAssertNotNil(button.node.events[ClickElementContract.clicked.token], "its click is heard")
            XCTAssertTrue(button.node.children.isEmpty, "no content stands")
        }
        let row = Button("Save") {} content: { Text("Save") }
        XCTAssertNotNil(row.node.events[ClickElementContract.clicked.token])
        XCTAssertEqual(row.node.children.map(\.type), [.controlContent])
        XCTAssertEqual(taps, 0)
    }

    /// A STATE'S WORDS SERVE THE CONTROL AND A TEXT IN ITS CONTENT ALIKE: one state carried to both, the text standing
    /// in the content as written words do, and a write to it makes no content again and sends no words - the host
    /// follows the state.
    func testAStatesWordsServeTheControlAndATextInItsContent() throws {
        let words = State(wrappedValue: "Account")
        let count = Count()
        let renders = Renders()
        let shown = renders.settled(VStack {
            Button(words.projectedValue, action: {}) { [count] in
                count.built += 1
                return Text(words.projectedValue)
            }
        }.node)
        let button = try XCTUnwrap(shown.subtree.first { $0.type == .button })
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        let text = try XCTUnwrap(slot.subtree.first { $0.type == .text }, "a text carried from a state is passive: it stands")
        let own = try XCTUnwrap(button.driven?.attachments[.text], "the button's words are the state's")
        XCTAssertEqual(text.driven?.attachments[.text]?.state, own.state, "one state, its two consumers")
        XCTAssertNil(text.properties["text"], "no words written beside the state's")

        Renderer.shared.clearInvalidation()
        words.wrappedValue = "Profile"
        let after = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(count.built, 1, "the content is not made again")
        XCTAssertTrue(after.subtree.allSatisfy { $0.properties["text"] == nil }, "the host follows the state: no words sent")
    }

    /// CONTENT COMING OR GOING MAKES THE CONTROL ANEW: a host stands another native control for one holding views.
    func testContentComingOrGoingMakesTheControlAnew() throws {
        let renders = Renders()
        renders.settled(VStack { Button("Save") {}.id("save") }.node)
        let gained = renders.render(VStack { Button("Save") {} content: { Text("Save") }.id("save") }.node)
        XCTAssertEqual(gained.subtree.first { $0.type == .button }?.replace, true, "content came")
        let lost = renders.render(VStack { Button("Save") {}.id("save") }.node)
        XCTAssertEqual(lost.subtree.first { $0.type == .button }?.replace, true, "content went")
    }

    /// A VIEW THAT TAKES INPUT ITSELF IS LEFT OUT OF THE CONTENT, alone and by name: a control, a view hearing a
    /// tap, a view of the application's that turns out to be a button; the rest of the content stands.
    func testAViewTakingInputIsLeftOutOfTheContentAlone() throws {
        let before = SaidOnce.shared.everySaid.count
        let shown = Renders().settled(VStack {
            Button("Account") {} content: {
                HStack {
                    Text("Account")
                    Toggle("Mute", isOn: false)
                    Text("Tap").onTapped {}
                    TappedBadge()
                    Text("Detail")
                }
            }
        }.node)
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })

        XCTAssertEqual(slot.subtree.filter { $0.type == .text }.map { $0.properties["text"] },
                       [.string("Account"), .string("Detail")], "the rest stands")
        XCTAssertNil(slot.subtree.first { $0.type == .toggle || $0.type == .button })
        XCTAssertFalse(said(since: before, "Toggle that takes input").isEmpty, "the toggle named")
        XCTAssertFalse(said(since: before, "Text that takes input").isEmpty, "the tapped words named")
        XCTAssertFalse(said(since: before, "Button that takes input").isEmpty, "the button a view made named")
    }

    /// A CONTROL'S CONTENT KEEPS AN INSET OF PASSIVE VIEWS AND A WORD ON ITS SCROLL EDGES: neither takes input; a
    /// control inside the inset is left out alone.
    func testAControlsContentKeepsAPassiveInset() throws {
        let before = SaidOnce.shared.everySaid.count
        let shown = Renders().settled(VStack {
            Button("Account") {} content: {
                Text("Account")
                    .safeAreaInset(edge: .top) {
                        HStack {
                            Text("New")
                            Slider(State(wrappedValue: 0.5).projectedValue)
                        }
                    }
                    .scrollEdge(.hard)
            }
        }.node)
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        XCTAssertNotNil(slot.subtree.first { $0.type == SafeAreaInsetContract.nodeType }, "the inset stands")
        XCTAssertEqual(slot.subtree.filter { $0.type == .text }.compactMap { $0.properties["text"] },
                       [.string("Account"), .string("New")], "both its words")
        XCTAssertNil(slot.subtree.first { $0.type == .slider }, "the control in it left out")
        XCTAssertTrue(said(since: before, "SafeAreaInset that takes input").isEmpty, "the inset takes none")
        XCTAssertTrue(said(since: before, "ScrollEdge that takes input").isEmpty, "nor the word")
    }

    // MARK: - A part in its control's state

    /// A PRESS DESCRIBES THE PART ALONE: the other button's part stands, no content is made again, and letting go
    /// gives the part its own look back.
    func testAPressDescribesThePartAlone() throws {
        let (a, b) = (Count(), Count())
        let renders = Renders()
        let first = renders.settled(VStack { self.row("A", a); self.row("B", b) }.node)
        let button = try XCTUnwrap(first.subtree.first { $0.type == .button })

        let down = changed(try fire(renders, button, .pressed))
        XCTAssertEqual(down.map(\.type), [.text], "the part alone")
        XCTAssertEqual(down.first?.properties["opacity"], .number(0.5))
        XCTAssertEqual([a.built, b.built], [1, 1], "no content made again")

        let up = changed(try fire(renders, button, .released))
        XCTAssertEqual(up.map(\.type), [.text])
        XCTAssertEqual(up.first?.clearedProperties, ["opacity"], "let go: the part's own look")
        XCTAssertEqual([a.built, b.built], [1, 1])
    }

    /// ROWS IN ANOTHER ORDER KEEP EACH PART UNDER ITS OWN CONTROL.
    func testRowsInAnotherOrderKeepEachPartUnderItsOwner() throws {
        let (a, b) = (Count(), Count())
        let renders = Renders()
        renders.settled(VStack { self.row("A", a); self.row("B", b) }.node)
        renders.settled(VStack { self.row("B", b); self.row("A", a) }.node)
        let standing = renders.renderFromScratch(VStack { self.row("B", b); self.row("A", a) }.node)
        let buttonA = try XCTUnwrap(standing.subtree.first { $0.type == .button && $0.properties["text"] == .string("A") })

        let after = try fire(renders, buttonA, .pressed)
        let owner = after.subtree.first { $0.type == .button && !self.changed($0).isEmpty }
        XCTAssertEqual(owner?.id, buttonA.id, "A's part answers A's press")
        XCTAssertEqual(changed(after).count, 1, "and B's stands")
    }

    /// A PART CARRIED WHOLE ANSWERS ITS OWNER: a view of its own is built again for the press it follows, and the
    /// content holding it is not.
    func testAPartOfItsOwnViewAnswersItsOwner() throws {
        let (content, part) = (Count(), Count())
        let renders = Renders()
        let first = renders.settled(VStack {
            Button("Account") {} content: { [content, part] in
                content.built += 1
                return HStack { Text("Account"); Chevron(builds: part) }
            }
        }.node)
        let button = try XCTUnwrap(first.subtree.first { $0.type == .button })
        XCTAssertEqual([content.built, part.built], [1, 1])

        let down = changed(try fire(renders, button, .pressed))
        XCTAssertEqual(down.first?.properties["opacity"], .number(0.5))
        XCTAssertEqual(content.built, 1, "the content is not made again")
    }

    /// A PART'S OWN STATE WINS A VALUE OVER ITS OWNER'S.
    func testAPartsOwnStateWinsOverItsOwners() throws {
        let renders = Renders()
        let first = renders.settled(VStack {
            Button("Account") {} content: {
                Text(">").isEnabled(false)
                    .controlState(.pressed, of: Button.self) { $0.opacity(0.5).textColor(.red) }
                    .controlState(.disabled) { $0.opacity(0.2) }
            }
        }.node)
        let button = try XCTUnwrap(first.subtree.first { $0.type == .button })
        XCTAssertEqual(first.subtree.first { $0.type == .text }?.properties["opacity"], .number(0.2))

        let part = try XCTUnwrap(changed(try fire(renders, button, .pressed)).first)
        XCTAssertNil(part.properties["opacity"], "its own state's value stands over its owner's")
        XCTAssertEqual(part.properties["textColor"], Color.red.memberValue, "its owner's where its own says none")
    }

    /// A DISABLED OWNER SHOWS ITS PART'S LOOK FOR IT, as a state turns it.
    func testADisabledOwnerShowsItsPartsLookForIt() throws {
        let enabled = State(wrappedValue: true)
        let renders = Renders()
        let first = renders.settled(VStack {
            Button("Account") {} content: {
                Text(">").controlState(.disabled, of: Button.self) { $0.opacity(0.3) }
            }
            .isEnabled(enabled.projectedValue)
        }.node)
        XCTAssertNil(first.subtree.first { $0.type == .text }?.properties["opacity"])

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        let off = changed(renders.revisit(changed: Renderer.shared.pendingChanges))
        XCTAssertEqual(off.first { $0.type == .text }?.properties["opacity"], .number(0.3))
    }

    /// A CONTROL A DRAG MAY TAKE SHOWS ITS PART'S LOOK WHILE DRAGGED: it hears the hand taking it for its parts, where
    /// a control no drag takes hears none of it.
    func testAControlADragTakesShowsItsPartsLookWhileDragged() throws {
        let renders = Renders()
        let first = renders.settled(VStack {
            Button("Carry") {} content: {
                Text(">").controlState(.dragging, of: Button.self) { $0.opacity(0.6) }
            }
            .interaction(.drag(.all))
            Button("Stay") {} content: { Text(">") }
        }.node)
        let buttons = first.subtree.filter { $0.type == .button }
        XCTAssertNil(buttons[1].events?[.heldChanged], "no drag takes it: nothing of one is heard")
        let held = try XCTUnwrap(buttons[0].events?[.heldChanged], "the hand taking it is heard")

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(held, with: [.bool(true)]))
        let dragged = changed(renders.revisit(changed: Renderer.shared.pendingChanges))
        XCTAssertEqual(dragged.first { $0.type == .text }?.properties["opacity"], .number(0.6))
    }

    /// A STYLE SAYS A PART'S LOOK IN ITS OWNER'S STATE, as the view does.
    func testAStyleSaysAPartsLookInItsOwnersState() throws {
        let sheet = StyleSheet { Style<Text>(.chevron).controlState(.pressed, of: Button.self) { $0.opacity(0.4) } }
        let renders = Renders()
        let first = renders.settled(VStack {
            Button("Account") {} content: { Text(">").style(.chevron) }
        }.node, styles: sheet)
        let button = try XCTUnwrap(first.subtree.first { $0.type == .button })

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(try XCTUnwrap(button.events?[.pressed])))
        let down = changed(renders.render(VStack {
            Button("Account") {} content: { Text(">").style(.chevron) }
        }.node, styles: sheet, changed: Renderer.shared.pendingChanges))
        XCTAssertEqual(down.first { $0.type == .text }?.properties["opacity"], .number(0.4))
    }

    // MARK: - A button holding a menu

    /// A BUTTON'S SLOTS STAND IN ONE ORDER, whatever order their modifiers were written in - its content, its menu,
    /// its context menu - so either writing is the same patch.
    func testAButtonsSlotsStandInOneOrderHoweverWritten() throws {
        let one = Button("Save") {} content: { Text("Save") }.id("save").menu { Button("Save as") {} }.contextMenu { Button("Copy") {} }
        let other = Button("Save") {} content: { Text("Save") }.id("save")
            .contextMenu { Button("Copy") {} }.menu { Button("Save as") {} }
        let order: [NodeType] = [.controlContent, .buttonMenu, .contextMenu]

        XCTAssertEqual(one.node.children.map(\.type), order)
        XCTAssertEqual(other.node.children.map(\.type), order)
        for button in [one, other] {
            let shown = Renders().settled(VStack { button }.node)
            let made = try XCTUnwrap(shown.subtree.first { $0.type == .button })
            XCTAssertEqual(made.subtree.map(\.type).filter(order.contains), order)
        }
    }

    /// A PART NAMING A CONTROL NO ONE HOLDS IT IN leaves the rule out, said once, and stands as it is.
    func testAPartNamingNoOwnerLeavesTheRuleOut() {
        let before = SaidOnce.shared.everySaid.count
        let shown = Renders().settled(VStack {
            Text(">").controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
        }.node)

        XCTAssertNil(shown.subtree.first { $0.type == .text }?.properties["opacity"])
        XCTAssertFalse(said(since: before, "no Button holds it").isEmpty)
    }
}
