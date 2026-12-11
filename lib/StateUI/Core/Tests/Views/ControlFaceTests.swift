// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A control hands its content its face - its words as a text - made of the words the control was given: written,
/// they are the same words; a state's, the text follows the state the control follows, and no content is made again.
/// Design: docs/design/views/controls.md#a-controls-face
@MainActor
final class ControlFaceTests: XCTestCase {
    private final class Count { var built = 0 }

    /// An author's own view holding the words it is handed.
    private struct Row: View {
        let words: Text
        var body: some View {
            HStack {
                words
                Spacer()
            }
        }
    }

    @ViewBuilder private static func row(_ face: ControlFace<Button>) -> some View {
        HStack {
            face.text
            Spacer()
        }
    }

    @ViewBuilder private static func words<Owner>(_ face: ControlFace<Owner>) -> some View {
        face.text
    }

    /// The text standing in the content of the control `patch` shows.
    private func text(in patch: HostPatch) throws -> HostPatch {
        let slot = try XCTUnwrap(patch.subtree.first { $0.type == .controlContent })
        return try XCTUnwrap(slot.subtree.first { $0.type == .text })
    }

    /// THE FACE'S TEXT IS THE CONTROL'S OWN WORDS - a button's, a link's and a toggle's - written once, where the
    /// control is made.
    func testTheFacesTextIsTheControlsOwnWords() throws {
        let on = State(wrappedValue: false)
        let pages: [(String, NodeType, Node)] = [
            ("Button", .button, VStack { Button("Account", action: {}) { face in face.text } }.node),
            ("Link", .button, VStack { Link("Account", address: "https://stateui.dev") { face in face.text } }.node),
            ("Toggle", .toggle, VStack { Toggle("Account", isOn: on.projectedValue) { face in face.text } }.node),
        ]
        for (name, type, page) in pages {
            let shown = Renders().settled(page)
            let control = try XCTUnwrap(shown.subtree.first { $0.type == type }, name)
            XCTAssertEqual(control.properties["text"], .string("Account"), "\(name): its name still")
            XCTAssertEqual(try text(in: shown).properties["text"], .string("Account"), "\(name): the same words in its content")
        }
    }

    /// A STATE'S WORDS SERVE THE CONTROL AND ITS FACE ALIKE: one state carried to both, no words written beside it,
    /// and a write to it describes nothing again - the content is made once.
    func testAStatesWordsServeTheControlAndItsFaceAlike() throws {
        let words = State(wrappedValue: "Account")
        let count = Count()
        let renders = Renders()
        let shown = renders.settled(VStack {
            Button(words.projectedValue, action: {}) { [count] face in
                count.built += 1
                return face.text
            }
        }.node)
        let button = try XCTUnwrap(shown.subtree.first { $0.type == .button })
        let handed = try text(in: shown)
        let own = try XCTUnwrap(button.driven?.attachments[.text], "the button's words are the state's")
        XCTAssertEqual(handed.driven?.attachments[.text]?.state, own.state, "one state, its two consumers")
        XCTAssertNil(handed.properties["text"], "no words written beside the state's")

        Renderer.shared.clearInvalidation()
        words.wrappedValue = "Profile"
        let after = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(count.built, 1, "the content is not made again")
        XCTAssertTrue(after.subtree.allSatisfy { $0.properties["text"] == nil }, "the host follows the state: no words sent")
    }

    /// THE FACE TAKES THE WORDS' STATE AMONG A CONTROL'S STATES: a link's words and never its address, a toggle's
    /// words and never its value - each a binding the control is given beside the words'.
    func testTheFaceTakesTheWordsStateAmongAControlsStates() throws {
        let (words, address) = (State(wrappedValue: "Docs"), State(wrappedValue: "https://stateui.dev"))
        let link = Renders().settled(VStack {
            Link(words.projectedValue, address: address.projectedValue) { face in face.text }
        }.node)
        let linked = try XCTUnwrap(link.subtree.first { $0.type == .button })
        let said = try XCTUnwrap(linked.driven?.attachments[.text]?.state)
        let opened = try XCTUnwrap(linked.driven?.attachments[ButtonContract.address.token]?.state)
        XCTAssertNotEqual(said, opened, "two states, one for the words and one for the address")
        XCTAssertEqual(try text(in: link).driven?.attachments[.text]?.state, said, "the words' state, not the address's")

        let written = Renders().settled(VStack {
            Link(words.projectedValue, address: "https://stateui.dev") { face in face.text }
        }.node)
        XCTAssertEqual(try text(in: written).driven?.attachments[.text]?.state,
                       written.subtree.first { $0.type == .button }?.driven?.attachments[.text]?.state)

        let (label, on) = (State(wrappedValue: "Wi-Fi"), State(wrappedValue: true))
        for page in [
            VStack { Toggle(label.projectedValue, isOn: on.projectedValue) { face in face.text } }.node,
            VStack { Toggle(label.projectedValue, isOn: true) { face in face.text } }.node,
        ] {
            let shown = Renders().settled(page)
            let toggle = try XCTUnwrap(shown.subtree.first { $0.type == .toggle })
            let named = try XCTUnwrap(toggle.driven?.attachments[.text]?.state)
            XCTAssertEqual(try text(in: shown).driven?.attachments[.text]?.state, named, "the words' state, not the value's")
        }
    }

    /// THE FACE'S TEXT IS THE WORDS GIVEN, AND WEARS NOTHING OF THE CONTROL: the control's own color and case stay
    /// its words', and a name said over them for assistive technology changes the name alone.
    func testTheFacesTextWearsNothingOfItsControl() throws {
        let shown = Renders().settled(VStack {
            Button("Account", action: {}) { face in face.text }
                .textColor(.red)
                .textCase(.uppercase)
                .accessibilityLabel("Profile")
        }.node)
        let handed = try text(in: shown)
        XCTAssertEqual(handed.properties["text"], .string("Account"), "the words as given")
        XCTAssertNil(handed.properties["textColor"], "none of the control's color")
        XCTAssertNil(handed.properties["textCase"], "none of its case")
        XCTAssertNil(handed.properties["accessibilityLabel"])
        XCTAssertEqual(shown.subtree.first { $0.type == .button }?.properties["accessibilityLabel"], .string("Profile"))
    }

    /// ANOTHER STATE IN ITS PLACE IS BOTH CONSUMERS' STATE: the control given another state's words hands that state
    /// to its content too.
    func testAnotherStateInItsPlaceIsBothConsumersState() throws {
        let (first, second) = (State(wrappedValue: "Account"), State(wrappedValue: "Team"))
        let renders = Renders()
        func page(_ words: State<String>) -> Node {
            VStack { Button(words.projectedValue, action: {}) { face in face.text }.id("row") }.node
        }
        let before = renders.settled(page(first))
        let was = try XCTUnwrap(text(in: before).driven?.attachments[.text]?.state)

        let after = renders.settled(page(second))
        let button = try XCTUnwrap(after.subtree.first { $0.type == .button }?.driven?.attachments[.text]?.state)
        let handed = try XCTUnwrap(after.subtree.first { $0.type == .text }?.driven?.attachments[.text]?.state)
        XCTAssertEqual(handed, button, "both follow the state given now")
        XCTAssertNotEqual(handed, was)
    }

    /// WORDS HANDED ON TO AN AUTHOR'S VIEW ARE THE WORDS OF NOW: a composed view holding the face's text shows the
    /// words the control is given next - written anew, or another state's - never the ones it was first made with.
    func testWordsHandedOnToAnAuthorsViewAreTheWordsOfNow() throws {
        let renders = Renders()
        func page(_ words: String) -> Node {
            VStack { Button(words, action: {}) { face in Row(words: face.text) }.id("row") }.node
        }
        XCTAssertEqual(try text(in: renders.settled(page("Account"))).properties["text"], .string("Account"))
        let next = renders.settled(page("Profile"))
        XCTAssertEqual(next.subtree.first { $0.type == .text }?.properties["text"], .string("Profile"),
                       "the view carried in the content shows the new words")

        let (first, second) = (State(wrappedValue: "Account"), State(wrappedValue: "Team"))
        let bound = Renders()
        func carried(_ words: State<String>) -> Node {
            VStack { Button(words.projectedValue, action: {}) { face in Row(words: face.text) }.id("row") }.node
        }
        let was = try XCTUnwrap(text(in: bound.settled(carried(first))).driven?.attachments[.text]?.state)
        let after = bound.settled(carried(second))
        let button = try XCTUnwrap(after.subtree.first { $0.type == .button }?.driven?.attachments[.text]?.state)
        let handed = try XCTUnwrap(after.subtree.first { $0.type == .text }?.driven?.attachments[.text]?.state,
                                   "the view carried in the content is given the new state")
        XCTAssertEqual(handed, button)
        XCTAssertNotEqual(handed, was)
    }

    /// A CONTENT WRITTEN ONCE IS TAKEN BY NAME in every form of a button - plain, with a policy, through a gate -
    /// and one written for any owner by a link and a toggle too.
    func testAContentByNameStandsInEveryForm() {
        let (gate, on) = (Gate(.ignoreWhileRunning), State(wrappedValue: false))
        let buttons: [Button] = [
            Button("Row", action: {}, content: Self.row),
            Button("Row", policy: .ignoreWhileRunning, action: {}, content: Self.row),
            Button("Row", gate: gate, action: {}, content: Self.row),
            Button("Row", action: {}, content: Self.words),
        ]
        for button in buttons {
            XCTAssertEqual(button.node.children.map(\.type), [.controlContent])
            XCTAssertNotNil(button.node.events[ClickElementContract.clicked.token], "its action its own")
        }
        XCTAssertEqual(Link("Row", address: "https://stateui.dev", content: Self.words).node.children.map(\.type), [.controlContent])
        XCTAssertEqual(Toggle("Row", isOn: on.projectedValue, content: Self.words).node.children.map(\.type), [.controlContent])
    }
}
