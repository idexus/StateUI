// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a PAGE puts in the patch, and the guards that keep the list complete.
//
// A page is not a control: it has no case in ControlTests, it cannot
// be styled, and `SourceTree.controlSources()` skips the file it lives in. So
// the coverage a control gets for free - every modifier exercised, every
// property carried - has to be written here instead, and this is the file that
// writes it.
//
// Everything a page can be told, the view it shows says by modifier, in
// View+PageValues.swift, and everything a window can be told is its window
// session's, in WindowSession.swift - so the guards below read both files and
// the page's contract, and insist the two exhaustive values in this one carry
// every key.

import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

/// A page whose view says EVERYTHING a view can say of its page.
///
/// Deliberately nonsensical as an interface - it asks for a tab icon and a
/// navigation bar at once, which no real page would. What it is for is the
/// guards below: a property nobody writes here is a property the host may
/// quietly not apply.
private struct EveryPropertyPage: View {
    var body: some View {
        Text("content")
            // What it declares for its bar, each saying everything ITS type can
            // say - a page is the only place a toolbar item is covered, there
            // being no control case for one.
            .toolbar {
                Button {} label: { Label("Save", icon: "mark.png") }
                    .accessibilityIdentifier("bar.save")
                    .shows(.textAndIcon)
                    .role(.destructive)
                    .isEnabled(false)
                    .placement(.sidebar, at: .overflow, order: 2)
                    .hidesWithSidebar(true)
            }
            // Its menus, every entry saying all it can.
            .menuBar {
                Menu("File") {
                    Button {} label: { Label("Open", icon: "mark.png") }
                        .role(.destructive)
                        .isEnabled(false)
                        .keyboardShortcut("o")

                    MenuToggle("Ruler", isOn: true)
                        .keyboardShortcut("r")
                        .onToggled { _ in }

                    Menu("Recent") {
                        Button("Notes.txt")
                    }
                    .isEnabled(true)

                    Separator()
                }
                .isEnabled(true)
            }
            // The page's own.
            .pageTitle("Everything")
            .showsTitle(false)
            .pageTitlePosition(.start)
            .pageIcon("tab.png")
            .pageBackground(.whiteSmoke)
            // What it asks of a NavigationStack.
            .showsNavigationBar(false)
            .showsBackButton(false)
            .backButtonTitle("Back")
            // And of the sheet the stack stands in.
            .showsCloseButton(false)
            // And every phase it hears.
            .onAppearing {}
            .onLinkOpened { _ in }
            .onWindowCloseRequested { true }
            .onDisappearing {}
            .onNavigatedTo {}
            .onNavigatedFrom {}
    }
}

/// A window whose session says everything a window can be told.
@MainActor
private func everyPropertyWindow() -> Node {
    let session = WindowSession()
    session.title = "Everything"
    session.x = 10
    session.y = 20
    session.width = 1200
    session.height = 800
    session.minimumWidth = 600
    session.minimumHeight = 400
    session.maximumWidth = 1600
    session.maximumHeight = 1200
    session.isMaximizable = false
    session.isMinimizable = true
    session.background = .blur(.thin.tint(Color(hex: 0x512BD4, opacity: 0.15)))

    return Node.window(showing: { Node.page(EveryPropertyPage()) }, session: session).built
}

/// A page whose view says every value of its page from a state of its own, each one of two values, and turns
/// them all on a press. So what the next message carries is what the view says now, nothing else having moved.
private struct KnobPage: View {
    @State private var on = false

    var body: some View {
        VStack { Button("dress") { on = true } }
            .pageTitle(on ? "On" : "Off")
            .showsTitle(on)
            .pageTitlePosition(on ? .start : .automatic)
            .pageIcon(on ? "on.png" : "off.png")
            .pageBackground(on ? .red : .whiteSmoke)
            .showsNavigationBar(on)
            .showsBackButton(on)
            .showsCloseButton(on)
            .backButtonTitle(on ? "Back" : "Return")
    }
}

/// A view that says nothing about the page it is shown on.
private struct Plain: View {
    var body: some View { Text("plain") }
}

/// A view whose body is an arrangement.
private struct Stacked: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) { Plain() } destination: { _ in Plain() }
    }
}

/// A view whose body chooses between an arrangement and a view.
private struct Choosing: View {
    let stack: Bool
    @State private var path: [Int] = []

    var body: some View {
        if stack {
            NavigationStack($path) { Plain() } destination: { _ in Plain() }
        } else {
            Plain()
        }
    }
}

/// A view whose body is a view scope of an arrangement on either branch, watching what chooses between them.
private struct Watched: View {
    let signedIn: Bool
    @State private var path: [Int] = []
    @State private var changes = 0

    var body: some View {
        ViewScope {
            if signedIn {
                NavigationStack($path) { Plain() } destination: { _ in Plain() }
            } else {
                NavigationStack($path) { Text("signed out") } destination: { _ in Plain() }
            }
        }
        .onChanged(signedIn) { changes += 1 }
    }
}

/// A view whose body holds an arrangement as a view of any type.
private struct Erased: View {
    var body: some View { AnyView(Stacked()) }
}

/// What a view is offered.
private final class Offered {}

/// A view that names the page it is shown on, from its body.
private struct Named: View {
    let name: String

    var body: some View {
        Text(name).pageTitle(name)
    }
}

/// How often what a view is made of was read.
private final class Builds {
    var count = 0
}

/// A view naming its page from a state it holds, renamed on a press - counting its builds.
private struct Renaming: View {
    @State private var name = "Home"
    let builds: Builds

    var body: some View {
        builds.count += 1
        return Button("rename") { name = "Renamed" }.pageTitle(name)
    }
}

/// The renaming view on one branch of a view scope standing on an anchor.
private struct AnchoredRenaming: View {
    let builds: Builds
    let other: Bool

    var body: some View {
        ViewScope {
            if other { Text("Other") } else { Renaming(builds: builds) }
        }
        .onCreated {}
    }
}

/// An inset around the renaming view, on one branch of a view scope standing on an anchor.
private struct AnchoredInset: View {
    let builds: Builds
    let other: Bool

    var body: some View {
        ViewScope {
            if other { Text("Other") } else { Renaming(builds: builds).safeAreaInset(edge: .bottom) { Text("Bar") } }
        }
        .onCreated {}
    }
}

/// A presenter whose item sheet shows the renaming view.
private struct ScopedSheetPresenter: View {
    let item: Binding<Int?>
    let builds: Builds

    var body: some View {
        Text("Presenter").sheet(item: item) { _ in Renaming(builds: builds) }
    }
}

/// What ran, in order.
private final class Log {
    var entries: [String] = []
}

/// A count behind an anchor whose appearing phase says the count it captured.
private struct AnchoredPhase: View {
    @State private var count = 0
    let log: Log

    var body: some View {
        ViewScope {
            if count < 0 { Text("Never") } else {
                Button("\(count)") { count += 1 }.onAppearing { [count, log] in log.entries.append("appeared \(count)") }
            }
        }
        .onCreated {}
    }
}

/// A count its own button moves, saying nothing of its page.
private struct Counting: View {
    @State private var count = 0

    var body: some View {
        Button("\(count)") { count += 1 }
    }
}

/// A view naming its page from a state it is lent, as a channel.
private struct Following: View {
    let name: Binding<String>
    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text("following").pageTitle(name).backButtonTitle(name)
    }
}

/// A view saying a title of its page deeper than the view the page shows.
private struct Deep: View {
    var body: some View {
        VStack { Text("deep").pageTitle("Deep") }
    }
}

/// The two views that hold a page's view as their content, each around `content`.
@MainActor
private enum Wrapping: CaseIterable {
    case scope, inset, edgeInset

    func around(_ content: some View) -> Node {
        switch self {
        case .scope: Node.page(content.identityScope(keeping: ["note"]))
        case .inset: Node.page(content.safeAreaInset(edge: .bottom) { Text("Bar") })
        case .edgeInset: Node.page(content.safeAreaInset(edge: .bottom) { Text("Bar") })
        }
    }
}

/// A page's view titled inside a scope or an inset, outside it, both or neither.
private struct Layered: View {
    let wrapping: Wrapping
    let inner: Bool
    let outer: Bool

    var body: some View {
        if outer { wrapped.pageTitle("Outer") } else { wrapped }
    }

    @ViewBuilder private var wrapped: some View {
        switch wrapping {
        case .scope: content.identityScope(keeping: ["note"])
        case .inset: content.safeAreaInset(edge: .bottom) { Text("Bar") }
        case .edgeInset: content.safeAreaInset(edge: .bottom) { Text("Bar") }
        }
    }

    @ViewBuilder private var content: some View {
        if inner { Text("Body").pageTitle("Inner") } else { Text("Body") }
    }
}

/// A page's view titled inside a scope or an inset by one road - a state it is lent, or words - and outside it by the
/// other, or not outside at all.
private struct Crossed: View {
    let wrapping: Wrapping
    let name: Binding<String>
    let innerBound: Bool
    let outer: Bool

    var body: some View {
        if !outer { wrapped } else if innerBound { wrapped.pageTitle("Outer") } else { wrapped.pageTitle(name) }
    }

    @ViewBuilder private var wrapped: some View {
        switch wrapping {
        case .scope: content.identityScope(keeping: ["note"])
        case .inset: content.safeAreaInset(edge: .bottom) { Text("Bar") }
        case .edgeInset: content.safeAreaInset(edge: .bottom) { Text("Bar") }
        }
    }

    @ViewBuilder private var content: some View {
        if innerBound { Text("Body").pageTitle(name) } else { Text("Body").pageTitle("Inner") }
    }
}

/// A page's view titled inside a scope from a state it is lent, or with words of its own.
private struct Switching: View {
    let name: Binding<String>
    let bound: Bool

    var body: some View {
        content.identityScope(keeping: ["note"])
    }

    @ViewBuilder private var content: some View {
        if bound { Text("Body").pageTitle(name) } else { Text("Body").pageTitle("Fixed") }
    }
}

/// A page's view whose scope holds a counter deeper down - its own walk, no page value read - with the page's values
/// written inside the scope or on it.
private struct CountedScreen: View {
    let inside: Bool

    var body: some View {
        if inside {
            VStack { Counter() }.pageTitle("Counted").backButtonTitle("Counted").showsCloseButton(false)
                .identityScope(keeping: ["note"])
        } else {
            VStack { Counter() }.identityScope(keeping: ["note"])
                .pageTitle("Counted").backButtonTitle("Counted").showsCloseButton(false)
        }
    }
}

/// Counts its presses.
private struct Counter: View {
    @State private var count = 0

    var body: some View {
        Button("\(count)") { count += 1 }
    }
}

/// The same page values as `CountedScreen`'s and one more, said deeper than the view a page shows.
private struct DeepCounted: View {
    var body: some View {
        VStack {
            Text("deep").pageTitle("Deep").backButtonTitle("Deep").showsCloseButton(false).showsTitle(false)
        }
    }
}

/// A scope whose kept view says a title of its page, shown or kept hidden.
private struct KeptTitled: View {
    let shows: Bool

    var body: some View {
        VStack {
            if shows { Text("Note").id("note").pageTitle("Note") }
        }
        .identityScope(keeping: ["note"])
    }
}

@MainActor
final class PageTests: XCTestCase {
    /// A page position takes a branch as a page of its own: swapped for the other branch of the same view type,
    /// the page is made anew - created again - as two branches in a container are two elements.
    func testAPageSwappedForABranchOfTheSameTypeIsANewPage() {
        let first = State(wrappedValue: true)
        let log = State(wrappedValue: [String]())
        @ViewBuilder func shown() -> some View {
            if first.wrappedValue {
                Created(name: "one", log: log.projectedValue)
            } else {
                Created(name: "two", log: log.projectedValue)
            }
        }
        let renders = Renders()

        renders.settled(Node.page(shown()))
        first.wrappedValue = false
        let swapped = renders.settled(Node.page(shown()), changed: Renderer.shared.pendingChanges)

        XCTAssertTrue(swapped.replace, "the page went on as the other branch")
        XCTAssertEqual(log.wrappedValue, ["created one", "created two"])
    }

    // MARK: - What a view says of its page

    /// The page says what the view it shows says of it - from the view's body - and a parent building again with
    /// the same view says nothing new.
    func testThePageSaysWhatItsViewSays() {
        let renders = Renders()
        let first = renders.render(Node.page(Named(name: "Home")))
        let again = renders.render(Node.page(Named(name: "Home")))

        XCTAssertEqual(first.properties["PageElement.title"], .string("Home"))
        XCTAssertNil(first.children.first?.properties["PageElement.title"], "the view's own carries none of it")
        XCTAssertNil(again.properties["PageElement.title"], "the title stands, so nothing is said about it")
        XCTAssertEqual(again.cleared, [], "and nothing is taken off the page")
    }

    /// What is written ON a composed view stands over what its body says, the way every modifier on one does.
    func testWhatIsWrittenOnAViewStandsOverItsBody() {
        let page = Renders().render(Node.page(Named(name: "Home").pageTitle("Away").pageIcon("away.png")))

        XCTAssertEqual(page.properties["PageElement.title"], .string("Away"))
        XCTAssertEqual(page.properties[.icon], .string("away.png"))
    }

    /// Another view standing there is another page: the host makes it anew, nothing the view before said is on
    /// it, and what the view arriving says is.
    func testAnotherViewOnThePageIsAnotherPage() {
        let renders = Renders()
        renders.render(Node.page(Named(name: "Home")))
        let plain = renders.render(Node.page(Plain()))
        let named = renders.render(Node.page(Named(name: "Away")))

        XCTAssertTrue(plain.replace, "the host makes the page anew")
        XCTAssertNil(plain.properties["PageElement.title"], "the title was the view before's")
        XCTAssertTrue(named.replace)
        XCTAssertEqual(named.properties["PageElement.title"], .string("Away"))
    }

    /// The same kind of view under another explicit id is another view, and so another page.
    func testTheSameViewUnderAnotherIdIsAnotherPage() {
        let renders = Renders()
        renders.render(Node.page(Named(name: "Home").id("one")))
        let other = renders.render(Node.page(Named(name: "Away").id("two")))

        XCTAssertTrue(other.replace)
        XCTAssertEqual(other.properties["PageElement.title"], .string("Away"))
    }

    /// A write the view's page values read builds the view once and says them again on the page - on the walk
    /// that builds only what read the write, too.
    func testAWriteThePageValuesReadSaysThemAgain() throws {
        let builds = Builds()
        let renders = Renders()
        let first = renders.render(Node.page(Renaming(builds: builds)))
        let rename = try XCTUnwrap(first.children.first?.events?[.clicked])

        XCTAssertEqual(first.properties["PageElement.title"], .string("Home"))
        XCTAssertTrue(renders.fire(rename))

        let walked = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(walked.properties["PageElement.title"], .string("Renamed"), "the page said the new title")
        XCTAssertEqual(builds.count, 2, "the view built once for the write")
    }

    /// A page value from a state, `$x`, is the host's to follow: the page carries the channel, and a write
    /// builds nothing.
    func testAPageValueFromAStateIsAChannel() {
        let name = State(wrappedValue: "Home")
        let builds = Builds()
        let page = Renders().render(Node.page(Following(name: name.projectedValue, builds: builds)))

        XCTAssertEqual(Self.channels(of: page), ["Page.backButtonTitle", "PageElement.title"], "the page carries their channels")
        XCTAssertEqual(Self.doors(of: page), [.text, .text], "each as words, which a host writes as they change")
        XCTAssertNil(page.properties["PageElement.title"], "and no value of it")
        XCTAssertEqual(Self.channels(of: page.children[0]), [], "the view's own carries none of it")

        name.wrappedValue = "Away"
        XCTAssertEqual(builds.count, 1)
    }

    /// Said deeper than the view a page shows, a page value says nothing - and is complained about.
    func testAPageValueSaidDeeperSaysNothing() {
        let page = Renders().render(Node.page(Deep()))

        XCTAssertNil(page.properties["PageElement.title"])
        XCTAssertFalse(page.subtree.contains { $0.properties["PageElement.title"] != nil }, "nowhere in the tree")
    }

    // MARK: - What a wrapped view says of its page

    /// Wrapped in a scope or an inset, the page's view still says its title: the wrapper stands where the view
    /// stood and passes on what its content says.
    func testBothLayoutsKeepThePageTitle() {
        let root = VStack { Text("Body") }.pageTitle("Desk")
        let scoped = root.identityScope(keeping: ["note"])
        let inset = root.safeAreaInset(edge: .bottom) { Text("Bar") }

        for page in [Node.page(scoped), Node.page(inset)] {
            let renders = Renders()
            let patch = renders.render(page)
            let again = renders.render(page)
            XCTAssertEqual(patch.properties["PageElement.title"], .string("Desk"))
            XCTAssertNil(again.properties["PageElement.title"], "the title stands, so nothing is said about it")
            XCTAssertEqual(again.cleared, [], "and nothing is taken off the page")
        }
    }

    /// What a composed view's body says of its page passes through either wrapper, and through both in either
    /// order.
    func testAWrappedBodySaysItsPagesValues() {
        let named = Named(name: "Desk")
        let pages = [
            Node.page(named.identityScope(keeping: ["note"])),
            Node.page(named.safeAreaInset(edge: .bottom) { Text("Bar") }),
            Node.page(named.identityScope(keeping: ["note"]).safeAreaInset(edge: .bottom) { Text("Bar") }),
            Node.page(named.safeAreaInset(edge: .bottom) { Text("Bar") }.identityScope(keeping: ["note"])),
            Node.page(VStack { Text("Body") }.pageTitle("Desk").identityScope(keeping: ["note"])
                .safeAreaInset(edge: .bottom) { Text("Bar") }),
        ]

        for page in pages {
            XCTAssertEqual(Renders().render(page).properties["PageElement.title"], .string("Desk"))
        }
    }

    /// Wrapped, the view says everything it says of its page unwrapped: each value, channel and phase.
    func testAWrappedViewSaysAllItSaysOfItsPage() {
        let bare = Self.arrived(EveryPropertyPage())

        for wrapping in Wrapping.allCases {
            let wrapped = Renders().settled(wrapping.around(EveryPropertyPage()))
            XCTAssertEqual(wrapped.properties, bare.properties, "\(wrapping)")
            XCTAssertEqual(wrapped.eventNames, bare.eventNames, "\(wrapping)")
        }
    }

    /// Written on the wrapper, a page value stands over its content's; taken off, the content's shows again, and
    /// with neither the page carries none.
    func testAWrappersOwnPageValueStandsOverItsContents() {
        for wrapping in Wrapping.allCases {
            let renders = Renders()
            let both = renders.render(Node.page(Layered(wrapping: wrapping, inner: true, outer: true)))
            let inner = renders.render(Node.page(Layered(wrapping: wrapping, inner: true, outer: false)))
            let neither = renders.render(Node.page(Layered(wrapping: wrapping, inner: false, outer: false)))

            XCTAssertEqual(both.properties["PageElement.title"], .string("Outer"), "\(wrapping)")
            XCTAssertEqual(inner.properties["PageElement.title"], .string("Inner"), "\(wrapping)")
            XCTAssertNil(neither.properties["PageElement.title"], "\(wrapping)")
            XCTAssertFalse(neither.replace, "\(wrapping): the page stands")
            XCTAssertTrue(neither.cleared.contains("PageElement.title"), "\(wrapping): and the title is taken off it")
        }
    }

    /// A wrapper's own page value stands over its content's whichever road either took, as a later modifier's does on
    /// one view: words over a state leave no channel; taken off, the content's state is the channel again; a state
    /// over words is the channel.
    func testAWrappersOwnPageValueStandsOverItsContentsWhicheverRoad() {
        let name = State(wrappedValue: "Draft")
        for wrapping in Wrapping.allCases {
            let renders = Renders()
            let words = renders.render(
                Node.page(Crossed(wrapping: wrapping, name: name.projectedValue, innerBound: true, outer: true)))
            let bare = renders.render(
                Node.page(Crossed(wrapping: wrapping, name: name.projectedValue, innerBound: true, outer: false)))
            let state = Renders().render(
                Node.page(Crossed(wrapping: wrapping, name: name.projectedValue, innerBound: false, outer: true)))

            XCTAssertEqual(words.properties["PageElement.title"], .string("Outer"), "\(wrapping)")
            XCTAssertFalse(Self.channels(of: words).contains("PageElement.title"), "\(wrapping): words over a state")
            XCTAssertEqual(Self.channels(of: bare), ["PageElement.title"], "\(wrapping): the words taken off")
            XCTAssertEqual(Self.channels(of: state), ["PageElement.title"], "\(wrapping): a state over words")
        }
    }

    /// A page value from a state, written inside a wrapper, is the page's channel; replaced by words of the view's
    /// own, the channel goes and the words stand.
    func testAWrappedPageValueFromAStateIsAChannel() {
        let name = State(wrappedValue: "Home")
        let builds = Builds()

        let following = Following(name: name.projectedValue, builds: builds)
        let pages = Wrapping.allCases.map { $0.around(following) } + [
            Node.page(following.identityScope(keeping: ["note"]).safeAreaInset(edge: .bottom) { Text("Bar") }),
            Node.page(following.safeAreaInset(edge: .bottom) { Text("Bar") }.identityScope(keeping: ["note"])),
        ]
        for page in pages {
            XCTAssertEqual(Self.channels(of: Renders().render(page)), ["Page.backButtonTitle", "PageElement.title"])
        }

        let renders = Renders()
        let bound = renders.render(Node.page(Switching(name: name.projectedValue, bound: true)))
        let fixed = renders.render(Node.page(Switching(name: name.projectedValue, bound: false)))

        XCTAssertEqual(Self.channels(of: bound), ["PageElement.title"])
        XCTAssertNotNil(fixed.driven, "the page is told its channels changed")
        XCTAssertEqual(Self.channels(of: fixed), [], "the channel goes")
        XCTAssertEqual(fixed.properties["PageElement.title"], .string("Fixed"))
    }

    /// A write the wrapped view's page values read says them again on the page.
    func testAWriteAWrappedPageValueReadsSaysItAgain() throws {
        for wrapping in Wrapping.allCases {
            let builds = Builds()
            let renders = Renders()
            let first = renders.render(wrapping.around(Renaming(builds: builds)))
            let rename = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)

            XCTAssertEqual(first.properties["PageElement.title"], .string("Home"), "\(wrapping)")
            XCTAssertTrue(renders.fire(rename))

            let walked = renders.revisit(changed: Renderer.shared.pendingChanges)

            XCTAssertEqual(walked.properties["PageElement.title"], .string("Renamed"), "\(wrapping)")
            XCTAssertEqual(builds.count, 2, "\(wrapping): the view built once for the write")
        }
    }

    /// A phase heard inside a wrapper and on it runs each handler once, the content's first, as on a composed
    /// view.
    func testAWrappedPhaseRunsOnceInOrder() throws {
        let heard = State(wrappedValue: [String]())
        let content = Text("Body").onAppearing { heard.wrappedValue.append("inner") }
        let pages = [
            Node.page(content.identityScope(keeping: ["note"]).onAppearing { heard.wrappedValue.append("outer") }),
            Node.page(content.safeAreaInset(edge: .bottom) { Text("Bar") }.onAppearing { heard.wrappedValue.append("outer") }),
            Node.page(content.safeAreaInset(edge: .bottom) { Text("Bar") }.onAppearing { heard.wrappedValue.append("outer") }),
        ]

        for page in pages {
            heard.wrappedValue = []
            let renders = Renders()
            let appearing = try XCTUnwrap(renders.render(page).events?[.appearing])

            XCTAssertTrue(renders.fire(appearing))
            XCTAssertEqual(heard.wrappedValue, ["inner", "outer"])
        }
    }

    /// AN INSET'S VIEW SPEAKS FOR NO PAGE: the page takes what the view the inset stands around says of it, and
    /// nothing the inset's own view says.
    func testAnInsetsViewSpeaksForNoPage() {
        let page = Renders().render(Node.page(
            Text("Body").pageTitle("Content")
                .safeAreaInset(edge: .top) { Text("Banner").pageTitle("Banner") }))
        XCTAssertEqual(page.properties["PageElement.title"], .string("Content"))
    }

    /// A walk that builds what the scope holds deeper, and no page value read, leaves the page's values standing - and
    /// the next build of the page says nothing new of them, written inside the scope or on it.
    func testAWalkBelowAWrappedPageLeavesItsValues() throws {
        let deeper = "Page.backButtonTitle, Page.showsCloseButton, Page.showsTitle, PageElement.title says something"
        let standing = "Page.backButtonTitle, Page.showsCloseButton, PageElement.title says something"
        Renders().render(Node.page(DeepCounted()))
        XCTAssertTrue(hasComplained(deeper), "the words a page value said deeper is complained about in")

        for inside in [true, false] {
            let renders = Renders()
            let first = renders.render(Node.page(CountedScreen(inside: inside)))
            let press = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)

            XCTAssertEqual(first.properties["PageElement.title"], .string("Counted"))
            XCTAssertTrue(renders.fire(press))

            let walked = renders.revisit(changed: Renderer.shared.pendingChanges)
            let again = renders.render(Node.page(CountedScreen(inside: inside)))

            XCTAssertTrue(walked.subtree.contains { $0.properties["text"] == .string("1") }, "the counter was built")
            XCTAssertNil(walked.properties["PageElement.title"], "inside \(inside): the walk says no title")
            XCTAssertEqual(walked.cleared, [], "inside \(inside): nor takes one off")
            XCTAssertNil(again.properties["PageElement.title"], "inside \(inside): the next build says no title")
            XCTAssertEqual(again.cleared, [], "inside \(inside): nor takes one off")
        }
        XCTAssertFalse(hasComplained(standing), "a value said where the page's view stands is not complained about")
    }

    /// The inset's bar and a view the scope keeps are not the page's view: what they say of the page says
    /// nothing.
    func testAnInsetsBarAndAKeptViewSayNothingOfThePage() {
        let barred = Renders().render(Node.page(Text("Body").safeAreaInset(edge: .bottom) { Text("Bar").pageTitle("Bar") }))
        XCTAssertNil(barred.properties["PageElement.title"])

        let renders = Renders()
        let shown = renders.render(Node.page(KeptTitled(shows: true)))
        let kept = renders.render(Node.page(KeptTitled(shows: false)))
        XCTAssertNil(shown.properties["PageElement.title"])
        XCTAssertNil(kept.properties["PageElement.title"])
        XCTAssertFalse(kept.subtree.contains { $0.properties["PageElement.title"] != nil }, "nowhere in the tree")
    }

    /// A view with no element of its own - a control, a stack - is shown the same way, and follows its parent:
    /// what the parent builds it with is on the page in the next message.
    func testAPlainViewOnAPageFollowsItsParent() {
        let renders = Renders()
        renders.render(Node.page(Text("one").pageTitle("one")))
        let second = renders.render(Node.page(Text("two").pageTitle("two")))

        XCTAssertEqual(second.children.first?.properties[.text], .string("two"))
        XCTAssertEqual(second.properties["PageElement.title"], .string("two"))
    }

    /// What is written ON a view shown as a page as its own stays the view's: a view's `background` is the view's,
    /// and the page's is `pageBackground`.
    func testAViewsOwnValuesStayOnTheView() {
        let written: [any View] = [
            Plain().background(.red).pageBackground(.blue),
            Text("plain").background(.red).pageBackground(.blue),
        ]

        for view in written {
            let page = Renders().render(Node.page(AnyView(view)))

            XCTAssertEqual(page.type, .page)
            XCTAssertEqual(page.properties[.background], Color.blue.memberValue, "the page's own")
            XCTAssertEqual(page.children.first?.properties[.background], Color.red.memberValue, "the view's own")
        }
    }

    /// A button standing for its page names its own picture and the page's apart: `.icon` is the button's,
    /// `.pageIcon` the page's, as on every view.
    func testAButtonsIconAndItsPagesStandApart() {
        let page = Renders().render(Node.page(Button(label: { Label("plain", icon: "own.png") }).pageIcon("page.png")))

        XCTAssertEqual(page.properties[.icon], .string("page.png"), "the page's own")
        XCTAssertEqual(page.children.first?.properties[.icon], .string("own.png"), "the button's own")
    }

    /// Every arrangement is a page already, and is shown as it is; the pages it arranges stand inside it.
    func testEveryArrangementIsShownAsItIs() {
        let path = State<[Int]>([])
        let sidebar = State(false)
        let stack = NavigationStack(path.projectedValue) { Plain() } destination: { _ in Plain() }
        let arrangements: [(view: any View, type: NodeType)] = [
            (stack, .navigationStack),
            (TabView([0, 1]) { _ in Plain() }, .tabView),
            (SidebarView { Plain() } detail: { Plain() }.showsSidebar(sidebar.projectedValue), .sidebarView),
        ]

        XCTAssertEqual(Set(arrangements.map(\.type)), NodeType.arrangements, "every arrangement is shown")
        for (view, type) in arrangements {
            XCTAssertEqual(Node.page(AnyView(view)).built.type, type)
        }
        XCTAssertEqual(Node.page(stack).built.children.first?.type, .page)
    }

    /// An arrangement standing where a page stands takes the title and the icon a page would - a tab's caption
    /// and picture - and nothing else a page alone says.
    func testAnArrangementTakesItsTitleAndIcon() {
        let path = State<[Int]>([])
        let stack = NavigationStack(path.projectedValue) { Plain() } destination: { _ in Plain() }
            .pageTitle("Home")
            .pageIcon("house.png")
            .showsNavigationBar(false)

        let patch = Renders().render(Node.page(stack))

        XCTAssertEqual(patch.type, .navigationStack)
        XCTAssertEqual(patch.properties["PageElement.title"], .string("Home"))
        XCTAssertEqual(patch.properties[.icon], .string("house.png"))
        XCTAssertNil(patch.properties[.showsNavigationBar], "a page's alone")
    }

    /// A view whose body is an arrangement stands as that arrangement, told by the view's type - which a modifier
    /// written on the view keeps - and any other view stands on a page of its own.
    func testAViewWhoseBodyIsAnArrangementStandsAsIt() {
        XCTAssertEqual(Node.page(Stacked()).built.type, .navigationStack)
        XCTAssertEqual(Node.page(Stacked().environment(Offered())).built.type, .navigationStack)
        XCTAssertEqual(Node.page(Plain()).built.type, .page)
    }

    /// A view whose body is a view scope holding arrangements on either branch, a watch written on the scope, stands as
    /// an arrangement its anchor holds: what a modifier gives back says by its type what it holds.
    func testAModifiedViewScopeOfArrangementsStandsAsAnArrangement() {
        for signedIn in [true, false] {
            let built = Node.page(Watched(signedIn: signedIn)).built
            XCTAssertEqual(built.type, .anchor)
            XCTAssertEqual(built.children.map(\.type), [.navigationStack])
        }
    }

    /// A body choosing between an arrangement and a view stands as a view, as its type cannot tell which it builds;
    /// the arrangement it chose, standing inside a page, is left out.
    func testABodyChoosingAnArrangementStandsAsAView() {
        let patch = Renders().render(Node.page(Choosing(stack: true)))

        XCTAssertEqual(patch.type, .page)
        XCTAssertFalse(patch.subtree.contains { $0.type == .navigationStack })
    }

    /// A body of an `AnyView` stands as a view, as its type cannot tell what it holds; the arrangement it holds,
    /// standing inside a page, is left out.
    func testABodyOfAnyViewStandsAsAView() {
        let patch = Renders().render(Node.page(Erased()))

        XCTAssertEqual(patch.type, .page)
        XCTAssertFalse(patch.subtree.contains { $0.type == .navigationStack })
    }

    /// An arrangement stands where a page stands: written inside a layout it is left out, and what is beside it
    /// stands.
    func testAnArrangementWhereNoPageStandsIsLeftOut() {
        let path = State<[Int]>([])
        let patch = Renders().render(VStack {
            Text("beside")
            NavigationStack(path.projectedValue) { Plain() } destination: { _ in Plain() }
        }.node)

        XCTAssertEqual(patch.subtree.map(\.type), [.stack, .text])
    }

    /// A sidebar view stands as the root of a window or of a sheet: on a stack's page, in a tab or in another split
    /// view's detail it is left out, and said so.
    func testASidebarViewStandsOnlyAtTheRootOfAWindowOrASheet() {
        let heard = Mutex<[String]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint.message) } }
        defer { Complaints.route(to: nil) }
        let (path, sheet) = (State<[Int]>([]), State(wrappedValue: true))
        func split() -> some View { SidebarView { Plain() } detail: { Plain() } }
        func splits(_ shown: some View) -> Int {
            let window = Node.window(showing: { Node.page(shown) }, session: WindowSession()).built
            return Renders().render(window).subtree.filter { $0.type == .sidebarView }.count
        }

        XCTAssertEqual(splits(split()), 1, "a window's root")
        XCTAssertEqual(splits(Text("page").sheet(isPresented: sheet.projectedValue) { split() }), 1, "a sheet's root")
        XCTAssertEqual(splits(NavigationStack(path.projectedValue) { split() } destination: { _ in Plain() }), 0)
        XCTAssertEqual(splits(TabView([0]) { _ in split() }), 0)
        XCTAssertEqual(splits(SidebarView { Plain() } detail: { split() }), 1, "the outer one alone")
        let said = heard.withLock { $0 }.filter { $0.contains("stands as the root of a window or of a sheet") }
        XCTAssertEqual(said.count, 3, "\(said)")
    }

    /// A sidebar view takes of what a view says of its page the ground of its pages, the links its window is given
    /// and whether its window may close: it has no title or icon of its own, so those - written on it, or on a view
    /// whose body is one - are said and left out, where a stack takes them and its pages keep their own.
    func testASidebarViewTakesOfAPageOnlyWhatItWears() throws {
        struct Split: View {
            var body: some View { SidebarView { Plain().pageTitle("Places") } detail: { Plain() } }
        }
        let heard = Mutex<[String]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint.message) } }
        defer { Complaints.route(to: nil) }
        func root(_ shown: some View) throws -> HostPatch {
            let window = Node.window(showing: { Node.page(shown) }, session: WindowSession()).built
            return try XCTUnwrap(Renders().render(window).subtree.first { NodeType.arrangements.contains($0.type) })
        }
        let direct = SidebarView { Plain().pageTitle("Places") } detail: { Plain() }

        let split = Split().pageTitle("Mail").pageIcon("mail.png").pageBackground(.red).onLinkOpened { _ in }
        let written = direct.pageTitle("Mail").pageBackground(.red).onLinkOpened { _ in }
        for split in [try root(split.onWindowCloseRequested { true }), try root(written.onWindowCloseRequested { true })] {
            XCTAssertNil(split.properties[PageElementContract.title.token], "no title of its own")
            XCTAssertNil(split.properties[IconElementContract.icon.token], "nor an icon")
            XCTAssertNotNil(split.properties[BackgroundElementContract.background.token], "the ground of its pages")
            XCTAssertNotNil(split.events?[.linkOpened], "the links its window is given")
            XCTAssertNotNil(split.events?[.windowCloseRequested], "whether its window may close")
            let sidebar = try XCTUnwrap(split.subtree.first { $0.type == .page })
            XCTAssertEqual(
                sidebar.properties[PageElementContract.title.token], .string("Places"), "its page keeps its own")
        }
        // Each said once: on the view whose body is a sidebar view its title and icon, on the sidebar view its title.
        let said = heard.withLock { $0 }.filter { $0.contains("written on SidebarView") }
        XCTAssertEqual(said.map { $0.components(separatedBy: " says").first ?? "" },
                       ["IconElement.icon, PageElement.title", "PageElement.title"], "\(heard.withLock { $0 })")
        XCTAssertTrue(said.allSatisfy {
            $0.contains("takes only the ground of its pages, the links its window is given and whether its window may close")
        })

        let path = State<[Int]>([])
        let stack = try root(
            NavigationStack(path.projectedValue) { Plain() } destination: { _ in Plain() }.pageTitle("Mail").pageIcon("mail.png"))
        XCTAssertEqual(stack.properties[PageElementContract.title.token], .string("Mail"), "a stack takes its title")
        XCTAssertNotNil(stack.properties[IconElementContract.icon.token], "and its icon")
    }

    /// An arrangement fills where a page stands: what its contract does not declare - a width, a tap - is left
    /// out, and what it declares stays.
    func testAnArrangementKeepsWhatItsContractDeclares() {
        let path = State<[Int]>([])
        let stack = NavigationStack(path.projectedValue) { Plain() } destination: { _ in Plain() }
            .width(120)
            .onTapped {}
            .barBackground(.red)

        let patch = Renders().render(Node.page(stack))

        XCTAssertNil(patch.properties["VisualElement.width"])
        XCTAssertFalse(patch.eventNames.contains("tapped"))
        XCTAssertNotNil(patch.properties["barBackground"])
    }

    /// A toolbar reaching a stack through a composed view's body stands on the stack, for every page it shows, and
    /// the stack's pages keep their own.
    func testAToolbarOnAStackStandsOnTheStack() {
        struct Arranged: View {
            let path: State<[Int]>
            var body: some View {
                NavigationStack(path.projectedValue) {
                    Text("root").toolbar { Button("Own") }
                } destination: { _ in Plain() }
            }
        }
        let group = ToolbarGroupContract.nodeType

        let patch = Renders().render(Node.page(Arranged(path: State<[Int]>([])).toolbar { Button("Shared") }))

        XCTAssertEqual(patch.type, .navigationStack)
        XCTAssertTrue(patch.children.contains { $0.type == group }, "the stack's own")
        XCTAssertEqual(patch.subtree.filter { $0.type == group }.count, 2, "and the root page's")
        XCTAssertFalse(hasComplained("NavigationStack takes no toolbar"))
    }

    // MARK: - The guards

    /// Every member a page's contracts declare - its own and its item tier's, values and events - is carried by
    /// a page whose view says everything, and every value the page modifiers and the window's session write is
    /// carried too: a member nobody exercises is one the renderer can quietly not implement.
    func testEveryPageAndWindowValueIsCarried() throws {
        let page = Self.arrived(EveryPropertyPage())
        let members = (PageContract.members + PageElementContract.members).compactMap(keyName(of:))
        let carried = Set(page.properties.keys.map(\.name)).union(page.eventNames.map(\.name))

        XCTAssertEqual(Set(members).subtracting(carried).sorted(), [], "a member the page never carries")

        let sent = Self.keys(in: page).union(Self.keys(in: everyPropertyWindow()))
        let declared = try SourceTree.propertyKeys(in: "View+PageValues.swift")
            .union(SourceTree.propertyKeys(in: "WindowSession.swift"))

        XCTAssertTrue(declared.contains("title"), "the scan found nothing View+PageValues.swift writes")
        XCTAssertEqual(declared.subtracting(sent).sorted(), [], "a value written and never carried")
        XCTAssertEqual(
            try SourceTree.handlerKeys(in: "View+PageValues.swift").subtracting(page.eventNames.map { $0.memberName })
                .sorted(), [],
            "a phase heard and never carried")
    }

    /// Every value a page carries has a host default, so the page never needs making anew for one it no longer
    /// says - which describing the view it shows before the page itself relies on.
    func testEveryPageValueHasAHostDefault() {
        for member in PageContract.members + PageElementContract.members {
            guard let key = keyName(of: member) else { continue }
            XCTAssertTrue(PropertyKey(key).facts.cleared, "\(key) has no host default")
        }
    }

    /// A page's values follow the state the view reads: a write builds the view again, and the message carries
    /// each value that moved - every one the page's contracts declare.
    func testEveryPageValueFollowsTheStateItReads() throws {
        let renders = Renders()
        let first = renders.render(Node.page(KnobPage()))
        let dress = try XCTUnwrap(first.children.first?.children.first?.events?[.clicked])

        XCTAssertTrue(renders.fire(dress))

        let patch = renders.render(Node.page(KnobPage()), changed: Renderer.shared.pendingChanges)
        let values = (PageContract.members + PageElementContract.members)
            .filter { $0 is any PropertyMember }.compactMap(keyName(of:))

        XCTAssertEqual(Set(values).subtracting(patch.properties.keys.map(\.name)).sorted(), [])
    }

    /// The same promise for what HANGS OFF a page - its toolbar items and its menus, which have no control case.
    func testEveryPropertyAPagesItemsDeclareIsCarried() throws {
        let sent = Self.keys(in: Self.arrived(EveryPropertyPage()))

        for source in ["ToolbarButton.swift", "MenuItem.swift", "ItemElement.swift"] {
            let declared = try SourceTree.propertyKeys(in: source)

            XCTAssertFalse(declared.isEmpty, "the scan found nothing \(source) writes")
            XCTAssertEqual(declared.subtracting(sent).sorted(), [], "\(source) declares what EveryPropertyPage does not write")
        }
    }

    /// The two that name a page are ONE property whoever stands there - the same key in the patch, so the host
    /// reads a page's name in one place.
    func testAPageAndAnArrangementNameThemselvesAlike() {
        let path = State<[Int]>([])

        let page = Self.arrived(EveryPropertyPage()).properties["PageElement.title"]
        let arrangement = Renders().render(Node.page(
            NavigationStack(path.projectedValue) { Plain() } destination: { _ in Plain() }.pageTitle("Everything")))
            .properties["PageElement.title"]

        XCTAssertEqual(page, .string("Everything"))
        XCTAssertEqual(page, arrangement)
    }

    /// And the slots, which are children rather than properties: each rides as a wrapper node of its own after the
    /// element declaring it - the toolbar group and the menus after the content's own children.
    func testEveryPageSlotRidesAsItsOwnNode() {
        let page = Self.arrived(EveryPropertyPage())

        XCTAssertEqual(page.children.map { $0.type.name }, ["Text"], "the content alone")
        XCTAssertEqual(page.children[0].children.map { $0.type.name }, ["ToolbarGroup", "MenuBar"])
    }

    // MARK: - What the values look like

    /// A page's own values are its own: `background` is the PAGE's, where the bar above it takes
    /// `barBackground` on the arrangement.
    func testAPageCarriesItsOwnValues() {
        let page = Self.arrived(EveryPropertyPage())

        XCTAssertEqual(page.properties["PageElement.title"], .string("Everything"))
        XCTAssertEqual(page.properties["background"], Color(hex: 0xF5F5F5).memberValue)
        XCTAssertNil(page.properties["padding"], "a page keeps no room of its own: its view does")
    }

    /// What a page asks of the stack it is on travels with the page: a page under no stack has them never read.
    func testAPageCarriesWhatItAsksOfTheStack() {
        let page = Self.arrived(EveryPropertyPage())

        XCTAssertEqual(page.properties["showsNavigationBar"], .bool(false))
        XCTAssertEqual(page.properties["showsBackButton"], .bool(false))
        XCTAssertEqual(page.properties["backButtonTitle"], .string("Back"))
        XCTAssertEqual(page.properties["showsCloseButton"], .bool(false))
    }

    /// A page whose view says nothing sends nothing - no value, no event - leaving the native defaults intact.
    func testAPageThatSaysNothingCarriesNothing() {
        let page = Self.arrived(Plain())

        XCTAssertEqual(page.properties.count, 0)
        XCTAssertNil(page.events)
        XCTAssertEqual(page.children.count, 1, "the content, and no slot it did not ask for")
    }

    /// The properties a patch ties to states.
    private static func channels(of patch: HostPatch) -> [String] {
        guard case .replace(let ties, _)? = patch.driven else { return [] }
        return ties.keys.map(\.name).sorted()
    }

    /// The door of each channel a patch carries, in the order of their names.
    private static func doors(of patch: HostPatch) -> [AttachmentDoor] {
        guard case .replace(let ties, _)? = patch.driven else { return [] }
        return ties.sorted { $0.key.name < $1.key.name }.map(\.value.door)
    }

    /// What a page's first message carries, the way the renderer sends it.
    private static func arrived(_ view: some View) -> HostPatch {
        Renders().settled(Node.page(view))
    }

    /// Every property name in one place, however deep it sits.
    private static func keys(in node: Node) -> Set<String> {
        node.children.reduce(into: Set(node.properties.keys.map { $0.memberName })) { names, child in
            names.formUnion(keys(in: child))
        }
    }

    /// The same, in a patch.
    private static func keys(in patch: HostPatch) -> Set<String> {
        patch.children.reduce(into: Set(patch.properties.keys.map { $0.memberName })) { names, child in
            names.formUnion(keys(in: child))
        }
    }

    // MARK: - The page's phases

    /// A page carries the phases its view hears, as handlers on the page node - and only those.
    func testAPageCarriesThePhasesItsViewHears() {
        XCTAssertEqual(Self.arrived(EveryPropertyPage()).eventNames, HostPatch.pageEvents)
        XCTAssertEqual(Self.arrived(Text("x").onAppearing {}).eventNames, ["appearing"])
        XCTAssertEqual(Self.arrived(Text("x").onNavigatedFrom {}).eventNames, ["navigatedFrom"])
        XCTAssertEqual(Self.arrived(Text("x")).eventNames, [])
    }

    /// The handler RUNS: firing the id the page carries - what the host does when the platform raises the phase -
    /// runs what the view gave, on every arrival.
    func testAPhaseHandlerRuns() throws {
        let arrivals = State(0)
        let page = Self.arrived(Text("arriving").onAppearing { arrivals.wrappedValue += 1 })
        let renders = Renders()
        let first = renders.render(Node.page(Text("arriving").onAppearing { arrivals.wrappedValue += 1 }))
        let appearing = try XCTUnwrap(first.events?[.appearing])

        XCTAssertNotNil(page.events?[.appearing])
        XCTAssertTrue(renders.fire(appearing))
        XCTAssertTrue(renders.fire(appearing))
        XCTAssertEqual(arrivals.wrappedValue, 2)
    }

    /// The page arrives whole: its values, its handlers and everything hanging off it are in the message that
    /// brings it - the content with the toolbar group and the menus it declares.
    func testThePageArrivesWhole() throws {
        let page = Self.arrived(EveryPropertyPage())

        XCTAssertEqual(page.properties, [
            "backButtonTitle": .string("Back"), "background": Color(hex: 0xF5F5F5).memberValue,
            "showsBackButton": .bool(false), "showsNavigationBar": .bool(false), "icon": .string("tab.png"),
            "PageElement.title": .string("Everything"), "showsTitle": .bool(false),
            "showsCloseButton": .bool(false), "titlePosition": .enumeration(TitlePosition.start.rawValue),
        ])
        XCTAssertEqual(page.eventNames, HostPatch.pageEvents)
        XCTAssertEqual(page.children.map(\.type), [.text])
        let content = page.children[0]
        XCTAssertEqual(content.children.map(\.type), [.toolbarGroup, .menuBar])

        let group = try XCTUnwrap(content.children.first { $0.type == .toolbarGroup })
        XCTAssertEqual(group.properties, [
            "hidesWithSidebar": .bool(true), "ToolbarGroup.order": .number(2), "pane": SidebarViewPane.sidebar.memberValue,
            "position": ToolbarPosition.overflow.memberValue, "standsAlone": .bool(true),
        ])
        let item = try XCTUnwrap(group.children.first)
        XCTAssertEqual(item.properties, [
            "accessibilityIdentifier": .string("bar.save"), "icon": .string("mark.png"),
            "isEnabled": .bool(false), "ActionElement.role": ActionRole.destructive.memberValue,
            "shows": TextAndIconShown.textAndIcon.memberValue, "text": .string("Save"),
        ])
        XCTAssertEqual(item.eventNames, ["clicked"])

        // A menu at any depth: the bar's File holds an entry, a setting's entry, a menu of its own and a line.
        let file = try XCTUnwrap(content.children.last?.children.first)
        XCTAssertEqual(file.children.map(\.type), [.menuItem, .menuToggle, .menu, .menuSeparator])
        XCTAssertEqual(file.children[2].children.first?.properties, ["text": .string("Notes.txt")])
    }

    /// The window arrives whole too: every property its session can say, its handlers and the page it holds.
    func testTheWindowArrivesWhole() throws {
        let window = Renders().settled(everyPropertyWindow())

        XCTAssertEqual(window.properties, [
            "background": Material.blur(.thin.tint(Color(hex: 0x512BD4, opacity: 0.15))).memberValue.resolvingTheme(),
            "Window.height": .number(800), "isMaximizable": .bool(false), "isMinimizable": .bool(true),
            "Window.maximumHeight": .number(1200), "Window.maximumWidth": .number(1600),
            "Window.minimumHeight": .number(400), "Window.minimumWidth": .number(600), "Window.title": .string("Everything"),
            "Window.width": .number(1200), "x": .number(10), "y": .number(20),
        ])
        XCTAssertEqual(window.eventNames, HostPatch.windowEvents)
        XCTAssertEqual(window.children.map(\.type), [.page])
    }

    /// A WRITE A PAGE VALUE READS BEHIND AN ANCHOR SAYS IT AGAIN ON THE PAGE - on an anchor alone, in an inset, around
    /// an inset - with the writer built once more and nothing else: the values come up the content path as the walk
    /// returns, and the page takes the ready result.
    func testAWriteAPageValueReadsBehindAnAnchorSaysItAgain() throws {
        let pages: [(String, (Builds) -> Node)] = [
            ("on an anchor", { Node.page(AnchoredRenaming(builds: $0, other: false)) }),
            ("in an inset", {
                Node.page(AnchoredRenaming(builds: $0, other: false).safeAreaInset(edge: .bottom) { Text("Bar") })
            }),
            ("around an inset", { Node.page(AnchoredInset(builds: $0, other: false)) }),
        ]
        for (place, page) in pages {
            let builds = Builds()
            let renders = Renders()
            let first = renders.render(page(builds))
            let rename = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first, place)
            XCTAssertEqual(first.properties["PageElement.title"], .string("Home"), place)
            XCTAssertTrue(renders.fire(rename), place)

            let walked = renders.revisit(changed: Renderer.shared.pendingChanges)
            XCTAssertEqual(walked.properties["PageElement.title"], .string("Renamed"), place)
            XCTAssertEqual(builds.count, 2, "\(place): the writer built once more")
        }
    }

    /// WHAT AN OUTER VIEW SAYS OF THE PAGE STANDS OVER WHAT ITS CONTENT SAYS AS THE CONTENT CHANGES: the inner title
    /// renamed behind an anchor moves no title of the page, and a walk after it says nothing.
    func testAnOuterTitleStandsOverAnInnerOneRenamedBehindAnAnchor() throws {
        let renders = Renders()
        let first = renders.render(Node.page(AnchoredRenaming(builds: Builds(), other: false).pageTitle("Outer")))
        XCTAssertEqual(first.properties["PageElement.title"], .string("Outer"))
        let rename = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)
        XCTAssertTrue(renders.fire(rename))

        let walked = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertNil(walked.properties["PageElement.title"], "the outer title stands")
        XCTAssertTrue(renders.revisit(changed: []).isEmpty, "and a walk after says nothing")
    }

    /// A PAGE AN IDENTITY SCOPE CLAIMS - an item sheet's - TAKES THE TITLE ITS VIEW SAYS ANEW, as any page does.
    func testAScopedSheetPageTakesItsChangedTitle() throws {
        let item = State(wrappedValue: Optional(7))
        let builds = Builds()
        let renders = Renders()
        let first = renders.render(Node.page(
            ScopedSheetPresenter(item: item.projectedValue, builds: builds).identityScope(keeping: [7])))
        let page = try XCTUnwrap(first.subtree.first {
            $0.type == .page && $0.properties["PageElement.title"] == .string("Home")
        })
        let rename = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)
        XCTAssertTrue(renders.fire(rename))

        let walked = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(builds.count, 2)
        XCTAssertEqual(walked.subtree.first { $0.id == page.id }?.properties["PageElement.title"], .string("Renamed"))
    }

    func testTwoStacksCanEachHaveAPageNamedRoot() async throws {
        for shown in [0, 1] {
            let differ = Differ()
            var retired: [Int] = []
            let roots = [0, 1].map { index in
                var page = Node.page(Text("Root").onDisappearing { retired.append(index) })
                page.id = "root"
                return differ.reconcile(nil, with: page).node
            }
            XCTAssertEqual(roots[0].id, roots[1].id)
            differ.heard(try XCTUnwrap(roots[shown].events[.appearing]))
            differ.forget(roots[1 - shown])
            for handler in differ.takeFoundHandlers() { try await handler.run() }
            XCTAssertTrue(retired.isEmpty)
            differ.forget(roots[shown])
            for handler in differ.takeFoundHandlers() { try await handler.run() }
            XCTAssertEqual(retired, [shown])
        }
    }

    /// A PAGE LETTING A PHASE GO KEEPS NO RECORD OF IT.
    func testAContinuingPageReleasesRemovedPhaseRecords() throws {
        let differ = Differ()
        let first = differ.reconcile(nil, with: Node.page(Text("Body").onDisappearing {}))
        let next = differ.reconcile(first.node, with: Node.page(Text("Body")))
        XCTAssertFalse(next.patch.replace)
        XCTAssertTrue(next.node.events.isEmpty)
        let records = try XCTUnwrap(
            Mirror(reflecting: differ).descendant("pagePhases") as? [Int: Int])
        XCTAssertTrue(records.isEmpty)
    }

    /// A PHASE BEHIND AN ANCHOR WHOSE HANDLER CAPTURES A NEW VALUE RUNS IT UNDER THE SAME ID, the page's events
    /// told nothing.
    func testAPhaseBehindAnAnchorRunsItsNewCaptureUnderOneID() throws {
        let log = Log()
        let renders = Renders()
        let first = renders.render(Node.page(AnchoredPhase(log: log)))
        let appearing = try XCTUnwrap(first.events?[.appearing])
        let count = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)
        XCTAssertTrue(renders.fire(appearing))
        for _ in 0..<2 {
            XCTAssertTrue(renders.fire(count))
            let walked = renders.revisit(changed: Renderer.shared.pendingChanges)
            XCTAssertNil(walked.events, "the handled set stands")
            XCTAssertTrue(renders.fire(appearing))
        }
        XCTAssertEqual(log.entries, ["appeared 0", "appeared 1", "appeared 2"])
    }

    /// A PAGE CONTINUED BY A WALK AGREES WITH THE SAME PAGE DESCRIBED FROM NOTHING.
    func testAContinuedPageAgreesWithItsDescriptionFromNothing() throws {
        let builds = Builds()
        let renders = Renders()
        let page = { Node.page(AnchoredRenaming(builds: builds, other: false).safeAreaInset(edge: .bottom) { Text("Bar") }) }
        let first = renders.render(page())
        let rename = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)
        XCTAssertTrue(renders.fire(rename))
        renders.revisit(changed: Renderer.shared.pendingChanges)

        let whole = renders.renderFromScratch(page())
        XCTAssertEqual(whole.properties["PageElement.title"], .string("Renamed"), "the tree it keeps says the same")
        XCTAssertTrue(renders.revisit(changed: []).isEmpty, "and a walk after says nothing")
    }

    /// A WRITE ONLY AN INSET'S LAYER READS SAYS NOTHING OF THE PAGE: its title, its events stay as they were.
    func testAWriteOnlyAnInsetsLayerReadsSaysNothingOfThePage() throws {
        let renders = Renders()
        let first = renders.render(Node.page(Text("Body").pageTitle("Home").safeAreaInset(edge: .bottom) { Counting() }))
        let count = try XCTUnwrap(first.subtree.lazy.compactMap { $0.events?[.clicked] }.first)
        XCTAssertTrue(renders.fire(count))

        let walked = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(walked.properties.isEmpty, "no page value moved")
        XCTAssertNil(walked.events, "no handler of the page moved")
    }
}

/// A page saying when it is made, by its name.
private struct Created: View {
    let name: String
    @Binding var log: [String]

    var body: some View {
        Text(name).onCreated { log.append("created \(name)") }
    }
}
