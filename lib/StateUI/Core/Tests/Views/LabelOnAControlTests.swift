// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A button, a toggle and a link say what their label does: its words, their look and its picture become the control's own
/// members, with no view made for the label, and each context takes of them what it shows.
/// Design: docs/design/views/builders.md#a-label-read-by-what-shows-it
@MainActor
final class LabelOnAControlTests: XCTestCase {
    private let (text, icon, offIcon) = (
        TextElementContract.text.token, IconElementContract.icon.token, ToggleElementContract.offIcon.token)
    private let (side, size, gap) = (
        IconPlacementElementContract.iconSide.token, IconPlacementElementContract.iconSize.token,
        IconPlacementElementContract.iconSpacing.token)

    private final class Count { var times = 0 }

    /// Every control given a label, as each initializer writes it - with content and without - and whether it has any.
    private func controls(_ label: () -> Label, content: Count? = nil) -> [(String, Node, Bool)] {
        let (on, address) = (State(wrappedValue: true), State(wrappedValue: "https://stateui.dev"))
        @MainActor func card() -> Text { content?.times += 1; return Text("Card") }
        return [
            ("a button", Button(action: {}, label: label).node, false),
            ("a button that awaits", Button(policy: .ignoreWhileRunning, action: {}, label: label).node, false),
            ("a button of content", Button(action: {}, label: label) { card() }.node, true),
            ("a button of content that awaits",
             Button(policy: .ignoreWhileRunning, action: {}, label: label) { card() }.node, true),
            ("a toggle", Toggle(isOn: true, label: label).node, false),
            ("a toggle of a state", Toggle(isOn: on.projectedValue, label: label).node, false),
            ("a toggle of content", Toggle(isOn: true, label: label) { card() }.node, true),
            ("a toggle of a state and content", Toggle(isOn: on.projectedValue, label: label) { card() }.node, true),
            ("a link", Link(address: "https://stateui.dev", label: label).node, false),
            ("a link of a state", Link(address: address.projectedValue, label: label).node, false),
            ("a link of content", Link(address: "https://stateui.dev", label: label) { card() }.node, true),
            ("a link of a state and content", Link(address: address.projectedValue, label: label) { card() }.node, true),
        ]
    }

    /// EVERY CONTROL TAKES ITS LABEL'S WORDS, LOOK AND PICTURE as its own members, said once and with no view of the label
    /// among its children.
    func testEveryControlTakesWhatItsLabelSays() {
        let count = Count()
        let made = controls {
            count.times += 1
            return Label("Save", icon: .save).iconSide(.top).iconSize(24).iconSpacing(8)
                .textColor(.red).font(.size(15).weight(.bold))
        }
        XCTAssertEqual(made.count, 12)
        XCTAssertEqual(count.times, 12, "each label asked for once")
        for (name, node, holdsContent) in made {
            XCTAssertEqual(node.properties[text], .string("Save"), name)
            XCTAssertEqual(node.properties[icon], ImageSource.save.memberValue, name)
            XCTAssertEqual(node.properties[side], IconSide.top.memberValue, name)
            XCTAssertEqual(node.properties[size], .number(24), name)
            XCTAssertEqual(node.properties[gap], .number(8), name)
            XCTAssertEqual(node.properties[TextColorElementContract.textColor.token], Color.red.memberValue, name)
            XCTAssertEqual(node.properties[FontElementContract.fontSize.token], .number(15), name)
            XCTAssertEqual(node.properties[FontElementContract.fontWeight.token], FontWeight.bold.memberValue, name)
            XCTAssertEqual(node.children.map(\.type), holdsContent ? [ControlContentContract.nodeType] : [], name)
        }
    }

    /// What a label leaves unsaid is unsaid of the control, so a style may say it: no number of the label's own among views
    /// goes with it.
    func testWhatALabelLeavesUnsaidIsUnsaidOfTheControl() {
        for (name, node, _) in controls({ Label("Save", icon: .save) }) {
            for key in [side, size, gap, TextColorElementContract.textColor.token, FontElementContract.fontSize.token] {
                XCTAssertNil(node.properties[key], "\(name): \(key.name)")
            }
        }
    }

    /// A LABEL'S STATES ARE CARRIED AS THE CONTROL'S OWN: the host is handed each, and the body that wrote the label reads
    /// none of them.
    func testALabelsStatesAreCarriedAsTheControlsOwn() {
        let (words, where_, square, room) = (
            State(wrappedValue: "Save"), State(wrappedValue: IconSide.end), State(wrappedValue: 20.0), State(wrappedValue: 4.0))
        let color = State(wrappedValue: Color.red)
        let renders = reading {
            for (name, node, _) in self.controls({
                Label(words.projectedValue, icon: .save).iconSide(where_.projectedValue).iconSize(square.projectedValue)
                    .iconSpacing(room.projectedValue).textColor(color.projectedValue)
            }) {
                for key in [self.text, self.side, self.size, self.gap, TextColorElementContract.textColor.token] {
                    XCTAssertNotNil(node.driven[key], "\(name): \(key.name)")
                    XCTAssertNil(node.properties[key], "\(name): \(key.name)")
                }
            }
        }
        Renderer.shared.clearInvalidation()
        (words.wrappedValue, where_.wrappedValue, square.wrappedValue) = ("Keep", .top, 30)
        XCTAssertFalse(Renderer.shared.needsRender, "nobody built is a reader")
        _ = renders
    }

    /// What is written on the control after its label stands over what the label says.
    func testWhatIsWrittenOnTheControlStandsOverItsLabel() {
        let color = State(wrappedValue: Color.green)
        let button = Button(action: {}) { Label("Save", icon: .save).textColor(.blue).font(.size(10)) }
        let written = button.textColor(.red).font(.size(20)).node
        XCTAssertEqual(written.properties[TextColorElementContract.textColor.token], Color.red.memberValue)
        XCTAssertEqual(written.properties[FontElementContract.fontSize.token], .number(20))
        let stated = Button(action: {}) { Label("Save", icon: .save).textColor(color.projectedValue) }.textColor(.red).node
        XCTAssertNil(stated.driven[TextColorElementContract.textColor.token])
        XCTAssertEqual(stated.properties[TextColorElementContract.textColor.token], Color.red.memberValue)
    }

    /// What is written on the whole label - its room, a gesture, who it is, its life - is the control's to say, and is left out
    /// by name.
    func testWhatIsWrittenOnTheWholeLabelIsLeftOutByName() {
        let node = Button(action: {}) {
            Label("Save", icon: .save).padding(4).background(Color.yellow).opacity(0.5).id("save").onCreated {}.isVisible(false)
        }.node
        let names = ["background", "id", "isVisible", "onCreated", "opacity", "padding"]
        XCTAssertTrue(hasComplained(Label.leftOutOfAControl(names, of: "Button")))
        XCTAssertNil(node.identity)
        XCTAssertNil(node.properties[PaddingElementContract.padding.token])
        XCTAssertTrue(node.created.isEmpty)

        _ = Toggle(isOn: true) { Label("Save", icon: .save).padding(4) }
        XCTAssertTrue(hasComplained(Label.leftOutOfAControl(["padding"], of: "Toggle")))
        _ = Link(address: "a:b") { Label("Save", icon: .save).padding(4) }
        XCTAssertTrue(hasComplained(Label.leftOutOfAControl(["padding"], of: "Link")))
    }

    /// NO PICTURE SAID IS NO PICTURE: a label's `nil` keeps its styles from giving the control one, which words alone let them;
    /// the host is told of none, and one that comes and goes is told each time, the control the same.
    func testALabelsNoPictureStandsOverItsStyles() throws {
        let sheet = StyleSheet {
            Style<Button>().icon(.star).iconSize(18).iconSide(.end)
            Style<Link>().icon(.link)
        }
        func shown(_ view: some View, _ renders: Renders = Renders(), wearing sheet: StyleSheet) throws -> HostPatch? {
            renders.settled(VStack { view }.node, styles: sheet).subtree.first { $0.type == .button }
        }
        XCTAssertEqual(try shown(Button("Go") {}, wearing: sheet)?.properties[icon], ImageSource.star.memberValue)
        XCTAssertNil(try shown(Button(action: {}) { Label("Go", icon: nil) }, wearing: sheet)?.properties[icon])
        XCTAssertNil(try shown(Link(address: "a:b") { Label("Go", icon: nil) }, wearing: sheet)?.properties[icon])
        let own = try shown(Button(action: {}) { Label("Go", icon: .save).iconSide(.automatic) }, wearing: sheet)
        XCTAssertEqual(own?.properties[icon], ImageSource.save.memberValue)
        XCTAssertEqual(own?.properties[size], .number(18), "the style's, where the label says none")
        XCTAssertEqual(own?.properties[side], IconSide.automatic.memberValue, "said, so not the style's")

        let renders = Renders()
        let go = { (picture: ImageSource?) in Button(action: {}) { Label("Go", icon: picture) } }
        let id = try shown(go(.save), renders, wearing: sheet)?.id
        let gone = try shown(go(nil), renders, wearing: sheet)
        XCTAssertEqual(gone?.id, id)
        XCTAssertEqual(gone?.clearedProperties, [icon])
        XCTAssertNil(try shown(go(nil), renders, wearing: StyleSheet { Style<Button>().icon(.info).iconSize(18).iconSide(.end) }),
                     "another style's picture is nothing to it")
        XCTAssertEqual(try shown(go(.share), renders, wearing: sheet)?.properties[icon], ImageSource.share.memberValue)
        XCTAssertEqual(try shown(Button("Go") {}, renders, wearing: sheet)?.properties[icon], ImageSource.star.memberValue)
    }

    /// A menu and a bar take a control's label and never make its content, nor as its states move.
    func testAMenuAndABarTakeTheLabelAndNeverMakeTheContent() throws {
        let (content, words) = (Count(), State(wrappedValue: "Account"))
        let renders = Renders()
        let item = Button(action: {}) { Label(words.projectedValue, icon: .person) } content: {
            content.times += 1
            return Text("Card")
        }
        let toggle = Toggle(isOn: true) { Label("Mail", icon: .mail) } content: { () -> Text in
            content.times += 1
            return Text("Card")
        }
        let link = Link(address: "a:b") { Label("Docs", icon: .link) } content: { () -> Text in
            content.times += 1
            return Text("Card")
        }
        let patch = renders.render(VStack {
            Text("Page")
                .toolbar { item.placement(at: .overflow); toggle; link }
                .contextMenu { item; toggle; link }
        }.node)
        let shown = patch.subtree.filter { $0.properties[icon] != nil }.map { ($0.type, $0.properties[text], $0.properties[icon]) }
        let expected: [(NodeType, String, ImageSource)] = [
            (.toolbarButton, "Account", .person), (.toolbarToggle, "Mail", .mail), (.toolbarButton, "Docs", .link),
            (.menuItem, "Account", .person), (.menuToggle, "Mail", .mail), (.menuItem, "Docs", .link),
        ]
        for (type, said, picture) in expected {
            XCTAssertTrue(shown.contains { $0 == type && $1 == .string(said) && $2 == picture.memberValue }, "\(type) \(said)")
        }
        XCTAssertEqual(shown.count, expected.count)

        Renderer.shared.clearInvalidation()
        words.wrappedValue = "My account"
        let again = renders.revisit(changed: Renderer.shared.pendingChanges).subtree.compactMap { $0.properties[text] }
        XCTAssertEqual(again, [.string("My account"), .string("My account")], "in both places")
        XCTAssertEqual(content.times, 0, "content is a page's")
    }

    /// A toggle's label shows in both states but where `.offIcon` says a picture for off, which a menu and a bar take too; said
    /// with no picture of the label's to stand for, it is told.
    func testATogglesOffPictureStandsForItsLabels() throws {
        let lock = { (picture: ImageSource?) in Toggle(isOn: true) { Label("Lock", icon: picture) } }
        XCTAssertNil(lock(.lock).node.properties[offIcon])
        let both = lock(.lock).offIcon(.unlock)
        XCTAssertFalse(hasComplained(ToggleElementContract.offIconAlone))
        for node in [both.node, both.entry(on: Node(contract: MenuToggleContract.self)).made,
                     both.entry(on: Node(contract: ToolbarToggleContract.self)).made] {
            XCTAssertEqual(node.properties[icon], ImageSource.lock.memberValue)
            XCTAssertEqual(node.properties[offIcon], ImageSource.unlock.memberValue)
        }
        XCTAssertEqual(lock(.lock).placement(at: .end).offIcon(.unlock).node.properties[offIcon], ImageSource.unlock.memberValue)

        // A file with no name is no picture either, as every host draws none.
        _ = lock("").offIcon(.unlock)
        XCTAssertTrue(hasComplained(ToggleElementContract.offIconAlone))
    }

    /// The picture for off changes and goes in place: the toggle stands, and the host is told of each.
    func testTheOffPictureChangesAndGoesInPlace() throws {
        let renders = Renders()
        func show(_ picture: ImageSource?) throws -> HostPatch {
            let base = Toggle(isOn: false) { Label("Lock", icon: .lock) }.kind(.button).id("lock")
            let toggle = picture.map { base.offIcon($0) } ?? base
            return try XCTUnwrap(renders.render(VStack { toggle }.node).subtree.first { $0.id == .named("lock") })
        }
        let first = try show(.unlock)
        let changed = try show(.play)
        XCTAssertEqual(changed.id, first.id)
        XCTAssertFalse(changed.replace)
        XCTAssertEqual(changed.properties[offIcon], ImageSource.play.memberValue)
        let removed = try show(nil)
        XCTAssertFalse(removed.replace)
        XCTAssertEqual(removed.clearedProperties, [offIcon], "the old picture for off, and nothing else")
    }

    /// Each control takes every side as it is said, square and gap with it, whichever way the page is read: the side is the
    /// reading's, and the host turns it.
    func testEachControlTakesEverySideWhicheverWayItIsRead() {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            for value in IconSide.allCases {
                let label = Label("Save", icon: .save).iconSide(value).iconSize(24).iconSpacing(7)
                let nodes = [
                    Button(action: {}) { label }.layoutDirection(direction).node,
                    Toggle(isOn: true) { label }.kind(.button).layoutDirection(direction).node,
                    Link(address: "a:b") { label }.layoutDirection(direction).node,
                ]
                for node in nodes {
                    XCTAssertEqual(node.properties[side], value.memberValue, "\(node.type.name) \(value)")
                    XCTAssertEqual(node.properties[size], .number(24))
                    XCTAssertEqual(node.properties[gap], .number(7))
                }
            }
        }
    }

    /// A style gives each kind its geometry, and a button and a link their picture; a state's picture stands over a label's
    /// none while the state lasts, and goes with it.
    func testStylesAndStatesGiveAPictureAndItsPlace() throws {
        let sheet = StyleSheet {
            Style<Button>().icon(.star).iconSize(20).iconSpacing(6)
                .controlState(.disabled) { $0.icon(.info).iconSize(32) }
            Style<Link>().icon(.link).iconSize(16).iconSpacing(4)
            Style<Toggle>().iconSize(18).iconSpacing(3)
        }
        let renders = Renders()
        func show(_ enabled: Bool) -> [HostPatch] {
            renders.settled(VStack {
                Button(action: {}) { Label("Save", icon: nil) }.isEnabled(enabled).id("b")
                Link("Docs", address: "a:b").id("l")
                Toggle(isOn: false) { Label("Lock", icon: .lock) }.kind(.button).id("t")
            }.node, styles: sheet).subtree
        }
        let first = show(true)
        for (id, square, space) in [("b", 20.0, 6.0), ("l", 16, 4), ("t", 18, 3)] {
            let item = try XCTUnwrap(first.first { $0.id == .named(id) }, id)
            XCTAssertEqual(item.properties[size], .number(square), id)
            XCTAssertEqual(item.properties[gap], .number(space), id)
        }
        XCTAssertNil(first.first { $0.id == .named("b") }?.properties[icon])
        XCTAssertEqual(first.first { $0.id == .named("l") }?.properties[icon], ImageSource.link.memberValue)
        let disabled = try XCTUnwrap(show(false).first { $0.id == .named("b") })
        XCTAssertEqual(disabled.properties[icon], ImageSource.info.memberValue)
        XCTAssertEqual(disabled.properties[size], .number(32))
        let restored = try XCTUnwrap(show(true).first { $0.id == .named("b") })
        XCTAssertTrue(restored.clearedProperties.contains(icon), "the state's picture goes, and no style's comes")
        XCTAssertEqual(restored.properties[size], .number(20))
    }

    /// Whatever is written on a label that is no view of its own is named, a handle, an environment and being shown too.
    func testEverythingWrittenOnTheWholeLabelIsNamed() {
        final class Model {}
        let label = Label("Save", icon: .save).control(Control<Label>()).environment(Model()).isVisible(true)
        XCTAssertEqual(label.writtenOnTheWhole, ["control", "environment", "isVisible"])
        _ = Button(action: {}) { label }
        XCTAssertTrue(hasComplained(Label.leftOutOfAControl(["control", "environment", "isVisible"], of: "Button")))
        XCTAssertEqual(Label("Save", icon: .save).font(.size(20)).iconSide(.top).writtenOnTheWhole, [], "its look is the control's")
    }

    /// ONE CONTROL WRITTEN ONCE STANDS IN ALL THREE PLACES with nothing said: where its picture stands and how large is a page's
    /// look, and a menu and a bar stand a picture their own way.
    func testAPicturesPlaceIsNoWordOfAMenuOrABar() {
        let (at, square) = (State(wrappedValue: IconSide.top), State(wrappedValue: 24.0))
        let before = SaidOnce.shared.everySaid.count
        for label in [Label("Keep it", icon: .save).iconSide(.top).iconSize(24).iconSpacing(9),
                      Label("Keep it", icon: .save).iconSide(at.projectedValue).iconSize(square.projectedValue)] {
            let button = Button(action: {}) { label }
            let toggle = Toggle(isOn: true) { label }
            let link = Link(address: "a:b") { label }
            _ = Renders().render(VStack {
                button; toggle; link
                Text("Page").toolbar { button; toggle; link }.contextMenu { button; toggle; link }
            }.node)
        }
        XCTAssertEqual(SaidOnce.shared.everySaid.count, before)
    }

    /// Words, a label and content in turn are one button: who it is stands, and what each leaves unsaid is let go.
    func testWordsALabelAndContentInTurnAreOneButton() throws {
        let renders = Renders()
        func button(_ view: Button) throws -> HostPatch {
            try XCTUnwrap(renders.render(VStack { view }.node).subtree.first { $0.type == .button })
        }
        let first = try button(Button("Save") {})
        let labeled = try button(Button(action: {}) { Label("Save", icon: .save).iconSize(20) })
        XCTAssertEqual(labeled.id, first.id)
        XCTAssertFalse(labeled.replace)
        XCTAssertNil(labeled.properties[text], "the same words")
        let bare = try button(Button("Save") {})
        XCTAssertEqual(Set(bare.clearedProperties), [icon, size])
        XCTAssertFalse(bare.replace)
    }
}
