// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The graph and the patch are DETERMINISTIC, and this is where that is proven.
//
// The claim is exact: the same application, described through the same
// sequence of state changes, produces the same patches - every run, every
// process, every machine. Not "usually the same": the same identities, handler
// ids, state numbers and orders, so a patch can be asserted on at all and two
// renders can be diffed against each other.
//
// Two things could break it, and there is a test here for each:
//
//   1. ORDER FROM A HASH. Swift seeds Dictionary and Set hashing per PROCESS,
//      so anything that reached a patch by iterating one - a handler id, a
//      child's place - would come out differently on the next run. The differ
//      hands out handler ids in name order; what proves it is
//      `testTheOrderAnAuthorWroteReachesNoHost`, which writes one tree twice
//      with its properties and handlers inserted in opposite orders.
//   2. ORDER FROM AN ADDRESS. `ObjectIdentifier` is a POINTER, and a sort or a
//      walk over one would be stable within a run and different in the next.
//      Two identical sessions in ONE process allocate different objects, so
//      `testASessionDescribedTwiceIsTheSamePatches` is what catches that. It
//      catches more than it was written for: Swift salts each Dictionary's hash
//      table with its own STORAGE ADDRESS, so two dictionaries holding the same
//      pairs, filled the same way, in one process, still iterate differently.

import XCTest
@_spi(Host) @testable import StateUI

/// An application's tabs, and its routes: the two typed vocabularies the page
/// primitives are steered by.
private enum Tab: Hashable { case home, settings }

private enum Route: Hashable { case detail(String) }

/// A view that READS state, so a session can take the clean walk - the render
/// that builds only what read what changed - and have something to build.
private struct Counter: View {
    @Binding var count: Int

    var body: some View { Text("Count: \(count)").fontSize(20) }
}

/// The stack's root. Every page's view names its page, in the message that
/// brings it - so the session's messages carry every title a host reads.
private struct HomePage: View {
    /// Lent rather than read here: what reads it is `Counter`, one level down,
    /// which is what makes the clean walk's answer interesting.
    let count: Binding<Int>

    var body: some View {
        VStack {
            Counter(count: count)
            Button("Open").onClicked {}
            Text("themed").textColor(Color(light: .black, dark: .white))
        }
        .spacing(12)
        .pageTitle("Home")
        .pageIcon(ImageSource("home.png"))
    }
}

private struct DetailPage: View {
    let name: String

    var body: some View { Text(name).pageTitle(name) }
}

private struct SettingsPage: View {
    var body: some View {
        VStack {
            Text("Settings").fontWeight(.bold)
            Toggle(true).kind(.switch).onToggled { _ in }
        }
        .pageTitle("Settings")
        .pageIcon(ImageSource("settings.png"))
    }
}

/// The main page of the deterministic session: tabs over a stack, which is the
/// widest tree one screenful of it can hold.
private struct MainPage: View {
    let tab: Binding<Tab>
    let path: Binding<[Route]>
    let count: Binding<Int>

    var body: some View {
        TabView([Tab.home, .settings]) { which in
            switch which {
            case .home:
                NavigationStack(path) {
                    HomePage(count: count)
                } destination: { route in
                    switch route {
                    case .detail(let name): DetailPage(name: name)
                    }
                }
                .pageTitle("Home")
                .barBackground(Color(hex: 0x512BD4))
                .barForegroundColor(.white)

            case .settings:
                SettingsPage()
            }
        }
        .selection(tab.projectedValue)
    }
}

/// One render of the deterministic session: its name and the patch.
struct SessionMessage {
    let name: String
    let patch: HostPatch
}

@MainActor
final class DeterminismTests: XCTestCase {
    // MARK: - One session, twice

    /// A whole session's worth of renders, from a fresh differ - the same six
    /// steps an application takes: it opens, it pushes, it changes tab, it
    /// pops, it rebuilds what read a changed state, and the host loses track.
    ///
    /// Everything it needs is built INSIDE, so two calls share nothing: two
    /// differs, two sets of state boxes, and two sets of objects at different
    /// addresses.
    static func session() -> [SessionMessage] {
        // The invalidation bookkeeping is the RENDERER's, and a session that
        // takes a clean walk reads it - so it starts from a known state,
        // whatever ran before. A leak between the two runs would show up as
        // two different patches, which is the failure this test is for.
        Renderer.shared.clearInvalidation()

        let differ = Differ()
        var rendered: RenderedNode?
        var messages: [SessionMessage] = []

        let tab = State<Tab>(.home)
        let path = State<[Route]>([])
        let count = State<Int>(0)
        let session = WindowSession()

        let styles = StyleSheet {
            Style<Text>().fontSize(14).textColor(Color(light: .black, dark: .white))
            Style<Button>().background(Color(hex: 0x512BD4)).textColor(.white)
        }

        // The APPLICATION over its scene and the scene over its window, which is
        // what a render is rooted in - one scene of one window here, the way
        // most applications have one.
        func tree() -> Node {
            var launched = window()
            launched.id = StructuralKey.window(kind: nil, serial: 1)

            var scene = Node(type: .scene, children: [launched])
            scene.id = StructuralKey.scene("1")

            return Node(type: .application, children: [scene])
        }

        func window() -> Node {
            Node.window(
                MainPage(tab: tab.projectedValue, path: path.projectedValue, count: count.projectedValue),
                session: session)
        }

        func render(_ name: String, complete: Bool = false) {
            // The walk, then the handlers it found and what they wrote, in one
            // patch - which is how every page's title, written as the page
            // comes into the tree, reaches the host with the page. See
            // `Differ.settling`.
            let result = differ.settling(differ.reconcile(
                rendered, with: tree(), styles: styles, describeAll: complete,
                // THE CHANGES GO WITH THE RENDER, as the renderer passes them on
                // every path: a composed view is carried where nothing it read
                // moved, so a write the walk was never told about would leave the
                // view standing. Taken and cleared, the way the renderer does -
                // the settling passes take them.
                changed: Renderer.shared.pendingChanges))
            rendered = result.node
            messages.append(SessionMessage(name: name, patch: result.patch))
        }

        render("1-opens")

        path.wrappedValue = [.detail("one")]
        render("2-pushes")

        tab.wrappedValue = .settings
        render("3-changes-tab")

        path.wrappedValue = []
        render("4-pops")

        // The CLEAN WALK: nothing is written afresh, and only the views whose
        // recorded reads intersect what changed are built again. It is the path
        // most able to be non-deterministic - it walks what a subtree PROVIDED,
        // what it SAW and what it READ, all of them keyed by object identity -
        // so a session that never took it would be proving the easy half.
        count.wrappedValue += 1

        let walked = differ.revisit(rendered!, changed: Renderer.shared.pendingChanges)
        rendered = walked.node
        messages.append(SessionMessage(name: "5-revisits", patch: walked.patch))

        // The host lost track: everything again, against the same identities.
        render("6-resync", complete: true)

        return messages
    }

    /// The claim, at its plainest: run the same session twice and the patches
    /// are the same.
    ///
    /// The two runs are in ONE process, and their objects are at different
    /// addresses, so anything that ordered by `ObjectIdentifier` - a pointer -
    /// gives two different patches here.
    func testASessionDescribedTwiceIsTheSamePatches() {
        let first = Self.session()
        let second = Self.session()

        XCTAssertEqual(first.map(\.name), second.map(\.name))
        XCTAssertTrue(
            Set(first[0].patch.subtree.map(\.type)).isSuperset(of: [.window, .tabView, .navigationStack, .page]),
            "the session opens on its widest tree - a window, tabs over a stack, a page - or proves nothing")

        for (one, two) in zip(first, second) {
            XCTAssertEqual(
                PatchDump.text(one.patch), PatchDump.text(two.patch),
                """
                The patch '\(one.name)' came out differently the second time \
                the same session was described.

                Something in the render read an order nothing fixes - a \
                Dictionary or Set iterated instead of sorted, or a sort by \
                ObjectIdentifier, which is a pointer. Whatever it is, it makes \
                every assertion on a patch's order a coin toss.
                """)
        }
    }

    /// And the order the AUTHOR happened to write properties and handlers in
    /// reaches no host either.
    ///
    /// Two dictionaries holding the same pairs iterate in different orders when
    /// they were filled in different orders - Swift's Dictionary has no order
    /// to promise. So this is the same node twice, filled forwards and
    /// backwards, and the patches have to match: it is what says the differ
    /// numbers the handlers in name order rather than being lucky.
    func testTheOrderAnAuthorWroteReachesNoHost() {
        let properties: [(PropertyKey, MemberValue)] = [
            (.text, .string("hello")),
            (.fontSize, .number(20)),
            (.textColor, Color(hex: 0x512BD4).memberValue),
            (.background, Color.white.memberValue),
            (.opacity, .number(0.5)),
            (.margin, .numbers([1, 2, 3, 4])),
            (.padding, .numbers([4, 3, 2, 1])),
            ("VisualElement.width", .number(120)),
            ("VisualElement.height", .number(44)),
            (.isVisible, .bool(true)),
            (.rotation, .number(15)),
            (.zIndex, .number(2)),
        ]

        let events: [EventKey] = [
            .tapped, .isFocusedChanged, .clicked, .pointerEntered, .layoutFrameChanged,
        ]

        // A button wears every one of them: a member its contract does not wear would be left out unordered.
        func written(_ order: [(PropertyKey, MemberValue)], _ handlers: [EventKey]) -> String {
            var node = Node(type: .button)

            for (key, value) in order {
                node.properties[key] = value
            }

            for event in handlers {
                node.addHandler(event) {}
            }

            return PatchDump.text(Differ().reconcile(nil, with: node).patch)
        }

        XCTAssertEqual(
            written(properties, events),
            written(properties.reversed(), events.reversed()),
            """
            One node, written twice with its properties and handlers inserted \
            in opposite orders, came out as two different patches.

            A Dictionary's iteration order depends on how it was FILLED and on \
            this process's hash seed. Anything that numbers from one without \
            sorting it makes the patch depend on both.
            """)
    }

    /// The properties an element stops describing come in NAME ORDER - the
    /// one list of names a patch carries rather than a map, and one a host
    /// reads as it stands.
    func testClearedPropertiesComeInNameOrder() {
        for message in Self.session() {
            walk(message.patch) { patch in
                XCTAssertEqual(
                    patch.clearedProperties.map(\.name), patch.clearedProperties.map(\.name).sorted(),
                    "\(patch.type.name) cleared its properties out of order in \(message.name)")
            }
        }
    }

    /// Every patch in a render, itself included.
    private func walk(_ patch: HostPatch, _ body: (HostPatch) -> Void) {
        body(patch)

        for child in patch.children {
            walk(child, body)
        }
    }
}
