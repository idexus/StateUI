// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The gallery's catalog, and the arrangement built from it.
//
// The gallery is a sample app, so nothing here tests the library. What it tests
// is the LIST: every sample reachable by an id of its own, every group complete,
// and a menu row for each. That list is the thing this app will rot through - a
// sample renamed and not renamed everywhere, a group left empty, a card pointing
// at nothing - and none of it is visible until the app is running and someone
// taps the wrong row.
//
// Building the tree is the whole test harness: a gallery window's page produces
// the Node tree the host would be sent, with no renderer, no host and no device
// involved. And WHERE THE GALLERY IS is state on this side - so a move is
// tested by firing the handler a user would touch and reading the boxes it
// wrote, with no acts, no host and nothing to await.

import Foundation
import XCTest
@_spi(Host) @testable import StateUI
@testable import GalleryUI

private extension HostEventUpdate {
    var handlers: [EventKey: Int32] {
        switch self {
        case .replace(let handlers): handlers
        }
    }

    subscript(event: EventKey) -> Int32? { handlers[event] }
}

/// A gallery's navigation of a test's own, so a move can be read back.
///
/// This is the whole reason the navigation tests below are three lines each:
/// `Navigation` is a class of `@State` properties, so a test makes one, hands
/// it to what it builds, and reads each property's state through its `$`.
@MainActor
private struct Place {
    let nav = Navigation()

    var section: Binding<GallerySection> { nav.$section }
    var path: Binding<[Route]> { nav.$path }
    var menu: Binding<Bool> { nav.$menuOpen }
    var presentsPage: Binding<Bool> { nav.$presentsPage }
    var tabs: Binding<[DemoTab]> { nav.$tabs }
    var tab: Binding<DemoTab> { nav.$tab }
    var tabsPath: Binding<[Route]> { nav.$tabsPath }
    var tabsNote: Binding<String> { nav.$tabsNote }
}

/// A sample that FILLS its cell and scrolls itself, which is the shape the
/// page has to carry without a stack in the way.
private struct Filling: SampleContent, ExampleContent {
    static let id = "filling"
    static let title = "Fills its cell"
    static let summary = "A scroller given the whole of the cell."
    static let code = "ScrollView { Text(\"row\") }"
    static let scrolls = false
    static let fills = true

    var body: some View {
        ScrollView {
            Text("row")
        }
    }

    var notes: (any View)? { nil }
}

/// A sample whose example has a half on the host - the shape an interop sample
/// has, without being one, so the second section is guarded on every host.
private struct TwoSided: SampleContent, ExampleContent {
    static let id = "twoSided"
    static let title = "Two sides"
    static let summary = "An example with a half written on the host."
    static let code = "Text(\"row\")"

    static let hostCode = HostCode(in: "the host", listings: [
        HostListing(language: .swift, code: "let row = HostRow()"),
        HostListing(language: .java, code: "Row row = new Row(context);"),
    ])

    var body: some View {
        Text("row")
    }

    var notes: (any View)? { nil }
}

private extension Sample {
    /// Every listing on the sample's page as one text - what a check over all
    /// of a sample's Swift reads.
    var code: String { examples.map(\.code).joined(separator: "\n\n") }
}

/// The headings a tree shows, in order - what a user moving by heading
/// lands on.
@MainActor
private func headings(in node: Node) -> [String] {
    var found: [String] = []

    func walk(_ node: Node) {
        let node = node.built

        if node.properties[.accessibilityHeading] != nil, let text = node.properties["text"]?.string {
            found.append(text)
        }

        node.children.forEach(walk)
    }

    walk(node)
    return found
}

/// How large the heading that says `text` is drawn - zero where there is none.
@MainActor
private func headingSize(_ text: String, in node: Node) -> Double {
    func find(_ node: Node) -> Double? {
        let node = node.built

        if node.properties[.accessibilityHeading] != nil, node.properties["text"]?.string == text {
            return node.properties["fontSize"]?.number ?? 0
        }

        for child in node.children {
            if let size = find(child) { return size }
        }

        return nil
    }

    return find(node) ?? 0
}

/// How many scrollers in a tree move down rather than only across.
@MainActor
private func verticalScrollers(in node: Node) -> Int {
    var count = 0

    func walk(_ node: Node) {
        let node = node.built

        if node.type == "ScrollView",
           node.properties["orientations"] != .enumeration(Orientations.horizontal.rawValue) {
            count += 1
        }

        node.children.forEach(walk)
    }

    walk(node)
    return count
}

/// Everything a tree SAYS, node by node - one string, or the runs one spells.
///
/// A `CodeBlock` colors its snippet with spans under one formatted label, so
/// the visible text is what those runs spell together.
@MainActor
private func shownTexts(in node: Node) -> [String] {
    var said: [String] = []

    func text(_ node: Node) -> String? { node.built.properties["text"]?.string }

    func walk(_ node: Node) {
        let node = node.built

        if node.type == "TextSpans" {
            said.append(node.children.compactMap(text).joined())
        } else if let value = text(node) {
            said.append(value)
        }

        node.children.forEach(walk)
    }

    walk(node)

    return said
}

/// Every row of a menu, by what it says - a row being a button showing content of its own, named by its words.
@MainActor
private func rowTitles(in node: Node) -> [String] {
    var titles: [String] = []

    func walk(_ node: Node) {
        let node = node.built

        if node.events["clicked"] != nil, node.children.contains(where: { $0.type.name == "ControlContent" }),
           let said = node.properties["text"]?.string {
            titles.append(said)
        }

        node.children.forEach(walk)
    }

    walk(node)
    return titles
}

/// The click of the row that says `title`.
@MainActor
private func rowHandler(_ title: String, in node: Node) -> [GatedHandler]? {
    func walk(_ node: Node) -> [GatedHandler]? {
        let node = node.built

        if let click = node.events["clicked"], node.properties["text"]?.string == title {
            return click
        }

        for child in node.children {
            if let hit = walk(child) { return hit }
        }

        return nil
    }

    return walk(node)
}

/// Runs a handler that animates before it acts, answering the host's side of it.
///
/// A card dips before it navigates - `$dip.motionChannel?.move(to:)`, awaited - so firing
/// its tap and reading state at once finds nothing: the handler is suspended on
/// an animation nobody answered. Every command taken is completed through the
/// typed host boundary, and the jobs are drained between them, because the job
/// a resume produces does not exist yet at the moment the completion is
/// reported.
///
/// It also RENDERS, which a movement needs: an animation is a state write, and
/// what carries it is the render the host makes next. A test that only
/// answered acts would leave the handler suspended at its first `move(to:)`
/// for ever.

@MainActor
private func settle(
    _ handlers: [GatedHandler],
    rendering renders: Renders? = nil,
    _ tree: (() -> Node)? = nil
) async {
    _ = HostBoundary.takeActCalls()
    Renderer.shared.start(EventHandlers(handlers))

    // Bounded rather than "until nothing is asked": a handler that asks for
    // ever should fail this test, not hang the suite.
    for _ in 0 ..< 16 {
        var carried = false

        // The render first: what a handler awaits is a movement on a DRIVEN
        // state, and the render is what registers the property it is carried
        // on.
        if let renders, let tree {
            renders.render(tree())
            carried = true
        }

        // AND WHATEVER A DRIVEN STATE IS WAITING ON, which no patch mentions:
        // a movement there is booked against a LANE of the image and answered
        // by the host reading it. Nothing here plays the host, so the arrival
        // is granted.
        for id in Renderer.shared.waiting {
            ReplyBuffer.current = .finished([.bool(true)])

            if Renderer.shared.dispatch(id) {
                carried = true
            }
        }

        let taken = HostBoundary.takeActCalls()

        guard !taken.isEmpty || carried else { break }

        for act in taken {
            guard let id = act.completion else { continue }
            _ = HostBoundary.reply(id, with: [.bool(true)])
        }

        // The job a resume produces DOES NOT EXIST YET when the completion is
        // reported - Swift queues it a moment later - so this waits for work
        // rather than for a length of time. The deadline is a ceiling on a
        // failure, not a delay.
        let deadline = Date().addingTimeInterval(0.5)

        while Date() < deadline {
            if HostBoundary.runJobs() > 0 { break }

            try? await Task.sleep(nanoseconds: 100_000)
        }
    }
}

@MainActor
private func clicked(_ title: String, in node: Node) -> [GatedHandler]? {
    func walk(_ node: Node) -> [GatedHandler]? {
        let node = node.built

        if node.properties["text"]?.string == title, let click = node.events["clicked"] {
            return click
        }

        for child in node.children {
            if let hit = walk(child) { return hit }
        }

        return nil
    }

    return walk(node)
}

/// A differ and the tree it last produced - the same harness StateUITests
/// calls Renders, small enough to repeat rather than share across packages.
@MainActor
private final class Renders {
    private let differ = Differ()
    private var rendered: RenderedNode?

    /// Renders a tree and returns what would have been sent.
    ///
    /// `changed` is what the renderer collects between renders - passed, the
    /// way the renderer passes it on every path, by a test that wrote a state
    /// some view read: a composed view is carried where nothing it read moved.
    @discardableResult
    func render(_ tree: Node, changed: Set<ObjectIdentifier> = []) -> HostPatch {
        let result = differ.reconcile(rendered, with: tree, changed: changed)
        rendered = result.node
        return result.patch
    }

    /// A tree as it stands on screen: rendered, every view reading its frame
    /// told it stands in a room, and described whole again - until no reader
    /// is left untold, as a reader builds its content only once it is told.
    func laid(_ tree: () -> Node, width: Double = 390, height: Double = 800) -> RenderedNode {
        var told: Set<ObjectIdentifier> = []
        render(tree())

        for _ in 0..<3 {
            var untold: [RenderedNode] = []

            func walk(_ node: RenderedNode) {
                let reads = node.shown.contains { $0.property == ViewContract.layoutFrame.token }
                if reads, !told.contains(ObjectIdentifier(node)) { untold.append(node) }
                node.children.forEach(walk)
            }

            rendered.map(walk)
            guard !untold.isEmpty else { break }

            for node in untold {
                for reading in node.shown where reading.property == ViewContract.layoutFrame.token {
                    reading.tell(.numbers([0, 0, width, height, 0, 0, 0, 0]))
                }
                told.insert(ObjectIdentifier(node))
            }
            HostBoundary.frameApplied(at: 0)

            rendered = differ.reconcile(rendered, with: tree(), describeAll: true).node
        }

        return rendered!
    }

    /// The walk a write takes when every cause named the state it wrote -
    /// nothing is built afresh, and only the views whose reads moved are
    /// described again. What the renderer takes for an ordinary write.
    @discardableResult
    func revisit(changed: Set<ObjectIdentifier>) -> HostPatch {
        let result = differ.revisit(rendered!, changed: changed)
        rendered = result.node
        return result.patch
    }

    /// How many times each composed view's element has been described, by the
    /// view's own NAME - what says which views a write actually rebuilt.
    ///
    /// By the name alone, because a qualified name says more than the name in
    /// two ways that both move: a type declared `private` in a file carries
    /// the file's ADDRESS - `GalleryUI.(unknown context at $11132db3c).Caption`
    /// - and a GENERIC one carries its arguments, dots and all
    /// - `StateUI.CarouselView<Swift.Array<GalleryUI.SampleGroup>, Swift.String>`,
    /// whose last dotted part is `String>`. So the arguments are cut off first
    /// and the last part of what is left is the name.
    var builds: [String: Int] {
        var counted: [String: Int] = [:]

        func walk(_ node: RenderedNode) {
            for view in node.views {
                let bare = view.type.name.prefix { $0 != "<" }
                let name = String(bare.split(separator: ".").last ?? "")
                counted[name] = max(counted[name] ?? 0, node.builds)
            }

            node.children.forEach(walk)
        }

        rendered.map(walk)
        return counted
    }

    /// How many times each composed view named `name` has been described, one
    /// number a view, in the tree's order.
    func builds(of name: String) -> [Int] {
        var counted: [Int] = []

        func walk(_ node: RenderedNode) {
            for view in node.views where view.type.name.split(separator: ".").last.map(String.init) == name {
                counted.append(node.builds)
            }

            node.children.forEach(walk)
        }

        rendered.map(walk)
        return counted
    }

    /// The closure an id refers to - the DIFFER's own, whose assigned controls
    /// the render filled. A closure walked off a freshly built tree is a
    /// different one: every build makes new values, and a handle is
    /// pinned where the tree was rendered.
    func handler(_ id: Int) -> EventHandlers? {
        differ.handler(id)
    }

    /// Resolves a handler id carried by the typed host contract.
    func handler(_ id: Int32) -> EventHandlers? {
        handler(Int(id))
    }

    /// Runs the closure an id refers to, the way a dispatched event does.
    @discardableResult
    func fire(_ id: Int, with payload: [MemberValue] = []) -> Bool {
        guard let registration = differ.handler(id) else { return false }

        EventBuffer.current = payload
        Renderer.shared.start(registration)
        return true
    }

    /// Runs a handler id carried by the typed host contract.
    @discardableResult
    func fire(_ id: Int32, with payload: [MemberValue] = []) -> Bool {
        fire(Int(id), with: payload)
    }
}

/// A sample's code with its `//` comments taken off, so a word written ABOUT
/// the example is not read as a word the example runs.
///
/// - Parameter code: A sample's `code` block.
/// - Returns: The same text with everything after a `//` removed, line by line.
private func stripComments(from code: String) -> String {
    code
        .split(separator: "\n", omittingEmptySubsequences: false)
        .map { line -> Substring in
            guard let marker = line.range(of: "//") else { return line }

            return line[line.startIndex ..< marker.lowerBound]
        }
        .joined(separator: "\n")
}

/// Every `$name` written on its own in a snippet - the binding it lends.
///
/// A `$` after a dot (`nav.$menuOpen`) or inside a word is NOT one of these: the
/// first projects a property of something already declared, and the second is
/// part of a name. `$0` is a closure's argument and has no declaration to find,
/// so an identifier must start with a letter to count.
///
/// - Parameter code: A sample's `code`, comments already off.
/// - Returns: The names, without their `$`.
private func bareProjections(in code: String) -> Set<String> {
    var found: Set<String> = []
    var previous: Character = " "
    let characters = Array(code)
    var index = 0

    while index < characters.count {
        let character = characters[index]

        if character == "$", previous != ".", !previous.isLetter, !previous.isNumber,
           previous != "_" {
            var name = ""
            var scan = index + 1

            while scan < characters.count,
                  characters[scan].isLetter || characters[scan].isNumber
                    || characters[scan] == "_" {
                name.append(characters[scan])
                scan += 1
            }

            if let first = name.first, first.isLetter || first == "_" { found.insert(name) }
        }

        previous = character
        index += 1
    }

    return found
}

@MainActor
final class CatalogTests: XCTestCase {
    /// A catalog the way the application makes one, over a test's own boxes.
    private func catalog(
        _ nav: Navigation = Place().nav,
        bar: WindowBarState = WindowBarState()
    ) -> Catalog {
        Catalog(nav: nav, appearance: SessionAppearance(), bar: bar, log: WindowLog(), editors: WindowEditors())
    }

    /// The gallery's main page over a given place - where the arrangement is
    /// declared, so this is what a test asks for a detail page.
    private func mainPage(
        _ nav: Navigation,
        bar: WindowBarState = WindowBarState()
    ) -> MainPage {
        MainPage(catalog: catalog(nav, bar: bar),
                   nav: nav,
                   appearance: SessionAppearance(),
                   log: WindowLog(),
                   bar: bar)
    }

    /// The window showing `page` as the host is first told about it: registered as an
    /// application of one window and rendered as a complete typed host patch -
    /// which is where what `.onCreated` writes into a session lands: the title
    /// bar, every page's title.
    private func firstPatch(_ page: MainPage) -> HostPatch {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.setApplication(OneWindow(page: page))

        return HostBoundary.render(baseline: 0).root
            .children[0].children[0]
    }

    /// A property of a typed host patch.
    private func property(_ node: HostPatch, _ key: PropertyKey) -> MemberValue? {
        node.properties[key]
    }

    /// EVERY SAMPLE'S NOTES LOOK ALIKE: each of their texts small and in the subtle color, whoever wrote it.
    func testEverySamplesNotesLookAlike() {
        func texts(_ node: Node) -> [Node] { (node.type == .text ? [node] : []) + node.children.flatMap(texts) }
        var look = Text("").font(.size(12)).textColor(Palette.subtle).node.properties
        look["text"] = nil
        XCTAssertGreaterThanOrEqual(look.count, 2, "a size and a color")
        var (looked, odd) = (0, [String]())
        for sample in catalog().groups.flatMap(\.samples) {
            for (place, example) in sample.examples.enumerated() {
                guard let notes = example.notes else { continue }
                for text in texts(AnyView(notes).node) {
                    looked += 1
                    let wears = look.allSatisfy { text.properties[$0.key] == $0.value }
                    if !wears { odd.append("\(sample.id), example \(place + 1)") }
                }
            }
        }
        XCTAssertGreaterThan(looked, 50, "the notes were read")
        XCTAssertEqual(odd, [])
    }

    // MARK: - The list

    func testEverySampleIsReachableByAnIdOfItsOwn() {
        let catalog = catalog()
        var seen: Set<String> = []

        for group in catalog.groups {
            for sample in group.samples {
                XCTAssertTrue(seen.insert(sample.id).inserted,
                              "two samples answer to \"\(sample.id)\"")

                // The id is what a card sends and what the route quotes back.
                XCTAssertEqual(catalog.sample(id: sample.id)?.title, sample.title)
            }
        }

        XCTAssertEqual(seen.count, catalog.sampleCount(on: Device()))
        XCTAssertNil(catalog.sample(id: "nothing-called-this"))
    }

    /// A sample a device cannot show is not LISTED there. The catalog still
    /// carries it - the route reaches the page on any device - what the
    /// formFactor steers is the group page, the count and the "Surprise me" pick.
    /// An UNKNOWN formFactor lists everything, which is why this headless test -
    /// and every other one here - sees the whole catalog.
    func testASampleADeviceCannotShowIsNotListedThere() throws {
        let catalog = catalog()

        // A second window needs somewhere to put it, which a desktop and an
        // iPad have and a phone never will.
        let notOnAPhone: Set<String> = ["multi-window", "window-editors", "scenes", "pointer"]

        for id in notOnAPhone {
            let sample = try XCTUnwrap(catalog.sample(id: id))

            XCTAssertTrue(sample.isShown(on: Self.device(.desktop)), "\(id) is hidden on a desktop")
            XCTAssertTrue(sample.isShown(on: Self.device(.tablet)), "\(id) is hidden on a tablet")
            XCTAssertFalse(sample.isShown(on: Self.device(.phone)), "\(id) is listed on a phone")
            XCTAssertTrue(sample.isShown(on: Device()), "a headless test sees everything")
        }

        // Every OTHER sample is everywhere: hiding is the exception, and one
        // hidden by accident would simply vanish from a phone with no test
        // the wiser.
        let hidden = notOnAPhone.union(["window", "tooltip", "windowClosing", "pullToRefresh", "map"])

        for group in catalog.groups {
            for other in group.samples where !hidden.contains(other.id) {
                XCTAssertTrue(other.isShown(on: Self.device(.phone)),
                              "\(other.id) is hidden on a phone")
            }
        }
    }

    /// The Map sample draws its map on the Web only in a build with the Gallery's trait `WebMap`, as the map runs its
    /// provider's script in the page: the Web head hands the trait on only when a build enables it, no manifest
    /// enables a trait by default, and the sample builds its `Map` in one place, outside `#if WEB && !WEBMAP`, whose
    /// words stand in its place. A head handing it on unasked would give the page the Gallery publishes another
    /// site's code, with every other test green.
    func testTheWebDrawsTheMapOnlyWithItsTrait() throws {
        func text(_ relative: String) throws -> String {
            try String(contentsOf: GallerySources.gallery.appendingPathComponent(relative), encoding: .utf8)
        }
        let code = { (text: String) in text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n") }

        let head = code(try text("Platforms/Web/Package.swift"))
        let handedOn = ".trait(name: \"WebMap\", condition: .when(traits: [\"WebMap\"]))"
        XCTAssertTrue(head.contains(handedOn), "the Web head does not hand WebMap on under its own trait")
        let unasked = head.replacingOccurrences(of: handedOn, with: "").replacingOccurrences(of: "Trait(name: \"WebMap\")", with: "")
        XCTAssertFalse(unasked.contains("\"WebMap\""), "the Web head enables WebMap where no build asked for it")
        for manifest in ["Package.swift", "Platforms/Web/Package.swift"] {
            XCTAssertFalse(code(try text(manifest)).contains(".default("), "\(manifest) enables a trait by default")
        }

        let sample = try text("Sources/Samples/Media/MapSample.swift")
        XCTAssertEqual(sample.components(separatedBy: "Map(region:").count - 1, 1, "the map is built in more places than one")
        let apart = sample.components(separatedBy: "#if WEB && !WEBMAP")
        XCTAssertEqual(apart.count, 2, "the sample does not set the map apart on the Web without its trait")
        let branches = (apart.last ?? "").components(separatedBy: "#endif")[0].components(separatedBy: "#else")
        XCTAssertEqual(branches.count, 2, "the sample's condition has no other branch")
        XCTAssertFalse(branches[0].contains("Map(region:"), "the map is built on the Web without its trait")
        XCTAssertTrue(branches.last?.contains("Map(region:") == true, "the map is built outside its condition")
    }

    /// A sample showing a fact of the device - its display, its network, its battery - is listed only where the host
    /// reports that fact: where it says nothing, the page would show nothing but placeholders.
    func testASampleOfAFactTheHostDoesNotReportIsNotListed() throws {
        let catalog = catalog()
        let silent = Device(info: DeviceInfo(formFactor: .desktop))

        for id in ["deviceDisplay", "connectivity", "battery"] {
            let sample = try XCTUnwrap(catalog.sample(id: id))
            XCTAssertTrue(sample.isShown(on: Self.device(.desktop)), "\(id) is hidden where the host reports it")
            XCTAssertFalse(sample.isShown(on: silent), "\(id) is listed where the host says nothing of it")
        }
        XCTAssertTrue(try XCTUnwrap(catalog.sample(id: "deviceInfo")).isShown(on: silent), "a sample of no such fact")
    }

    /// A sample of what a host may not honor is listed where it does: the Window sample where the host sizes a
    /// window - not where the system or the browser does - the Tooltip sample where the host shows tooltips, and the
    /// Map sample where the platform has a map or the gallery registers its own.
    func testASampleOfWhatAHostMayNotHonorIsListedWhereItDoes() throws {
        let honoring = [
            "window": HostRealizedMember(element: "Window", owner: "Window", member: "width"),
            "tooltip": HostRealizedMember(element: "Button", owner: "VisualElement", member: "tooltip"),
            "map": HostRealizedMember(element: "Map", owner: "Map", member: "moveToRegion"),
        ]
        defer { HostBoundary.setRealization(HostRealization()) }

        for (id, member) in honoring.sorted(by: { $0.key < $1.key }) {
            let sample = try XCTUnwrap(catalog().sample(id: id))
            HostBoundary.setRealization(HostRealization())
            XCTAssertFalse(sample.isShown(on: Self.device(.desktop)), "\(id) listed where the host does not honor it")
            XCTAssertFalse(sample.isShown(on: Self.device(.phone)), "\(id) listed on a phone that does not")

            HostBoundary.setRealization(HostRealization(members: [member]))
            XCTAssertTrue(sample.isShown(on: Self.device(.desktop)), "\(id) hidden where the host honors it")
            XCTAssertTrue(sample.isShown(on: Device()), "a headless test sees everything")
        }
    }

    func testWindowOffersOnlyActionsItsHostHonors() {
        let form = StandardEnvironment.device.info.formFactor
        StandardEnvironment.device.info.formFactor = .desktop
        defer {
            StandardEnvironment.device.info.formFactor = form
            HostBoundary.setRealization(HostRealization())
        }
        let optional = ["Move to 80, 80", "Can maximize", "Can minimize", "At most 1200 × 900"]
        func offers(_ capabilities: [String]) -> [String] {
            let members = (["width", "height", "title"] + capabilities).map {
                HostRealizedMember(element: "Window", owner: "Window", member: $0)
            }
            HostBoundary.setRealization(HostRealization(members: Set(members)))
            let labels = shownTexts(in: WindowSample().node)
            XCTAssertTrue(labels.contains("Rename"))
            XCTAssertTrue(labels.contains("900 × 650"))
            return labels.filter(optional.contains)
        }
        XCTAssertEqual(offers([]), [])
        XCTAssertEqual(offers(["x", "maximumHeight", "isMinimizable"]), ["Can minimize"])
        XCTAssertEqual(offers(["x", "y", "isMaximizable", "isMinimizable", "maximumWidth", "maximumHeight"]), optional)
    }

    /// The gallery's `Resources/Images`, found from this file whichever way its platform writes a path.
    private static let pictures: URL = {
        var folder = URL(fileURLWithPath: #filePath)
        for _ in 0..<3 { folder.deleteLastPathComponent() }
        return folder.appendingPathComponent("Resources").appendingPathComponent("Images")
    }()

    /// A device of `formFactor` whose host reports its display, its network and its battery.
    private static func device(_ formFactor: FormFactor) -> Device {
        Device(
            info: DeviceInfo(formFactor: formFactor), display: DeviceDisplay(width: 1440, height: 900),
            battery: Battery(state: .charging), connectivity: Connectivity(networkAccess: .internet))
    }

    func testEveryGroupIsWrittenOutInFull() {
        var routes: Set<String> = []

        for group in catalog().groups {
            XCTAssertFalse(group.samples.isEmpty, "\(group.title) has no samples")
            XCTAssertFalse(group.title.isEmpty)
            XCTAssertFalse(group.summary.isEmpty)

            // The catalog asks for the runtime PNG name produced from the SVG
            // source. Each icon has a dark file beside it, named after it, because
            // one fill cannot remain legible on both surfaces - and no code names
            // that file, so a missing or misnamed one would show nowhere but here.
            XCTAssertTrue(group.icon.file.hasSuffix(".png"), "\(group.title): \(group.icon.file)")
            let dark = String(group.icon.file.dropLast(4)) + "_dark"
            XCTAssertTrue(
                [".png", ".svg"].contains {
                    FileManager.default.fileExists(atPath: Self.pictures.appendingPathComponent(dark + $0).path)
                },
                "\(group.title) has no dark file \(dark) in Resources/Images")

            XCTAssertTrue(routes.insert(group.route).inserted,
                          "two groups answer to //\(group.route)")
        }
    }

    /// A page names its examples by place: "Example" for a sample of one,
    /// "Example 1", "Example 2" and on for a sample of several - which is also
    /// what the tabs of a held one say, beside "In Code".
    func testEveryExampleIsNamedByItsPlace() throws {
        let one = try XCTUnwrap(catalog().sample(id: ButtonSample.id))
        let two = try XCTUnwrap(catalog().sample(id: WebViewSample.id))

        XCTAssertEqual(one.name(ofExample: 0), "Example")
        XCTAssertEqual(two.examples.indices.map(two.name(ofExample:)), ["Example 1", "Example 2"])
        XCTAssertEqual(two.tabs.map(two.caption(of:)), ["Example 1", "Example 2", "In Code"])
    }

    /// A scrolling page shows each example, then its notes, then its Swift -
    /// among several, under the example's name, drawn larger than the
    /// sections it heads. The notes sit in no scroller of their own and a
    /// listing moves only across, so the page's scroller is the one thing that
    /// moves down.
    func testAScrollingPageShowsEachExampleThenItsNotesThenItsSwift() throws {
        let sample = try XCTUnwrap(catalog().sample(id: TwoLayersSample.id))
        let page = SamplePage(sample: sample, nav: Place().nav).node.built

        XCTAssertEqual(headings(in: page), [
            "Example 1", "Notes", "In Swift",
            "Example 2", "Notes", "In Swift",
        ])
        XCTAssertGreaterThan(
            headingSize("Example 1", in: page), headingSize("Notes", in: page),
            "an example's name heads its group, above the sections under it")
        XCTAssertEqual(verticalScrollers(in: page), 1, "a scroller inside the page's scroller")
    }

    /// An example with a half on the host shows it after its Swift, a section
    /// per language, each headed by the host and the language - on the
    /// scrolling page and on a held sample's code tab alike.
    ///
    /// This is the guard that was missing: the section was taken out and every
    /// suite stayed green, because nothing here asked whether the page drew
    /// it. An example with one half still draws one section, which is the
    /// other half of the same question.
    func testAnExamplesHostHalfIsShownUnderItsOwnHeading() {
        let sample = Sample(TwoSided())

        let page = SamplePage(sample: sample, nav: Place().nav).node.built
        XCTAssertEqual(headings(in: page), ["Example", "In Swift", "In the host - Swift", "In the host - Java"])

        let tab = SampleTabPage(sample: sample, tab: .code, nav: Place().nav).node.built
        XCTAssertEqual(headings(in: tab), ["In Swift", "In the host - Swift", "In the host - Java"])

        let plain = SamplePage(sample: Sample(Filling()), nav: Place().nav).node.built
        XCTAssertEqual(
            headings(in: plain), ["Example", "In Swift"],
            "an example written in Swift alone draws no second section")
    }


    #if APPKIT || UIKIT || ANDROID || WINUI || GTK
    /// Every example of this host's interop group shows both halves, named by
    /// what they ARE: the application's half "In StateUI", and the host's in
    /// each language it is written in - its Swift first, then the relay
    /// beneath it where the host has one. Nothing else in the gallery asks
    /// that, so a section lost here would show up nowhere else.
    func testEveryInteropExampleShowsBothHalves() throws {
        let interop = try XCTUnwrap(catalog().groups.first { $0.route == InteropHost.key + "Interop" })

        XCTAssertFalse(interop.samples.isEmpty, "the group lists nothing")

        for sample in interop.samples {
            for (index, example) in sample.examples.enumerated() {
                let where_ = "\(sample.id) example \(index + 1)"
                let languages = example.hostCode.listings.map(\.language)

                XCTAssertEqual(example.codeHeading, "In StateUI", "\(where_) heads its own code")
                XCTAssertEqual(example.hostCode.host, InteropHost.name, "\(where_) names its host")
                XCTAssertEqual(languages.first, .swift, "\(where_) shows the host's Swift first")
                if let relay = InteropHost.relay {
                    XCTAssertTrue(languages.contains(relay), "\(where_) shows no \(relay.name) beneath the host")
                }
                XCTAssertTrue(example.hostCode.listings.allSatisfy { !$0.code.isEmpty }, "\(where_) shows an empty listing")
            }
        }
    }
    #endif

    /// A held sample's code tab is one scroller: each example's name, then its
    /// notes and its Swift, in turn - the notes in no scroller of their own.
    func testAHeldSamplesCodeTabGivesEachExamplesNotesThenItsSwift() throws {
        let sample = try XCTUnwrap(catalog().sample(id: WebViewSample.id))
        let tab = SampleTabPage(sample: sample, tab: .code, nav: Place().nav).node.built

        XCTAssertEqual(headings(in: tab), [
            "Example 1", "Notes", "In Swift",
            "Example 2", "Notes", "In Swift",
        ])
        XCTAssertGreaterThan(headingSize("Example 1", in: tab), headingSize("Notes", in: tab))
        XCTAssertEqual(verticalScrollers(in: tab), 1, "a scroller inside the tab's scroller")
    }

    /// A listing is one example's Swift, whole. Nothing cuts it into sections
    /// under headings of its own: a second thing to show is a second example.
    func testNoListingIsCutIntoSections() {
        for group in catalog().groups {
            for sample in group.samples {
                for example in sample.examples {
                    let marked = example.code.split(separator: "\n").contains {
                        $0.trimmingCharacters(in: .whitespaces).hasPrefix("// -- ")
                    }

                    XCTAssertFalse(marked, "\(sample.id) cuts a listing with a `// -- ` marker")
                }
            }
        }
    }

    /// A code listing owns only horizontal overflow. The sample page owns its
    /// vertical viewport, including a wheel gesture made above the listing.
    func testACodeBlockScrollsOnlyAcrossThePage() {
        let block = CodeBlock("let value = aVeryLongExpression()").node.built
        var scrollers: [Node] = []

        func walk(_ node: Node) {
            let node = node.built
            if node.type == "ScrollView" { scrollers.append(node) }
            node.children.forEach(walk)
        }

        walk(block)

        XCTAssertEqual(scrollers.count, 1)
        XCTAssertEqual(
            scrollers.first?.properties["orientations"],
            .enumeration(Orientations.horizontal.rawValue))
        XCTAssertEqual(
            scrollers.first?.properties["verticalScrollIndicator"],
            .enumeration(ScrollIndicatorVisibility.never.rawValue))
        XCTAssertNil(scrollers.first?.properties["horizontalScrollIndicator"])
    }

    /// A sample with no summary or no code is half-written, and looks finished.
    func testEverySampleSaysWhatItIsAndHowItIsWritten() {
        for group in catalog().groups {
            for sample in group.samples {
                XCTAssertFalse(sample.title.isEmpty, "\(sample.id) has no title")
                XCTAssertFalse(sample.summary.isEmpty, "\(sample.id) has no summary")
                XCTAssertFalse(sample.examples.isEmpty, "\(sample.id) shows no example")

                // Every example is a view like any other, has to describe
                // itself without being on a page, and shows the code that
                // wrote it.
                for (index, example) in sample.examples.enumerated() {
                    XCTAssertFalse(example.code.isEmpty, "\(sample.id) example \(index + 1) shows no code")
                    XCTAssertFalse(example.view.node.built.type.name.isEmpty)
                }
            }
        }
    }

    /// A snippet that PLACES a child in a grid has to show the grid.
    ///
    /// `.gridRow(1)` on a top-level view is the shape a sample falls into when
    /// its code is copied out of a `content` that wraps everything in a `Grid`:
    /// the placement comes along and the container does not, so the pasted
    /// example does not describe the layout it claims to show.
    func testEverySamplesCodeShowsTheGridItPlacesChildrenIn() {
        let placements = ["gridRow(", "gridColumn(", "gridRowSpan(", "gridColumnSpan("]

        for group in catalog().groups {
            for sample in group.samples {
                for code in sample.examples.map(\.code)
                where placements.contains(where: { code.contains(".\($0)") }) {
                    XCTAssertTrue(
                        code.contains("Grid {") || code.contains("Grid("),
                        "\(sample.id) places a child with .gridRow or .gridColumn and shows no "
                        + "Grid around it - pasted back, that does not compile")
                }
            }
        }
    }

    /// A snippet that LENDS a binding has to declare what it is lending.
    ///
    /// `Toggle($listsHiddenRow).kind(.switch)` with no `listsHiddenRow` above it reads as
    /// working code and answers "cannot find it in scope" the moment anybody
    /// tries it. Only a BARE `$name` is checked: `nav.$menuOpen` projects a
    /// property of a value that is declared, and demanding a declaration for
    /// that would push app-level plumbing back into snippets that are better
    /// without it.
    func testEverySamplesCodeDeclaresTheBindingsItLends() {
        for group in catalog().groups {
            for sample in group.samples {
                for code in sample.examples.map({ stripComments(from: $0.code) }) {
                    for name in bareProjections(in: code) {
                        XCTAssertTrue(
                            code.contains("var \(name)") || code.contains("let \(name)"),
                            "\(sample.id) lends $\(name) and never declares it - pasted back, "
                            + "that does not compile")
                    }
                }
            }
        }
    }

    /// A READING IS TAKEN WHERE THE REBUILD IS, AND THE LISTING SHOWS IT -
    /// the gallery's own rule.
    ///
    /// `DebugInfoLabel()` answers about the closure it is WRITTEN in, so where
    /// it sits is the whole of what it measures: one inside a container's
    /// braces counts that container, and one outside them counts a description
    /// that a read deeper down never reaches. A user looking at the example
    /// therefore has to be able to see the place, which is what the `code`
    /// listing is - so the two are held to the same number here.
    ///
    /// Nothing adds a reading from outside. A count the PAGE took would stand
    /// still while a sample's state moved, and one a wrapper took would name
    /// every piece of the sample's state through itself; both were tried.
    func testEveryReadingASampleTakesIsShownInItsListing() throws {
        let samples = catalog().groups.flatMap(\.samples)
        var read = 0

        for (path, text) in try gallerySources() {
            guard let id = declaredId(in: text),
                  let sample = samples.first(where: { $0.id == id }) else { continue }

            read += 1

            // The listing is cut from the file's own code, so every reading the
            // file takes stands in it.
            let shown = occurrences(of: "DebugInfoLabel()", in: sample.code)
            let taken = occurrences(of: "DebugInfoLabel()", in: text)

            XCTAssertEqual(
                taken, shown,
                "\(path) takes \(taken) build readings and shows \(shown) in its code - "
                + "a reading whose place a user cannot see says nothing about what "
                + "is being measured")
        }

        XCTAssertGreaterThan(read, 68, "the scan read almost nothing")
    }

    /// An example that FILLS reaches the cell it is given.
    ///
    /// A held page hands its example a star row, and everything between that
    /// row and the example has to pass the height on. A STACK does not: it
    /// gives a child the length the child asks for, and a scroller asked how
    /// long it wants to be answers with the whole of its content - so a list
    /// under one is laid out as long as its run, spills off the page and has
    /// nothing left to scroll - a thousand-row list is measured at its whole
    /// run and describes every row of it. What carries such an example
    /// is therefore a GRID, whose one implicit row IS the cell.
    func testAFillingExampleRidesAGridRatherThanAStack() throws {
        let page = SampleTabPage(sample: Sample(Filling()), tab: .example(0), nav: Place().nav).node
        var carriers: [String] = []

        // The chain from the box the page draws around a part down to the
        // scroller inside it: a stack anywhere along it is the defect.
        func walk(_ node: Node, within: [String]?) {
            let node = node.built
            let name = node.type.name
            let inside = within ?? (name == "ZStack" ? [] : nil)

            if name == "ScrollView", let inside {
                carriers = inside
            }

            node.children.forEach { walk($0, within: inside.map { $0 + [name] }) }
        }

        walk(page, within: nil)

        XCTAssertFalse(carriers.isEmpty, "the page draws no box around the example")

        XCTAssertFalse(
            carriers.contains { $0 == "VStack" || $0 == "HStack" },
            "a filling example hangs under \(carriers) - a stack gives a child the "
            + "height it asks for, and a scroller asks for the whole of its content")
    }

    func testSplitViewHighlightsOnlyTheDragAndAFocusedDividerStaysQuiet() throws {
        let accent = Renders().render(Rectangle().fill(Color.accent).node).properties[FilledShapeContract.fill.token]
        let renders = Renders()
        let initial = renders.render(SplitViewSample().node)
        let handler = try XCTUnwrap(eventId(SplitDividerContract.contextChanged.token, in: initial))
        func fill(in patch: HostPatch) -> MemberValue? {
            patch.properties[FilledShapeContract.fill.token] ?? patch.children.lazy.compactMap { fill(in: $0) }.first
        }
        func report(resizing: Bool, hovered: Bool = false) -> MemberValue? {
            let context = SplitDividerContext(orientation: .vertical, isHovered: hovered, isFocused: true,
                isResizing: resizing, isRevealed: true, isAdjustable: true)
            XCTAssertTrue(renders.fire(handler, with: [context.memberValue]))
            return fill(in: renders.revisit(changed: Renderer.shared.pendingChanges))
        }
        XCTAssertEqual(report(resizing: true), accent, "the dots in the accent while dragged")
        XCTAssertNotEqual(report(resizing: false), accent, "quiet once let go, focused or not")
        XCTAssertEqual(report(resizing: false, hovered: true), accent, "the accent under the pointer")
    }

    /// An example shows no paragraphs: its words are declared as `notes`.
    ///
    /// The example is what a user tries; the words about it sit under
    /// "Notes", where there is room for them - on a held page, whose one screen
    /// the example needs for itself, on the code tab.
    ///
    /// What tells the two apart is LENGTH. An example says short things - a
    /// caption on a box, a reading it writes as it runs, "Tapped 3 time(s)",
    /// one line saying what to try - while a paragraph runs to several times
    /// this bound.
    func testAnExampleKeepsItsParagraphsInItsNotes() {
        // The longest an example's text may be.
        let bound = 100

        for group in catalog().groups {
            for sample in group.samples {
                for example in sample.examples {
                    for said in shownTexts(in: example.view.node.built) where said.count > bound {
                        XCTFail("\(sample.id) explains itself inside the example - "
                                + "\"\(said.prefix(60))...\" - and the words belong in `notes`")
                    }
                }
            }
        }
    }

    /// A summary is one short line: the card's second line and the page's
    /// first. Anything longer is an explanation, which belongs in the notes.
    func testEverySummaryIsOneShortLine() {
        for group in catalog().groups {
            for sample in group.samples {
                XCTAssertLessThanOrEqual(
                    sample.summary.count, 100,
                    "\(sample.id)'s summary runs to \(sample.summary.count) characters")
            }
        }
    }

    /// A sample whose examples hold the page still is shown as tabs - the
    /// window's own - one per example, then the code, each named and pictured.
    /// A sample that scrolls is one page.
    func testAHeldSampleIsShownAsTabs() throws {
        let held = try XCTUnwrap(catalog().groups.first { $0.route == "gestures" }?.samples.first)
        let scrolling = try XCTUnwrap(catalog().groups.flatMap(\.samples).first { $0.scrolls })

        XCTAssertEqual(SamplePage.shown(held, nav: Place().nav).node.type, .tabView)
        XCTAssertEqual(
            SamplePage.shown(scrolling, nav: Place().nav).node.composed?.viewType.name,
            String(reflecting: SamplePage.self))
        XCTAssertEqual(held.tabs, [.example(0), .code])
        XCTAssertEqual(held.tabs.map(held.caption(of:)), ["Example", "In Code"])
        XCTAssertEqual(held.tabs.map(held.icon(of:)), [
            "tab_example.png",
            "tab_code.png",
        ])
    }

    // MARK: - The arrangement built from it

    /// The gallery opens on its run of group cards: the home page is the root
    /// of the main stack in the home section. How a card opens its group is
    /// `testTheHomePagesGalleryAnswersATap`.
    func testTheGalleryOpensOnItsRunOfGroupCards() {
        let place = Place()

        XCTAssertEqual(place.section.wrappedValue, .home)
        XCTAssertEqual(mainPage(place.nav).root().node.composed?.viewType.name, String(reflecting: HomePage.self))
    }

    /// The gallery is a menu over a stack, and both halves are pages.
    ///
    /// Every structural claim the rest of this app rests on: the sidebar view holds
    /// two children wearing the identity of their halves, its bars clear
    /// until the Appearance sample chooses otherwise, the pane has a native
    /// title, and the detail is a stack that opens on its root alone.
    func testTheWindowIsAMenuOverAStack() throws {
        let gallery = try XCTUnwrap(GalleryScene().declaredWindows.opening)
        let window = Node.window(showing: { gallery.page(nil, nil) }, session: WindowSession()).built

        XCTAssertEqual(window.type, "Window")

        let split = try XCTUnwrap(window.children.first)

        XCTAssertEqual(split.type, "SidebarView")
        XCTAssertEqual(split.properties["showsSidebar"], .bool(false))
        XCTAssertEqual(split.properties["barBackground"], Color.transparent.memberValue,
                       "both panes' bars clear, what stands behind them showing")
        XCTAssertEqual(split.properties["barForegroundColor"], Palette.text.memberValue)
        XCTAssertNotNil(split.events["showsSidebarChanged"],
                        "a native presentation change would not reach the binding")

        XCTAssertEqual(split.children.compactMap { $0.id }, ["sidebar", "detail"], "the two halves")
        XCTAssertEqual(split.children.filter { $0.type == "ToolbarGroup" }.count, 1,
                       "then the gallery's own actions, for every page of its detail")
        XCTAssertEqual(split.children.map(\.type).filter { $0 == .overlay || $0 == .menuBar }, [.overlay],
                       "and its notice; a menu stands only where a sample declares one")

        let pane = try XCTUnwrap(split.children.first).built

        XCTAssertEqual(pane.type, "Page")

        // The pane's title is its session's, written as the pane comes in, so
        // it is in the complete patch that brings the pane to the host.
        let first = firstPatch(mainPage(Place().nav))
        let shownPane = try XCTUnwrap(first.children.first?.children.first)

        XCTAssertEqual(shownPane.type, "Page")
        XCTAssertNotNil(property(shownPane, PageElementContract.title.token), "the sidebar pane has no native title")

        func footLabels(_ view: HostPatch) -> [HostPatch] {
            if view.type == .toolbarGroup, view.properties[.barEdge] == ToolbarEdge.bottom.memberValue {
                XCTAssertEqual(view.properties[.hidesWithSidebar], .bool(true),
                               "a hidden sidebar leaves the detail's bar to its sample")
                return view.children.filter { $0.type == .toolbarLabel }
            }
            return view.children.flatMap(footLabels)
        }
        let labels = footLabels(shownPane)
        XCTAssertTrue(labels.contains { $0.properties[.text]?.string?.contains("StateUI") == true },
                      "the sidebar status uses the same bottom toolbar as the detail")

        let detail = split.children[1].built

        XCTAssertEqual(detail.type, "NavigationStack")
        XCTAssertNotNil(detail.events["popped"], "a back gesture would not reach the path")
        XCTAssertEqual(detail.children.count, 1, "the stack opens on its root alone")
    }

    /// The gallery's own window exercises the native size and operation policy
    /// while leaving placement to the platform - and no maximum, so maximized
    /// it fills the largest screen.
    func testTheMainWindowCarriesItsNativePropertyPolicy() {
        let shown = firstPatch(mainPage(Place().nav))

        XCTAssertEqual(property(shown, WindowContract.title.token), .string("StateUI Gallery"))
        XCTAssertEqual(property(shown, WindowContract.width.token), .number(1_100))
        XCTAssertEqual(property(shown, WindowContract.height.token), .number(800))
        XCTAssertEqual(property(shown, WindowContract.minimumWidth.token), .number(700))
        XCTAssertEqual(property(shown, WindowContract.minimumHeight.token), .number(500))
        XCTAssertNil(property(shown, WindowContract.maximumWidth.token))
        XCTAssertNil(property(shown, WindowContract.maximumHeight.token))
        XCTAssertEqual(property(shown, .isMaximizable), .bool(true))
        XCTAssertEqual(property(shown, .isMinimizable), .bool(true))
        XCTAssertNil(property(shown, .x))
        XCTAssertNil(property(shown, .y))
    }

    /// The window's bar, on every device: the menu's page names the gallery -
    /// its name and mark - and "Surprise me" stands among the gallery's
    /// actions while the Window bar sample says so.
    func testTheWindowDeclaresItsBar() throws {
        let state = WindowBarState()
        let quiet = firstPatch(mainPage(Place().nav, bar: state))
        let split = try XCTUnwrap(quiet.children.first)
        let menu = try XCTUnwrap(split.children.first)

        XCTAssertEqual(split.type, .sidebarView)
        XCTAssertEqual(menu.type, .page)
        XCTAssertEqual(property(menu, PageElementContract.title.token), .string("StateUI"))
        XCTAssertEqual(property(menu, .icon), .string("stateui_mark.png"))
        XCTAssertFalse(actions(on: split).contains("Surprise me"), "no action until the sample asks for one")

        state.showsSurprise = true
        let asked = firstPatch(mainPage(Place().nav, bar: state))
        let declaring = try XCTUnwrap(asked.children.first)
        XCTAssertTrue(actions(on: declaring).contains("Surprise me"))
    }

    /// And what is presented over all of it: a sheet the sidebar view
    /// declares, holding nothing until the state says so.
    func testTheWindowPresentsAPageOverItAll() throws {
        let shown = firstPatch(mainPage(Place().nav))

        let sheet = try XCTUnwrap(shown.children.first?.children.first { $0.type == .sheet })

        XCTAssertTrue(sheet.children.isEmpty, "the gallery opens with nothing over it")
        XCTAssertNotNil(sheet.events?[.isPresentedChanged], "a sheet the user drags down would not reach the state")
    }

    /// Presenting is the state turning true: the page stands over it all.
    func testPresentingIsTheState() throws {
        let place = Place()
        place.presentsPage.wrappedValue = true

        let shown = firstPatch(mainPage(place.nav))
        let sheet = try XCTUnwrap(shown.children.first?.children.first { $0.type == .sheet })

        XCTAssertEqual(sheet.children.count, 1, "the page over it all")
    }

    /// The page presented closes itself by writing its state false - the
    /// same move a pushed page makes on its path, one level up.
    func testAPagePresentedClosesItselfByItsState() throws {
        let shown = State(wrappedValue: true)
        let close = try XCTUnwrap(clicked("Close", in: ModalPage(shown: shown.projectedValue, depth: 1).node))

        Renderer.shared.start(EventHandlers(close))

        XCTAssertFalse(shown.wrappedValue)
    }

    /// The galleries are a SCENE: gallery windows, as many as are opened - what
    /// launch and *File ▸ New Window* open - and beside them the Fonts and
    /// Colors windows and the inspector, one of each, and a swatch window per number.
    func testTheGalleriesAreASceneWithTheirToolsBeside() {
        let windows = GalleryScene().declaredWindows.declared

        let (fonts, colors, inspector) = (WindowKind.fonts.key, WindowKind.colors.key, WindowKind.debugInspector.key)
        XCTAssertEqual(windows.map(\.kind), [nil, fonts, colors, inspector, WindowKind.swatch.key])
        XCTAssertEqual(windows.filter(\.single).compactMap(\.kind), [fonts, colors, inspector])
        XCTAssertEqual(windows.filter { $0.valueType != nil }.compactMap(\.kind), [WindowKind.swatch.key])
        XCTAssertEqual(windows.first?.page(nil, nil).composed?.viewType.name, String(reflecting: GalleryWindow.self))
    }

    /// The application's scenes: the galleries, which launch opens; the
    /// scratchpads; and About, one window for the whole application in a scene
    /// of its own.
    func testTheApplicationIsTheGalleriesTheScratchpadsAndAbout() {
        let scenes = Scenes.of(GalleryApp().body)

        XCTAssertTrue(scenes.declared[0] is GalleryScene)
        XCTAssertTrue(scenes.declared[1] is ScratchpadScene)
        XCTAssertTrue(scenes.declared[2] is AboutScene)
        XCTAssertEqual(scenes.launching, 0, "launch opens a gallery window")
        XCTAssertEqual(scenes.windows[1].declared.map(\.kind), [WindowKind.scratchpad.key])
        XCTAssertEqual(scenes.windows[2].declared.map(\.kind), [WindowKind.about.key])
        XCTAssertEqual(scenes.windows[2].declared.map(\.single), [true])
    }

    func testTheSortingCaptionCentersBesideItsPicture() throws {
        func caption(in view: Node) -> Node? {
            let node = view.built
            if node.type == .text, node.driven[.text] != nil { return node }
            return node.children.lazy.compactMap { caption(in: $0) }.first
        }
        let label = try XCTUnwrap(caption(in: ControlContentSample().body.node))
        XCTAssertEqual(label.properties[.verticalAlignment], VerticalAlignment.center.memberValue)
    }

    func testScratchpadReservesSpaceForItsActionsBeforeSizingTheEditor() throws {
        let content = ScratchpadPage().node.built
        let editor = try XCTUnwrap(content.children.first { $0.type == .textEditor })
        let tracks: [GridLength] = [.automatic, .fill, .automatic, .automatic]
        XCTAssertEqual(content.properties[GridContract.rows.token], tracks.memberValue)
        XCTAssertNil(editor.properties[VisualElementContract.height.token])
        XCTAssertEqual(editor.properties[.gridRow], .number(1))
    }

    /// The menu lists Home, every group, and the one row that performs an act.
    ///
    /// The menu is a page the app wrote, so this walks that page - which is
    /// what the user taps.
    func testTheMenuHasARowForHomeEveryGroupAndTheActAtTheEnd() {
        let catalog = catalog()
        let menu = MenuPage(catalog: catalog, nav: Place().nav,
                            log: WindowLog(), listsHiddenRow: false)

        XCTAssertEqual(rowTitles(in: menu.node),
                       ["Home"] + catalog.groups.map { $0.title } + ["Surprise me"])
    }

    /// The row the menu does not always list, which is an `if` and nothing more
    /// - and the page behind it is reachable either way, because a section is a
    /// value rather than a row.
    func testTheUnlistedRowIsDrawnOnlyWhenItIsToldTo() throws {
        let place = Place()
        let menu = { (lists: Bool) in
            MenuPage(catalog: self.catalog(place.nav), nav: place.nav,
                     log: WindowLog(), listsHiddenRow: lists)
        }

        XCTAssertFalse(rowTitles(in: menu(false).node).contains("Not in the list"))
        XCTAssertTrue(rowTitles(in: menu(true).node).contains("Not in the list"))

        // And the section itself needs no row: this is what the sample's
        // "Go there anyway" button does.
        place.nav.open(.hidden)
        XCTAssertEqual(place.section.wrappedValue, .hidden)
    }

    /// Choosing a section is three writes and no await: the section, its new
    /// path, and the menu closing behind it where it lies over the page.
    /// Navigation remains application state rather than a host command.
    func testChoosingASectionMovesTheApplicationAndClosesTheMenu() throws {
        let place = Place()
        place.path.wrappedValue = [.sample("grid")]
        place.menu.wrappedValue = true
        place.nav.menuOverlays = true

        let menu = MenuPage(catalog: catalog(place.nav), nav: place.nav,
                            log: WindowLog(), listsHiddenRow: false)

        Renderer.shared.start(EventHandlers(try XCTUnwrap(rowHandler("Layout", in: menu.node))))

        XCTAssertEqual(place.section.wrappedValue, .home, "a group stands ON home")
        XCTAssertEqual(
            place.path.wrappedValue, [.group("layout")],
            "the group replaces whatever was pushed, and is itself pushed onto home")
        XCTAssertFalse(place.menu.wrappedValue, "the menu stayed open over the page it opened")
    }

    /// A menu beside the page stays open as the user chooses in it, the way a
    /// sidebar does.
    func testChoosingASectionLeavesAMenuBesideThePageOpen() throws {
        let place = Place()
        place.menu.wrappedValue = true
        place.nav.menuOverlays = false

        let menu = MenuPage(catalog: catalog(place.nav), nav: place.nav,
                            log: WindowLog(), listsHiddenRow: false)

        Renderer.shared.start(EventHandlers(try XCTUnwrap(rowHandler("Layout", in: menu.node))))

        XCTAssertEqual(place.path.wrappedValue, [.group("layout")])
        XCTAssertTrue(place.menu.wrappedValue, "the menu beside the page stayed open")
    }

    /// A card on a group's page PUSHES the sample it names, with the id riding
    /// as a value of the route.
    ///
    /// Through a DIFFER and with the animation answered, because a card dips
    /// before it navigates: the handle it acts through is filled while the tree is
    /// rendered, and the push is what happens after the dip.
    func testACardPushesTheSampleItNames() async throws {
        let place = Place()
        let group = try XCTUnwrap(catalog(place.nav).groups.first { $0.route == "layout" })
        let sample = try XCTUnwrap(group.shown(on: Device()).first)

        let renders = Renders()
        let patch = renders.render(GroupPage(group: group, nav: place.nav).node)
        let clicked = try XCTUnwrap(eventId("clicked", in: patch), "no card answers a click")

        await settle(
            try XCTUnwrap(renders.handler(clicked)).handlers,
            rendering: renders,
            { GroupPage(group: group, nav: place.nav).node })

        XCTAssertEqual(place.path.wrappedValue, [.sample(sample.id)])
    }

    /// A link given to a gallery window shows the sample it names over its group - the window's own navigation,
    /// heard by the arrangement where its page stands.
    func testAWindowGivenALinkShowsItsSample() throws {
        let nav = Navigation()
        let window = firstPatch(mainPage(nav))
        let linked = try XCTUnwrap(hostEventId(.linkOpened, in: window), "no page of the window hears a link")
        // The payload stays the event buffer's until the next event: a test after this one starts with none.
        defer { EventBuffer.current = [] }

        XCTAssertTrue(HostBoundary.dispatch(linked, payload: [.string("stateui-gallery://sample/tap")]))
        XCTAssertEqual(nav.path, [.group("gestures"), .sample("tap")])
    }

    /// The id a host patch gave an event, wherever in the tree it landed.
    private func hostEventId(_ event: EventKey, in patch: HostPatch) -> Int32? {
        if case .replace(let events)? = patch.events, let id = events[event] { return id }
        return patch.children.lazy.compactMap { self.hostEventId(event, in: $0) }.first
    }

    /// The way home is one assignment to the path the application owns.
    func testTheWayHomeIsOneAssignment() throws {
        let place = Place()
        place.path.wrappedValue = [.group("layout"), .sample("grid"), .level(1)]

        let home = try XCTUnwrap(Button.home(place.nav).node.events["clicked"])
        Renderer.shared.start(EventHandlers(home))

        XCTAssertEqual(place.section.wrappedValue, .home)
        XCTAssertEqual(place.path.wrappedValue, [])
    }

    // MARK: - The section that is not a stack

    /// One section is arranged as tabs - an arrangement like any other, over
    /// state the window owns.
    ///
    /// The first tab holds a whole navigation stack, and its caption and picture
    /// are the STACK's. What a view says of its page - the stack's title and
    /// icon, a written page's - is on the message that brings it.
    func testTheTabsSectionIsATabViewWithAStackInsideIt() throws {
        let place = Place()
        place.section.wrappedValue = .tabs

        let detail = mainPage(place.nav).detail().node.built

        XCTAssertEqual(detail.type, "TabView")
        XCTAssertEqual(detail.properties["selectedTab"], .number(0))
        XCTAssertNotNil(detail.events["selectedTabChanged"],
                        "a tab tapped - or swiped, on Android - would not reach the binding")
        XCTAssertEqual(detail.children.count, DemoTab.opening.count)

        let shown = firstPatch(mainPage(place.nav))
        let tabbed = try XCTUnwrap(shown.children.first?.children.first { $0.type == "TabView" })
        let stack = try XCTUnwrap(tabbed.children.first)
        let second = try XCTUnwrap(tabbed.children.last)

        XCTAssertEqual(stack.type, "NavigationStack")
        XCTAssertEqual(property(stack, PageElementContract.title.token), .string("Stack"))
        XCTAssertNotNil(property(stack, .icon), "a tab with no picture")
        XCTAssertEqual(property(second, PageElementContract.title.token), .string("Second"))
        XCTAssertNotNil(property(second, .icon))
    }

    /// Reversing the tabs from the MIDDLE of three describes the same
    /// `selectedTab` as before it - which is the whole point of the move.
    ///
    /// A property is sent only when its value changed, so this message carries
    /// no selection at all while the children are rearranged underneath it. The
    /// host has to remember what was showing to survive that, and this pins the
    /// premise: if the number ever differed, the press would prove nothing.
    func testReversingTheTabsLeavesAMiddleSelectionAtTheSameIndex() throws {
        let place = Place()
        place.section.wrappedValue = .tabs
        place.tabs.wrappedValue = [.stack, .second, .extra(1)]
        place.tab.wrappedValue = .second

        let before = mainPage(place.nav).detail().node.built.properties["selectedTab"]

        place.nav.reverseTabs(showing: .second)

        let after = mainPage(place.nav).detail().node.built.properties["selectedTab"]

        XCTAssertEqual(place.tabs.wrappedValue, [.extra(1), .second, .stack])
        XCTAssertEqual(before, .number(1))
        XCTAssertEqual(after, before, "the reversal moved the selection's index")
    }

    /// Closing the tab being LOOKED AT leaves the selection naming no tab, so
    /// the message carries no `selectedTab` and the platform has to choose.
    func testClosingTheShowingTabLeavesTheSelectionNamingNothing() throws {
        let place = Place()
        place.section.wrappedValue = .tabs
        place.tabs.wrappedValue = [.stack, .second]
        place.tab.wrappedValue = .second

        place.nav.closeTab(.second, showing: .second)

        XCTAssertEqual(place.tabs.wrappedValue, [.stack])
        XCTAssertNil(mainPage(place.nav).detail().node.properties["selectedTab"],
                     "a selection naming no tab must describe no index")
    }

    /// The last tab stays: a tab bar with nothing in it draws no page, and
    /// there would be nothing left to press.
    func testTheLastTabCannotBeClosed() {
        let place = Place()
        place.tabs.wrappedValue = [.stack]

        place.nav.closeTab(.stack, showing: .stack)

        XCTAssertEqual(place.tabs.wrappedValue, [.stack])
    }

    /// Each tab keeps its own place because the ARRAYS are separate - which is
    /// the one claim the tabs sample makes that nothing else would catch.
    func testATabsStackIsAnArrayOfItsOwn() throws {
        let place = Place()
        place.section.wrappedValue = .tabs

        let tabsPath = place.tabsPath

        let detail = mainPage(place.nav).detail().node

        let stack = try XCTUnwrap(detail.children.first)
        let root = try XCTUnwrap(stack.children.first).built

        Renderer.shared.start(EventHandlers(try XCTUnwrap(clicked("Push a page onto this tab", in: root))))

        XCTAssertEqual(tabsPath.wrappedValue, [.level(1)])
        XCTAssertEqual(place.path.wrappedValue, [], "the tab pushed onto the gallery's stack")
    }

    /// Every page under the tabs offers the way back out, the menu drawing no
    /// row for that section. Nothing else would notice it going missing - the
    /// pages would simply be a trap.
    func testEveryPageUnderTheTabsHasAWayBackToTheSamples() throws {
        let place = Place()
        place.section.wrappedValue = .tabs

        let detail = mainPage(place.nav).detail().node

        for (index, child) in detail.children.enumerated() {
            // The first tab is a stack, so the page to read is its root.
            let page = child.type == "NavigationStack"
                ? try XCTUnwrap(child.children.first).built
                : child.built

            place.section.wrappedValue = .tabs

            let back = try XCTUnwrap(
                clicked("Back to the Navigation samples", in: page),
                "tab \(index) has no way back")

            Renderer.shared.start(EventHandlers(back))

            XCTAssertEqual(place.section.wrappedValue, .home)
            XCTAssertEqual(place.path.wrappedValue, [.group("navigation")])
        }
    }

    /// Every card answers a click on the CARD - a button showing content of its
    /// own - not on something inside it: the whole of what a gallery does.
    func testEveryCardOnEveryPageAnswersATap() throws {
        let catalog = catalog()

        for group in catalog.groups {
            try assertEveryCardIsTappable(in: GroupPage(group: group, nav: Place().nav).node.built,
                                          expecting: group.samples.count)
        }
    }

    /// A CARD CROSSED DESCRIBES THE WORDS UNDER THE RUN AND NOTHING ELSE.
    ///
    /// The page holds the heading, the run of cards and the footer; what
    /// follows the position is the caption and the two arrows. Read in the
    /// PAGE's own closure - which is where they were until 2026-09-11 - the
    /// position made the page its reader, so every card crossed described the
    /// page, and with it the gallery, its scroller and everything they are
    /// made of. Each of the two is a view of its own now, so the read is
    /// theirs.
    ///
    /// It is the user's own rule, one level in: whoever reads a value is
    /// described again when it changes, so what reads it should be the
    /// smallest view that can.
    func testACardCrossedDescribesTheCaptionAndNotThePage() throws {
        // The arrows are a desktop's, a finger having the run itself.
        StandardEnvironment.device.info.formFactor = .desktop
        defer { StandardEnvironment.device.info.formFactor = .unknown }

        Renderer.shared.clearInvalidation()

        let renders = Renders()
        let page = HomePage(catalog: catalog(), nav: Place().nav)

        let first = renders.render(page.node)
        let before = renders.builds

        // What the user does: the arrow under the run, which writes the
        // position through the binding the page lends it.
        let forward = try XCTUnwrap(
            buttons(in: first).first { $0.properties[.text] == .string("›") })
        XCTAssertTrue(renders.fire(try XCTUnwrap(forward.events?[.clicked])))

        renders.revisit(changed: Renderer.shared.pendingChanges)
        let after = renders.builds

        // NAMED, OR THE TWO COMPARISONS BELOW ARE nil AGAINST nil - which is a
        // green test about nothing, and how this one first passed.
        XCTAssertNotNil(before["HomePage"])
        XCTAssertNotNil(before["Caption"])
        XCTAssertNotNil(before["CarouselView"])

        XCTAssertEqual(
            after["Caption"], (before["Caption"] ?? 0) + 1,
            "the caption reads the position, so it is the view built again")
        XCTAssertEqual(
            after["CarouselView"], before["CarouselView"],
            """
            The run of cards was described for a card crossed. It holds its \
            items behind a class and takes closures, so it can never be \
            carried - which is exactly why nothing above it may read the \
            position.
            """)
        XCTAssertEqual(
            after["HomePage"], before["HomePage"],
            """
            The page was described for a card crossed. Whatever reads the \
            position belongs in a view of its own - the caption and the arrows \
            are those views.
            """)
    }

    /// Every button in a patch, wherever it sits.
    private func buttons(in patch: HostPatch) -> [HostPatch] {
        var found: [HostPatch] = []

        func walk(_ patch: HostPatch) {
            if patch.type == .button { found.append(patch) }
            patch.children.forEach(walk)
        }

        walk(patch)
        return found
    }

    /// The words of the actions an element declares on the bar.
    private func actions(on patch: HostPatch) -> [String] {
        patch.children.filter { $0.type == .toolbarGroup }
            .flatMap(\.children)
            .compactMap { $0.properties[.text]?.string }
    }

    /// The home page's run of cards is sized by the CYCLE, not by a render.
    ///
    /// The run is given what the page's other rows can spare, and what they can
    /// spare is not known until the page has been laid out - so this page is
    /// arranged from its own measurement, and a measurement settles over
    /// several passes. DESCRIBED, that is a render per pass with the whole page
    /// rebuilt inside each one, and everything standing under the run riding
    /// every step. DRIVEN, the host wears the answer on its own frames and the
    /// tree says nothing at all.
    ///
    /// What holds the second is registrations rather than values: the page
    /// feeds its room onto a number, an engine over that number answers the
    /// run's height, and the entrance is a number too - so even coming in
    /// costs no render.
    func testTheHomePageIsSizedByTheCycleRatherThanByARender() throws {
        let (shown, nav) = (catalog(), Place().nav)
        let page = Renders().laid { HomePage(catalog: shown, nav: nav).node }
        var heights: [String] = []
        var rooms: [String] = []
        var programs: [String] = []
        var fades: [String] = []
        var engines = 0

        func walk(_ node: RenderedNode) {
            if node.driven[VisualElementContract.height.token] != nil { heights.append(node.type.name) }
            if node.shown.contains(where: { $0.property == .layoutFrame }) { rooms.append(node.type.name) }
            if node.layout != nil { programs.append(node.type.name) }
            if node.driven[.opacity] != nil { fades.append(node.type.name) }

            engines += node.engines.count

            node.children.forEach(walk)
        }

        walk(page)

        // ONE driven height, and it is the run's. Every other size on the page
        // is stated in the tree, which is what a size nobody measured is.
        XCTAssertEqual(heights.count, 1,
                       "the run's height is described rather than driven")

        // ONE room read by its key onto a number: the page's own, which that height
        // is arithmetic over. The gallery's goes to its layout's program, which
        // its cards are placed by.
        XCTAssertEqual(rooms, ["Grid"], "the page is measured onto a number")
        XCTAssertEqual(programs, ["Layout"], "the run is told its room by its program")

        // And the entrance is the third number - so the page waits for its room
        // to settle and then comes in, with nothing built for either.
        XCTAssertEqual(fades.count, 1,
                       "the page comes in through a render rather than through the cycle")

        XCTAssertEqual(engines, 2,
                       "the page and its run of cards keep one engine each")
    }

    /// And the home page's groups answer the gallery's, one a card; the banner
    /// over them is one link, holding StateUI's home as its address.
    ///
    /// A `CarouselView` is swiped to choose and tapped to open: the hand and a
    /// tap both land on the card itself.
    func testTheHomePagesGalleryAnswersATap() throws {
        let (shown, nav) = (catalog(), Place().nav)
        let page = Renders().laid { HomePage(catalog: shown, nav: nav).node }
        var carriers: [String] = []
        var links: [String] = []

        func walk(_ node: RenderedNode) {
            if node.events[.tapped] != nil { carriers.append(node.type.name) }
            if let address = node.properties[ButtonContract.address.token]?.string { links.append(address) }
            node.children.forEach(walk)
        }

        walk(page)

        XCTAssertEqual(carriers, Array(repeating: "Grid", count: shown.groups.count), "each card opens its own group")
        XCTAssertEqual(links, ["https://github.com/idexus/StateUI"], "the banner is one link to StateUI's home")
    }

    /// Finds what answers a tap and insists there is one per thing listed, each
    /// on the CARD.
    ///
    /// Counts the cards that answer - buttons showing content of their own - and
    /// says that nothing inside one answers the hand itself: a row's words and
    /// its chevron are the button's content, which takes no input.
    private func assertEveryCardIsTappable(
        in page: Node,
        expecting count: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        var cards = 0
        var inside: [String] = []

        func walk(_ node: Node, in card: Bool) {
            let node = node.built
            let isCard = node.type.name == "Button" && node.events["clicked"] != nil
                && node.children.contains { $0.type.name == "ControlContent" }
            if isCard { cards += 1 }
            if card, node.events["tapped"] != nil || node.events["clicked"] != nil { inside.append(node.type.name) }

            for child in node.children {
                walk(child, in: card || isCard)
            }
        }

        walk(page, in: false)

        XCTAssertEqual(cards, count,
                       "the page answers a click in something other than \(count) cards",
                       file: file, line: line)

        XCTAssertEqual(inside, [],
                       "a card's own content answers the hand: \(inside)",
                       file: file, line: line)
    }

    /// A gesture sample is shown on a page that does not scroll under it.
    ///
    /// A ScrollView claims a drag before the view under it hears about it: a pan
    /// inside one reports nothing vertically, and a swipe up or down never
    /// arrives at all. The page therefore holds the example still and scrolls
    /// the code instead, which is the part a user needs to move.
    func testAGestureSampleIsNotShownInsideAScroller() throws {
        let group = try XCTUnwrap(catalog().groups.first { $0.route == "gestures" })

        // The recognizers this library has. A sample that carries one of these
        // must not have a scroller above it.
        let gestures: Set<String> = [
            "tapped", "swiped", "panUpdated", "pinchUpdated",
            "pointerEntered", "pointerExited", "pointerMoved",
            "pointerPressed", "pointerReleased",
            "dragStarting", "dragEnded", "textDropped", "dragEntered", "dragExited",
        ]

        for sample in group.samples {
            XCTAssertFalse(sample.scrolls, "\(sample.id) says its page may scroll")

            var caught: [String] = []
            var codeScrolls = false
            var found = 0

            /// What a node says, whether that is one string or a set of runs.
            ///
            /// A `CodeBlock` colors its snippet with spans under one formatted
            /// label, so the visible text is what those runs spell together.
            func shownText(_ node: Node) -> String? {
                func text(_ node: Node) -> String? {
                    if case .string(let value)? = node.properties["text"] { return value }

                    return nil
                }

                if let value = text(node) { return value }
                guard node.type == "TextSpans" else { return nil }

                return node.children.compactMap(text).joined()
            }

            func walk(_ node: Node, scrolled: Bool) {
                let scrolled = scrolled || node.type == "ScrollView"
                // A view whose hand moves a state hears the hand as a recognizer's view does.
                let handled = node.events.keys.map(\.memberName).filter { gestures.contains($0) }
                    + (node.program(ViewContract.interaction) == nil ? [] : ["interaction"])

                found += handled.count

                if scrolled {
                    caught.append(contentsOf: handled)

                    // The code is the one thing that DOES scroll. It is drawn as
                    // colored runs rather than one string, so the runs are put
                    // back together to recognize it.
                    codeScrolls = codeScrolls || sample.examples.contains { $0.code == shownText(node) }
                }

                node.children.forEach { walk($0, scrolled: scrolled) }
            }

            // BOTH tabs, because the page shows one at a time and each has to
            // hold on its own: the example must never be under a scroller, and
            // the code must always be under one.
            XCTAssertTrue(
                sample.tabs.contains(.example(0)) && sample.tabs.contains(.code),
                "\(sample.id) does not offer the example and the code")

            for tab in [SampleTab.example(0), .code] {
                walk(SampleTabPage(sample: sample, tab: tab, nav: Place().nav).node.built, scrolled: false)
            }
            XCTAssertGreaterThan(found, 0, "\(sample.id) is a gesture sample with no gesture on it")
            XCTAssertEqual(caught, [], "\(sample.id) would lose \(caught) to the page's scroller")
            XCTAssertTrue(codeScrolls, "\(sample.id) shows its code with no way to scroll it")
        }
    }

    /// The pinch sample scales a CHILD of the view the recognizer is on.
    ///
    /// A view that transforms itself while a gesture is running can cancel its
    /// native recognizer. The gesture surface and transformed surface therefore
    /// remain separate.
    func testThePinchSampleDoesNotScaleTheViewItsGestureIsOn() throws {
        let sample = try XCTUnwrap(catalog().sample(id: "pinch"))

        var pinched: [Node] = []
        var scaled: [Node] = []

        func walk(_ node: Node) {
            if node.events["pinchUpdated"] != nil { pinched.append(node) }
            if node.properties["scale"] != nil || node.driven["scale"] != nil { scaled.append(node) }
            node.children.forEach(walk)
        }

        for example in sample.examples {
            walk(example.view.node.built)
        }

        XCTAssertEqual(pinched.count, 1)
        XCTAssertEqual(scaled.count, 1)

        XCTAssertNil(pinched.first?.properties["scale"] ?? pinched.first?.driven["scale"].map { _ in .nothing },
                     "the recognizer is on the view it transforms, which is what stops a pinch")
        XCTAssertNil(scaled.first?.events["pinchUpdated"])
    }

    /// The pinch works on a platform that never sends `.began`.
    ///
    /// A native trackpad magnification may arrive as `.changed` followed by
    /// `.ended`, with no `.began`: the host layer begins the pinch itself, so
    /// the sample always knows the size it had when the pinch began.
    func testThePinchSampleDoesNotWaitForAStatusThatMayNeverCome() throws {
        // The sample owns its state, so the test goes through a render the
        // way the app does: fire the handler the host reports, then read the
        // scale the rectangle is handed.
        let renders = Renders()

        let first = renders.render(PinchSample().node)
        let pinchUpdated = try XCTUnwrap(eventId("pinchUpdated", in: first))
        // The scale is the state the rectangle is handed, read as the host reads it.
        let scaled = try XCTUnwrap(driven(.scale, in: first))
        var now = 0.0
        func scale() throws -> Double {
            renders.render(PinchSample().node, changed: Renderer.shared.pendingChanges)
            now += 16
            _ = HostBoundary.cycle(now: now, reducesMotion: false)
            return try XCTUnwrap(HostBoundary.value(for: scaled).flatMap(HostBoundary.channelLanes(from:))?.destination.first)
        }

        // What the element tells of a step and an end with no beginning: one begun for it, the spread from it.
        for (phase, scale) in [(GesturePhase.began, 1.0), (.changed, 1.02), (.ended, 1.02)] {
            renders.fire(pinchUpdated, with: [
                .enumeration(phase.rawValue), .number(scale), .numbers([0.5, 0.45]), .number(0),
            ])
        }

        XCTAssertEqual(try scale(), 1.02, accuracy: 0.0001, "the scale did not follow a pinch that never said .began")

        // And a second gesture goes on from where the first left off.
        for (phase, scale) in [(GesturePhase.began, 1.0), (.changed, 1.02)] {
            renders.fire(pinchUpdated, with: [
                .enumeration(phase.rawValue), .number(scale), .numbers([0.5, 0.45]), .number(0),
            ])
        }

        XCTAssertEqual(try scale(), 1.0404, accuracy: 0.0001)
    }

    /// Removing the front card of the changing deck brings the card behind it
    /// forward BY A MOVEMENT, the last card of the deck too: there the phase
    /// itself moves to the card behind, under the deck's motion - landed at
    /// once, the card behind jumped to the front.
    func testRemovingTheLastCardBringsTheOneBehindForwardByAMovement() throws {
        let renders = Renders()
        func tree() -> Node { ChangingDeckSample().node }

        let first = renders.render(tree())
        let remove = try XCTUnwrap(buttons(in: first).first { $0.properties[.text] == .string("Remove") })
        let phase = try XCTUnwrap(driven(.parameters, in: first))

        // From the second of four cards: twice the card at the front leaves
        // and the one behind stands there, the second of two - the last.
        for _ in 0..<2 {
            XCTAssertTrue(renders.fire(try XCTUnwrap(remove.events?[.clicked])))
            renders.render(tree(), changed: Renderer.shared.pendingChanges)
        }
        XCTAssertTrue(renders.fire(try XCTUnwrap(remove.events?[.clicked])))

        // One frame: what the host is given to show.
        _ = HostBoundary.cycle(now: 16, reducesMotion: false)

        let standing = try XCTUnwrap(HostBoundary.value(for: phase).flatMap(HostBoundary.channelLanes(from:)))
        XCTAssertEqual(standing.destination, [0], "the card behind, at the front")
        XCTAssertGreaterThan(standing.value[0], 0.5, "on its way there, from where the deck stood")
    }

    /// MOVING AN ICON BUILDS NO ICON AGAIN: the home screen's new order is one
    /// build of its body, and every icon - a view of its own, its inputs the
    /// same - is carried to its new place.
    func testMovingAnIconBuildsNoIconAgain() throws {
        let renders = Renders()
        func tree() -> Node { HomeScreenSample().node }

        let first = renders.render(tree())
        func layout(in patch: HostPatch) -> HostPatch? {
            patch.type == .layout ? patch : patch.children.lazy.compactMap(layout).first
        }
        let engine = try XCTUnwrap(layout(in: first))
        guard case .replace(let program)? = engine.layout else {
            return XCTFail("the boards run no program")
        }
        let moved = try XCTUnwrap(engine.events?[.itemDragUpdated])

        // The boards placed in a room of 360 by 600: four icons across, five down.
        var now = 50_000_000.0
        func frame() {
            now += 16
            _ = HostBoundary.cycle(now: now, reducesMotion: false)
        }
        frame()
        program.layOut(360, 600)
        frame()
        frame()

        // Mail, the first icon, lifted: the one icon built again.
        XCTAssertTrue(renders.fire(moved, with: MemberValues.encode(GesturePhase.began, Point(x: 51, y: 66), Point.zero, 0.0, 0)))
        renders.render(tree(), changed: Renderer.shared.pendingChanges)
        let (sample, icons) = (renders.builds["HomeScreenSample"] ?? 0, renders.builds(of: "HomeTile"))
        XCTAssertEqual(icons.count, 48)

        // Moved to the third place: a new order.
        XCTAssertTrue(
            renders.fire(moved, with: MemberValues.encode(GesturePhase.changed, Point(x: 223, y: 66), Point.zero, 0.0, 0)))
        renders.render(tree(), changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(renders.builds["HomeScreenSample"], sample + 1, "the body built for the new order")
        XCTAssertEqual(
            renders.builds(of: "HomeTile").reduce(0, +), icons.reduce(0, +), "no icon built again")
    }

    /// The state a patch drives a property with, wherever in the tree it landed.
    private func driven(_ property: PropertyKey, in patch: HostPatch) -> HostStateAttachment? {
        if case .replace(let map, _)? = patch.driven, let attachment = map[property] { return attachment }

        for child in patch.children {
            if let attachment = driven(property, in: child) { return attachment }
        }

        return nil
    }

    /// The id a patch assigned to an event, wherever in the tree it landed.
    private func eventId(_ event: EventKey, in patch: HostPatch) -> Int32? {
        if let id = patch.events?[event] { return id }

        for child in patch.children {
            if let id = eventId(event, in: child) { return id }
        }

        return nil
    }

}

/// The gallery's samples, as text, walked rather than listed - the same rule
/// the build follows, so a sample added in a new group is read without
/// anything being told about it.
private func gallerySources() throws -> [(path: String, text: String)] {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()    // GalleryTests
        .deletingLastPathComponent()    // Tests
        .deletingLastPathComponent()    // Gallery
        .deletingLastPathComponent()    // apps
        .deletingLastPathComponent()    // the repository
        .appendingPathComponent("apps/Gallery/Sources/Samples")

    guard let walk = FileManager.default.enumerator(atPath: root.path) else { return [] }

    var found: [(path: String, text: String)] = []

    for case let name as String in walk where name.hasSuffix(".swift") {
        let text = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
        found.append((path: name.replacingOccurrences(of: "\\", with: "/"), text: text))
    }

    return found.sorted { $0.path < $1.path }
}

/// The sample a source file declares, by the id it gives itself - which is
/// what pairs a file with the catalog entry built from it.
private func declaredId(in text: String) -> String? {
    guard let range = text.range(of: "static let id = \"") else { return nil }

    let rest = text[range.upperBound...]

    guard let end = rest.firstIndex(of: "\"") else { return nil }

    return String(rest[..<end])
}

/// How many times one string stands in another.
private func occurrences(of needle: String, in text: String) -> Int {
    var rest = Substring(text)
    var count = 0

    while let range = rest.range(of: needle) {
        count += 1
        rest = rest[range.upperBound...]
    }

    return count
}

/// An application of one window - what a test registers to have the renderer's
/// own first message about that window.
private struct OneWindow: Application {
    var page: MainPage?

    var body: some Scene {
        WindowGroup {
            if let page { page } else { VStack {} }
        }
    }
}
