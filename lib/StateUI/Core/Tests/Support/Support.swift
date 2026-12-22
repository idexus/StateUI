// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What every test here needs: a differ to talk to, and a way to say what came
// out of it.
//
// Foundation is fine here, and only here: a test target is never part of the
// library, and reading a file is not what the ICU rule is about.

import Foundation
import XCTest
@_spi(Host) @testable import StateUI

extension HostPatch {
    var cleared: [PropertyKey] { clearedProperties }
    var arranged: Bool {
        if case .arranged = children { return true }
        return false
    }
    var lanes: MotionLanes { layoutMotion?.lanes ?? .all }

    /// The patch at a path of identities below this one, or nil where the
    /// message says nothing about one of them.
    func at(_ path: ElementID...) -> HostPatch? { at(path) }

    /// The same, for a path held in a list.
    func at(_ path: some Sequence<ElementID>) -> HostPatch? {
        path.reduce(Optional(self)) { patch, id in patch?.child(id) }
    }

    /// The identities of a complete arrangement, in order, or nil where the
    /// children's order did not change.
    var arrangement: [ElementID]? {
        if case .arranged(let patches) = children { return patches.map(\.id) }
        return nil
    }

    /// This patch and every patch under it, parents first.
    var subtree: [HostPatch] {
        [self] + children.flatMap(\.subtree)
    }

    /// The events this element's handlers answer to.
    var eventNames: Set<EventKey> {
        events.map { Set($0.keys) } ?? []
    }

    /// Everything a page hears: its six reports, and the question whether its window may close.
    static let pageEvents: Set<EventKey> = [
        "appearing", "disappearing", "linkOpened", "navigatedFrom", "navigatedTo", "navigatingFrom",
        "windowCloseRequested",
    ]

    /// The five reports every window hears.
    static let windowEvents: Set<EventKey> = ["activated", "created", "deactivated", "destroying", "stopped", WindowContract.keyboardVisibilityChanged.token]
}

extension HostDrivenUpdate {
    /// The ties a replacement names; none where it only says which stand covered.
    var attachments: [PropertyKey: HostStateAttachment] {
        switch self {
        case .replace(let bindings, _): bindings
        case .cover: [:]
        }
    }

    var isEmpty: Bool { attachments.isEmpty }
    subscript(property: PropertyKey) -> HostStateAttachment? { attachments[property] }
}

extension HostEventUpdate {
    var handlers: [EventKey: Int32] {
        switch self {
        case .replace(let handlers): handlers
        }
    }

    var keys: Dictionary<EventKey, Int32>.Keys { handlers.keys }
    var isEmpty: Bool { handlers.isEmpty }
    subscript(event: EventKey) -> Int? { handlers[event].map(Int.init) }
}

extension Node {
    /// A window outside every scene, showing `view`, its session `session`.
    static func window(_ view: some View, session: WindowSession) -> Node {
        window(showing: { Node.page(view) }, session: session)
    }
}

/// The queued acts, taken the way a host takes them.
@MainActor
func drainedActs() -> [HostActCall] {
    HostBoundary.takeActCalls()
}

extension HostActCall {
    /// The act's name, which a test asserts on.
    var name: String { act.name }
}

/// A composed view whose body does nothing but READ, through the closure it
/// is given - what a test hands a state, a model or a ticker to have a LIVE
/// READER of it, since a write to state no live element read asks for nothing
/// (see `Renderer.stateChanged`). The element counts as a reader for as long as
/// the tree that holds it stands, so the `Renders` that drew it is kept alive
/// for as long as the reader must count.
private struct Reading: View {
    let read: () -> Void

    var body: some View {
        read()
        return AnyView(node: label("reader"))
    }
}

/// Renders a view that reads through `read`, and answers the renderer holding
/// the tree it stands in - keep it for as long as the reader must count.
///
///     let reader = reading { _ = counter.wrappedValue }
///     counter.wrappedValue = 1
///     XCTAssertTrue(Renderer.shared.needsRender)
///     _ = reader
@MainActor
func reading(_ read: @escaping () -> Void) -> Renders {
    let renders = Renders()
    renders.render(Reading(read: read).node)
    return renders
}

/// A differ and the tree it last produced, so a test can render twice and look
/// at what the second render had to say.
@MainActor
final class Renders {
    private let differ = Differ()
    private var rendered: RenderedNode?

    /// Renders a tree and returns what would have been sent.
    ///
    /// `changed` is what the renderer collects from `stateChanged` between
    /// renders: the storages whose state moved - what `revisit` rebuilds a
    /// kept element for, and what a carried view is never asked about. A
    /// test that wrote a state some view read passes it, the way the renderer
    /// does on every path.
    ///
    /// `styles` is the application's sheet, which the differ resolves every
    /// element against - passed on each render, exactly as the renderer reads
    /// it on each build, so a test can move one and watch what follows.
    @discardableResult
    func render(
        _ tree: Node,
        styles: StyleSheet? = nil,
        law: MotionLaw = .standard,
        changed: Set<ObjectIdentifier> = []
    ) -> HostPatch {
        differ.law = law
        differ.written = Renderer.shared.pendingWrites

        let result = differ.reconcile(rendered, with: tree, styles: styles, changed: changed)
        rendered = result.node
        checkSummaries()
        runFired()
        return result.patch
    }

    /// Where each handle stands by the standing tree alone - every element wearing one, by the keys from the root
    /// down - whatever the handle itself holds: what its pins are held to.
    func wearing() -> [ObjectIdentifier: [[ElementID]]] {
        var worn: [ObjectIdentifier: [[ElementID]]] = [:]
        func walk(_ node: RenderedNode, under path: [ElementID]) {
            let place = path + [node.id]
            var seen = Set<ObjectIdentifier>()
            for handle in [node.placeholder?.control, node.ownControl] + node.views.dropFirst().map(\.placeholder.control) {
                guard let handle, seen.insert(ObjectIdentifier(handle)).inserted else { continue }
                worn[ObjectIdentifier(handle), default: []].append(place)
            }
            node.children.forEach { walk($0, under: place) }
        }
        rendered.map { walk($0, under: []) }
        return worn
    }

    /// Every element of the standing tree, parents first.
    var elements: [RenderedNode] {
        func walk(_ node: RenderedNode) -> [RenderedNode] { [node] + node.children.flatMap(walk) }
        return rendered.map(walk) ?? []
    }

    /// Fails where an element of the standing tree says of its subtree something other than what the subtree comes
    /// to, worked out again from the leaves, or a scope's entry standing in the tree does not say it is one. Run
    /// after every render, so every test rendering here guards what a walk skips by.
    private func checkSummaries() {
        guard let rendered else { return }

        // The states read at and below, nil past the limit; and whether something there is visited by every walk.
        func check(_ node: RenderedNode) -> (reads: Set<ObjectIdentifier>?, always: Bool) {
            var reads: Set<ObjectIdentifier>? = node.reads
            var always = node.refused || node.scopedEntries != nil || node.isScopeEntry || node.holdsSlots
            for child in node.children {
                let below = check(child)
                reads = below.reads.flatMap { reads?.union($0) }
                always = always || below.always
            }
            if let all = reads, all.count > SubtreeReads.limit { reads = nil }
            let comes = reads.map(SubtreeReads.states) ?? .many
            if node.readBelow != comes || node.visitedAlways != always {
                XCTFail("the element \(node.id) says \(node.readBelow), always visited: \(node.visitedAlways); "
                    + "its subtree comes to \(comes), always visited: \(always)")
            }
            return (reads, always)
        }
        _ = check(rendered)

        let standing = elements
        let inTree = Set(standing.map(ObjectIdentifier.init))
        for holder in standing {
            for entry in (holder.scopedEntries ?? [:]).values
            where inTree.contains(ObjectIdentifier(entry.rendered)) && !entry.rendered.isScopeEntry {
                XCTFail("the element \(entry.rendered.id) is an entry of the scope \(holder.id) and does not say so")
            }
        }
    }

    /// The words every element of the standing tree says, in the tree's order: what a sparse patch leaves out.
    func words() -> [String] {
        var said: [String] = []
        func walk(_ node: RenderedNode) {
            if let text = node.properties[TextElementContract.text.token]?.string { said.append(text) }
            node.children.forEach(walk)
        }
        rendered.map(walk)
        return said
    }

    /// The id the standing element `id` returns as, as a render hands it to the host; nil where its own says it.
    func returnsAs(_ id: ElementID) -> ElementID? { differ.departures.returned[id] }

    /// How many times each composed view of the type named `name` - its generic arguments left off - has been
    /// described, one number a view, in the tree's order.
    func builds(of name: String) -> [Int] {
        var counted: [Int] = []

        func walk(_ node: RenderedNode) {
            for view in node.views where view.type.name.prefix(while: { $0 != "<" }).split(separator: ".").last == Substring(name) {
                counted.append(node.builds)
            }
            node.children.forEach(walk)
        }

        rendered.map(walk)
        return counted
    }

    /// Renders a tree the way the RENDERER sends it: the walk, then the
    /// handlers it found run before the message leaves and what they wrote
    /// walked into it - see `Renderer.renderHost`. What a page or a window
    /// writes into its session from `.onCreated` is in the patch this answers.
    ///
    /// The invalidation is TAKEN, as the renderer takes it: what a test wrote
    /// goes in as `changed`, what the passes walk is what the handlers wrote,
    /// and nothing is left pending for the next render - or the next test -
    /// to read. See `Differ.settling`.
    @discardableResult
    func settled(
        _ tree: Node,
        styles: StyleSheet? = nil,
        changed: Set<ObjectIdentifier> = []
    ) -> HostPatch {
        differ.law = .standard
        differ.written = Renderer.shared.pendingWrites

        let result = differ.settling(
            differ.reconcile(rendered, with: tree, styles: styles, changed: changed))

        rendered = result.node
        checkSummaries()
        return result.patch
    }

    /// Renders with NO fresh tree at all - the clean walk `Renderer.renderHost`
    /// takes when every cause of the render named the state it wrote. Only the
    /// views whose recorded reads intersect `changed` are built again.
    @discardableResult
    func revisit(changed: Set<ObjectIdentifier>) -> HostPatch {
        differ.written = Renderer.shared.pendingWrites
        let result = differ.revisit(rendered!, changed: changed)
        rendered = result.node
        checkSummaries()
        runFired()
        return result.patch
    }

    /// Renders as if the host had lost track - which is what a mismatched
    /// generation does: everything is described, against the tree this side
    /// still holds, exactly as `Renderer.renderHost` does it. Identity, state
    /// and handlers survive; only the message gets bigger.
    @discardableResult
    func renderFromScratch(_ tree: Node) -> HostPatch {
        let result = differ.reconcile(rendered, with: tree, describeAll: true)
        rendered = result.node
        checkSummaries()
        runFired()
        return result.patch
    }

    /// Runs what the walk found once it is done, each here and now up to its
    /// first suspension - `Renderer.run`, what a settling pass calls. The
    /// differ's view alone: the renderer also walks what these write into the
    /// same message, which a test of that renders through `Renderer.renderHost`.
    private func runFired() {
        for handler in differ.takeFoundHandlers() {
            Renderer.shared.run(handler)
        }
    }

    /// The views reading their frame by key, in the tree's order: where the layout puts them, or where they are `drawn`.
    func frameReaders(drawn: Bool = false) -> [RenderedNode] {
        var found: [RenderedNode] = []
        func walk(_ node: RenderedNode) {
            if node.reads(frameOf: drawn) { found.append(node) }
            node.children.forEach(walk)
        }
        rendered.map(walk)
        return found
    }

    /// Tells the view reading its frame, the one at `index` among them, that its frame is `numbers`, as a host does once
    /// a frame shows it.
    func stands(_ numbers: MemberValue, reader index: Int = 0, drawn: Bool = false) {
        let readers = frameReaders(drawn: drawn)
        guard readers.indices.contains(index) else { return XCTFail("no view reads its frame at \(index)") }
        readers[index].stands(numbers, drawn: drawn)
    }

    /// Runs the closure an id refers to, the way a dispatched event does.
    ///
    /// Goes through `Renderer.start`, which is what `HostBoundary.dispatch`
    /// uses, rather than calling the closure - so what a test sees is the real
    /// path, including the executor a handler resumes on. Synchronous, because
    /// that path is: a handler with no `await` in it finishes before this
    /// returns, exactly as it did when handlers could not suspend at all.
    @discardableResult
    func fire(_ id: Int, with payload: [MemberValue] = []) -> Bool {
        XCTAssertTrue(Thread.isMainThread, "A host fires an event on its UI thread; a test does too.")

        guard let registration = differ.handler(id) else { return false }

        // What HostBoundary.dispatch does before starting the handler: the
        // payload is left where the typed handlers read it from.
        EventBuffer.current = payload
        Renderer.shared.start(registration)
        return true
    }

    /// Runs a handler id carried by the typed host contract.
    @discardableResult
    func fire(_ id: Int32, with payload: [MemberValue] = []) -> Bool {
        fire(Int(id), with: payload)
    }

    /// Fires an event as a host waiting for its runs does: `ended` is said once every run it started has ended.
    @discardableResult
    func fire(_ id: Int, with payload: [MemberValue] = [], ended: @escaping @MainActor () -> Void) -> Bool {
        guard let registration = differ.handler(id) else { return false }

        EventBuffer.current = payload
        Renderer.shared.start(registration, ended: ended)
        return true
    }

    /// Tells the `index`th page of the tree, in its order, the phase `event`, as a host does: the core hears it, and
    /// its handlers run.
    func tell(_ event: EventKey, page index: Int) {
        var pages: [RenderedNode] = []
        func walk(_ node: RenderedNode) {
            if node.type == .page { pages.append(node) }
            node.children.forEach(walk)
        }
        rendered.map(walk)
        guard pages.indices.contains(index), let id = pages[index].events[event] else {
            return XCTFail("page \(index) hears no \(event.name)")
        }
        differ.heard(id)
        fire(id)
    }
}

extension Differ {
    /// A walk's answer with the renderer's settling passes run over it: the
    /// handlers the walk found run before the message leaves, and what they
    /// wrote is walked and merged into the same patch, up to
    /// `Renderer.settleLimit` times - `Renderer.renderHost`, for a test that
    /// holds a differ of its own. `Renders.settled` is the usual way in.
    ///
    /// The invalidation is taken first, as the renderer takes it before it
    /// builds, so what each pass walks is exactly what the handlers wrote.
    /// What there is no pass left for runs once the passes are done, which is
    /// where the renderer leaves it too: what it writes is the next render's.
    ///
    /// - Parameter walked: what `reconcile` answered.
    /// - Returns: the tree the passes left, and the one patch they make.
    func settling(
        _ walked: (node: RenderedNode, patch: HostPatch)
    ) -> (node: RenderedNode, patch: HostPatch) {
        Renderer.shared.clearInvalidation()

        var rendered = walked.node
        var patch = walked.patch

        for _ in 0..<Renderer.settleLimit {
            let handlers = takeFoundHandlers()

            guard !handlers.isEmpty else { break }

            for handler in handlers {
                Renderer.shared.run(handler)
            }

            let wrote = Renderer.shared.pendingChanges

            guard !wrote.isEmpty else { break }

            Renderer.shared.clearInvalidation()

            let again = revisit(rendered, changed: wrote)
            rendered = again.node
            patch = patch.merging(again.patch)
        }

        for handler in takeFoundHandlers() {
            Renderer.shared.run(handler)
        }

        return (rendered, patch)
    }
}

/// A handle pinned BY HAND on an element of `view`'s kind standing at `place`, for acts that must be sent without a
/// render: what an act sends is where the element stands - what HostActCallShapeTests checks. The differ's own
/// pinning is ControlHandleTests' business.
@MainActor
func pinned<Target: View>(_ view: Target, at place: ElementID...) -> Control<Target> {
    let handle = Control<Target>()
    handle.address.pin(on: ElementRuns(), at: place, type: view.node.type, items: nil)
    return handle
}

/// One turn of the UI thread, taken by a test that stands on it - a
/// synchronous test, which runs on the main thread: what the host's drain runs,
/// then what the main run loop runs. Between them that is every MainActor job
/// waiting: the main queue's on Apple, the UI thread's queue elsewhere, which
/// its drain empties and the main queue's post drains too.
///
/// - Parameter seconds: how long the run loop may wait for work to arrive.
func turnTheUIThread(for seconds: TimeInterval = 0.002) {
    stateUIRunJobs()

    let until = Date(timeIntervalSinceNow: seconds)
    if !RunLoop.main.run(mode: .default, before: until) {
        Thread.sleep(until: until)
    }
}

/// Lets the UI thread run what a resumed handler left waiting, the way the
/// host's turns do.
///
/// `resume()` schedules the rest of a handler rather than continuing it, and the
/// job it produces arrives a moment later - so a test that reports an act as
/// finished takes turns of the UI thread until every handler told its act is
/// over has run again, where a host's turn is posted as the job lands. A turn
/// is a hop to MainActor: it lands behind every job already waiting there -
/// the main queue's on Apple, the UI thread's queue elsewhere, which the host
/// drains and a test's run loop drains too.
///
/// - Returns: how many turns it took.
@discardableResult
@MainActor
func settle(timeout: TimeInterval = 2) async -> Int {
    let deadline = Date().addingTimeInterval(timeout)
    var turns = 0

    repeat {
        await Task.yield()
        _ = stateUIRunJobs()
        turns += 1
    } while (Renderer.shared.resumesPending > 0 || UIThreadExecutor.shared.pendingCount > 0)
        && Date() < deadline

    return turns
}

/// A walk of the sources or the tests that read almost nothing:
/// its directory moved, or its filter lets nothing through - and every guard
/// reading the walk would pass on nothing.
struct WalkReadAlmostNothing: Error, CustomStringConvertible {
    let root: String
    let read: Int

    var description: String { "the walk of \(root) read \(read) files, almost nothing" }
}

/// The source trees and test trees the source-level guards read, found from
/// this file rather than from a working directory that depends on who started
/// the process. Every walk refuses one that read almost nothing
/// (`WalkReadAlmostNothing`).
enum SourceTree {
    /// `lib/StateUI/StateUI.Host/Sources`, the host layer's.
    static var hostSources: URL {
        repository.appendingPathComponent("lib/StateUI/StateUI.Host/Sources")
    }

    /// `lib/StateUI/Foundation/Sources`, the platform's C library behind one import and what is built on it.
    static var foundationSources: URL {
        repository.appendingPathComponent("lib/StateUI/Foundation/Sources")
    }

    /// `lib/StateUI/Core/Sources`.
    static var sources: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()    // Support
            .deletingLastPathComponent()    // Tests
            .deletingLastPathComponent()    // Core
            .appendingPathComponent("Sources")
    }

    /// The repository root, for the few checks that are about the BUILD rather
    /// than about the code - a manifest, a script.
    static var repository: URL {
        sources
            .deletingLastPathComponent()    // Core
            .deletingLastPathComponent()    // StateUI
            .deletingLastPathComponent()    // lib
            .deletingLastPathComponent()    // the repository
    }

    /// Every file under `root`, as a path relative to it written with forward
    /// slashes, sorted - never entering a directory whose relative path
    /// `enters` refuses.
    ///
    /// Walked directory by directory rather than with `FileManager`'s
    /// enumerator: on Windows its `skipDescendants()` stops the walk entering
    /// any directory after the first one it skips, so a guard reads the first
    /// few files and nothing else.
    static func files(under root: URL, entering enters: (String) -> Bool) throws -> [String] {
        var found: [String] = []
        var pending = [""]

        while let directory = pending.popLast() {
            let url = directory.isEmpty ? root : root.appendingPathComponent(directory)
            let entries = try FileManager.default.contentsOfDirectory(
                at: url, includingPropertiesForKeys: [.isDirectoryKey])

            for entry in entries {
                let relative = directory.isEmpty ? entry.lastPathComponent : "\(directory)/\(entry.lastPathComponent)"

                if try entry.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true {
                    if enters(relative) { pending.append(relative) }
                } else {
                    found.append(relative)
                }
            }
        }

        return found.sorted()
    }

    /// Whether a walk of sources enters a directory: never build output - a
    /// directory named with a leading dot (`.build`, `.git`), `bin` or
    /// `obj`. Under `apps/` build output is 99 files in 100, and walking it
    /// costs a guard a minute and more on Windows.
    static func entersSources(_ relative: String) -> Bool {
        let directory = name(of: relative)
        return !directory.hasPrefix(".") && directory != "bin" && directory != "obj"
    }

    /// Every property name a source file sets, read out of the file itself.
    ///
    /// A regex over source code is a poor way to know anything, and this is the
    /// one place it earns its keep: it is a TEST reading the library next to it,
    /// and it can only ever under-report. A key it fails to see is a key nothing
    /// insists on covering - never a false failure, and never anything the
    /// library does at run time.
    ///
    /// THREE ways a property is written, and each is read: a modifier chaining
    /// `setValue`; a modifier setting two things at once, which writes
    /// `properties[…]` inside `modified`; and a type that is not a
    /// `PropertyContainer` - a session, a menu item - writing into `properties`
    /// directly, so the subscript is read without a leading dot as well. A Prop
    /// token's member spelling IS the property name, so the scan reads the
    /// member.
    ///
    /// A member written with its contract counts in the same places -
    /// `setValue(VisualElementContract.opacity, …)`, `$0.write(ViewContract.tapCount, …)`,
    /// `$0.describe(…)`, `properties[….token]` - resolved against the library's
    /// contracts, so the kind a contract declares, not the spelling, says it
    /// is a property.
    static func propertyKeys(in file: String) throws -> Set<String> {
        propertyKeys(inSource: try text(in: file))
    }

    /// `propertyKeys(in:)` over a source's text, for a guard that reads every
    /// source once.
    static func propertyKeys(inSource text: String) -> Set<String> {
        // COMMENTS FIRST. The doc above every modifier quotes the spellings it
        // is about, and a scan that reads them would claim a property is
        // declared because a sentence mentioned it.
        let source = text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.drop(while: { $0 == " " }) }
            .filter { !$0.hasPrefix("//") }
            .joined(separator: "\n")

        return Set(source.occurrences(between: "setValue(.", and: ","))
            .union(source.words(before: "set(.", upTo: ","))
            .union(source.occurrences(between: "properties[.", and: "]"))
            .union(members(of: .property, in: source,
                           after: #"\b(?:setValue|set|write|describe)\(\s*|properties\[\s*"#))
    }

    /// Every EVENT a source file subscribes - `addHandler(.scrollStopped)`,
    /// or the member with its contract, `onEvent(ViewContract.tapped, …)` and
    /// `addHandler(ViewContract.tapped.token, …)`, resolved as `propertyKeys`
    /// resolves one.
    ///
    /// The sibling of `propertyKeys`: a modifier whose whole body is an
    /// `addHandler` writes no property, so the modifier guard cannot see it.
    static func handlerKeys(in file: String) throws -> Set<String> {
        handlerKeys(inSource: try text(in: file))
    }

    /// `handlerKeys(in:)` over a source's text.
    static func handlerKeys(inSource text: String) -> Set<String> {
        let source = text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.drop(while: { $0 == " " }) }
            .filter { !$0.hasPrefix("//") }
            .joined(separator: "\n")

        // Character-wise, the way `nodeTypes` reads its members: the token ends
        // at the first character an identifier cannot hold; reading up to the
        // closing parenthesis would swallow a whole multi-line closure.
        var events: Set<String> = []
        var rest = Substring(source)

        while let found = rest.range(of: "addHandler(.") {
            rest = rest[found.upperBound...]
            let name = rest.prefix { $0.isLetter || $0.isNumber || $0 == "_" }

            if !name.isEmpty { events.insert(String(name)) }
        }

        return events.union(members(of: .event, in: source, after: #"\b(?:addHandler|onEvent)\(\s*"#))
    }

    /// Every library member of `kind` a source names right after one of the
    /// `openers` - `setValue(VisualElementContract.opacity`. The contract is
    /// found by its type's name among `LibraryContracts.all` and the member by
    /// its name there, so a name no library contract declares is no member.
    private static func members(of kind: MemberFacts.Kind, in source: String, after openers: String) -> Set<String> {
        let regex = try! NSRegularExpression(pattern: "(?:\(openers))(\\w+)\\.(\\w+)")
        var found: Set<String> = []

        for match in regex.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
            let contract = String(source[Range(match.range(at: 1), in: source)!])
            let member = String(source[Range(match.range(at: 2), in: source)!])

            if libraryKinds[contract]?[member] == kind { found.insert(member) }
        }

        return found
    }

    /// Every library member's kind, under its contract type's name and its
    /// own: `libraryKinds["VisualElementContract"]?["opacity"] == .property`.
    private static let libraryKinds: [String: [String: MemberFacts.Kind]] = {
        var kinds: [String: [String: MemberFacts.Kind]] = [:]

        for contract in LibraryContracts.all {
            for case let member as any DeclaredMember in contract.members {
                kinds[String(describing: contract), default: [:]][member.name] = member.facts.kind
            }
        }

        return kinds
    }()

    /// Every node type a source file describes: each node it builds, built
    /// through its contract - `Node(contract: TextContract.self)` - the one
    /// road a library source builds a node by
    /// (`testEveryNodeIsBuiltThroughItsContract`). A contract is named for its
    /// node type with `Contract` after it (`testEveryNodeTypeIsItsContractsName`),
    /// so the scan takes the suffix off; a name without it, a generic slot's
    /// `Slot.self`, is no contract the scan can read.
    ///
    /// Read TWICE, the second time with every space and newline taken out: a
    /// call wrapped over two lines is the same call, and a type visible only
    /// in the wrapped form would be one no guard ever asked about.
    static func nodeTypes(in file: String) throws -> Set<String> {
        nodeTypes(inSource: try text(in: file))
    }

    /// `nodeTypes(in:)` over a source's text.
    static func nodeTypes(inSource source: String) -> Set<String> {
        let squeezed = source.components(separatedBy: .whitespacesAndNewlines).joined()
        var types: Set<String> = []

        for read in [source, squeezed] {
            var rest = Substring(read)

            while let range = rest.range(of: "Node(contract:") {
                rest = rest[range.upperBound...].drop { $0 == " " }
                let name = rest.prefix { $0.isLetter || $0.isNumber }

                if name.hasSuffix("Contract"), rest.dropFirst(name.count).hasPrefix(".self") {
                    types.insert(String(name.dropLast("Contract".count)))
                }
            }
        }

        return types
    }

    /// One of the library's own source files, read as text - found by its name
    /// wherever it sits, the names being unique across the sources, or by its
    /// path under the sources, `Views/Text/Text.swift`.
    static func text(in file: String) throws -> String {
        let found = try allSources().filter { $0.path == file || $0.path.hasSuffix("/" + file) }
        guard found.count == 1, let source = found.first else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "\(file): \(found.count) found"])
        }

        return source.text
    }

    /// A source's file name, without the folders it stands in: `Core/Contract/Tokens.swift` is `Tokens.swift`.
    static func name(of path: String) -> String {
        String(path.split(separator: "/").last ?? "")
    }

    /// The names one vocabulary's tokens stand for, read off Tokens.swift:
    /// a token stands under its member's name, and a node type's is that name
    /// capitalized - `"PropertyKey"` answers `fontSize`, `"NodeType"` answers `Text`.
    static func tokenNames(of vocabulary: String) throws -> Set<String> {
        tokenNames(of: vocabulary, in: try text(in: "Tokens.swift"))
    }

    /// The same, read off the text of Tokens.swift a caller already holds.
    static func tokenNames(of vocabulary: String, in source: String) -> Set<String> {
        var names: Set<String> = []
        var inside = false

        for line in source.split(separator: "\n") {
            let code = line.trimmingCharacters(in: .whitespaces)

            if code == "@_spi(Host) public extension \(vocabulary) {" {
                inside = true
            } else if inside, code == "}" {
                inside = false
            } else if inside, code.hasPrefix("static let "), let equals = code.range(of: " = ") {
                let member = code[code.index(code.startIndex, offsetBy: "static let ".count)..<equals.lowerBound]
                    .trimmingCharacters(in: CharacterSet(charactersIn: "`"))
                names.insert(vocabulary == "NodeType" ? member.prefix(1).uppercased() + member.dropFirst() : member)
            }
        }

        return names
    }

    /// Every one of the library's sources, wherever it sits.
    ///
    /// Found by walking, not listed - the same rule the build follows, so a new
    /// subdirectory is covered without anything being told about it.
    ///
    /// The path is reported with FORWARD slashes on every platform: the walk
    /// yields backslashes on Windows, and a caller comparing against a written
    /// path - `hasSuffix("/Tokens.swift")` - would match nothing there.
    ///
    /// Read once per run: nothing changes the sources while the suite runs,
    /// and a guard that asks `text(in:)` for each file of a walk would
    /// otherwise read the whole tree once per file.
    static func allSources() throws -> [(path: String, text: String)] {
        try librarySources.get()
    }

    private static let librarySources = Result { try readAllSources() }

    private static func readAllSources() throws -> [(path: String, text: String)] {
        var found: [(path: String, text: String)] = []

        // The core's sources under their own paths; the host layer's and the foundation's under their modules' names.
        for (prefix, root) in [("", sources), ("StateUIHost/", hostSources), ("StateUIFoundation/", foundationSources)] {
            guard let walk = FileManager.default.enumerator(atPath: root.path) else {
                throw WalkReadAlmostNothing(root: root.path, read: 0)
            }
            for case let name as String in walk where name.hasSuffix(".swift") {
                let text = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
                found.append((path: prefix + name.replacingOccurrences(of: "\\", with: "/"), text: text))
            }
        }

        return try refusingAlmostNothing(found.sorted { $0.path < $1.path }, readFrom: sources, moreThan: 150)
    }

    /// Every Swift runtime's sources: the host layer, `lib/StateUI/StateUI.Host/Sources`,
    /// and the package of each Swift host, for the guards that hold every
    /// runtime to one architecture. A path is relative to `lib/StateUI/` and written
    /// with forward slashes - `StateUI.Host/Sources/Motion/Animator.swift`.
    static func runtimeSources() throws -> [(path: String, text: String)] {
        let lib = repository.appendingPathComponent("lib/StateUI")
        let roots = [
            "StateUI.Host/Sources", "StateUI.Apple/Sources", "StateUI.AppKit/Sources", "StateUI.UIKit/Sources",
            "StateUI.Android/Sources", "StateUI.WinUI/Sources", "StateUI.GTK/Sources", "StateUI.Web/Sources",
        ]
        var found: [(path: String, text: String)] = []

        for root in roots {
            let url = lib.appendingPathComponent(root)
            for file in try files(under: url, entering: { _ in true }) where file.hasSuffix(".swift") {
                let text = try String(contentsOf: url.appendingPathComponent(file), encoding: .utf8)
                found.append((path: "\(root)/\(file)", text: text))
            }
        }

        return try refusingAlmostNothing(found.sorted { $0.path < $1.path }, readFrom: lib, moreThan: 35)
    }

    /// Every Swift source of the backends under `lib/Backends` - each package's sources and tests - by its path
    /// from the repository.
    static func backendSources() throws -> [(path: String, text: String)] {
        let backends = repository.appendingPathComponent("lib/Backends")
        var found: [(path: String, text: String)] = []
        guard let walk = FileManager.default.enumerator(atPath: backends.path) else { return [] }
        for case let name as String in walk where name.hasSuffix(".swift") && !name.contains(".build/") {
            let text = try String(contentsOf: backends.appendingPathComponent(name), encoding: .utf8)
            found.append((path: "lib/Backends/\(name.replacingOccurrences(of: "\\", with: "/"))", text: text))
        }
        return found.sorted { $0.path < $1.path }
    }

    /// The test sources of the library, its foundation, the Gallery, the host
    /// layer and its benchmarks, every host's suite and driver, and the
    /// conformance suite they share, so a guard can ask whether some test names
    /// a thing there; the tool's, the editor's, HelloWorld's and application
    /// testing's suites stand apart.
    static func testSources() throws -> [(path: String, text: String)] {
        var found: [(path: String, text: String)] = []

        let targets = [
            ("StateUITests", repository.appendingPathComponent("lib/StateUI/Core/Tests")),
            ("StateUIFoundationTests", repository.appendingPathComponent("lib/StateUI/Foundation/Tests")),
            ("GalleryTests", repository.appendingPathComponent("apps/Gallery/Tests/GalleryTests")),
            ("StateUIAppKitTests", repository.appendingPathComponent("lib/StateUI/StateUI.AppKit/Tests")),
            ("StateUIUIKitTests", repository.appendingPathComponent("lib/StateUI/StateUI.UIKit/Tests/Sources")),
            ("StateUIAndroidTests", repository.appendingPathComponent("lib/StateUI/StateUI.Android/Tests/Sources")),
            ("StateUIWinUITests", repository.appendingPathComponent("lib/StateUI/StateUI.WinUI/Testing/Tests")),
            ("StateUIWinUIDriver", repository.appendingPathComponent("lib/StateUI/StateUI.WinUI/Testing/Sources/StateUIWinUIDriver")),
            ("StateUIGTKTests", repository.appendingPathComponent("lib/StateUI/StateUI.GTK/Testing/Tests")),
            ("StateUIGTKDriver", repository.appendingPathComponent("lib/StateUI/StateUI.GTK/Testing/Sources/StateUIGTKDriver")),
            ("StateUIWebTests", repository.appendingPathComponent("lib/StateUI/StateUI.Web/Testing/Tests")),
            ("StateUIHostTests", repository.appendingPathComponent("lib/StateUI/StateUI.Host/Tests")),
            ("StateUIHostBenchmarks", repository.appendingPathComponent("lib/StateUI/StateUI.Host/Benchmarks")),
            ("StateUIConformance", repository.appendingPathComponent("lib/StateUI/StateUI.Conformance/Sources")),
            ("StateUIConformanceTests", repository.appendingPathComponent("lib/StateUI/StateUI.Conformance/Tests")),
        ]

        for (target, root) in targets {

            guard let walk = FileManager.default.enumerator(atPath: root.path) else {
                throw WalkReadAlmostNothing(root: root.path, read: 0)
            }

            for case let name as String in walk where name.hasSuffix(".swift") {
                let text = try String(
                    contentsOf: root.appendingPathComponent(name), encoding: .utf8)
                found.append((
                    path: "\(target)/\(name.replacingOccurrences(of: "\\", with: "/"))",
                    text: text))
            }
        }

        return try refusingAlmostNothing(found.sorted { $0.path < $1.path }, readFrom: repository, moreThan: 90)
    }


    /// Node types described under Views/ that are not VIEWS.
    ///
    /// A ToolbarButton and the menu types are items - a caption, a picture and
    /// something to run - and they belong to a PAGE rather than sitting in
    /// one, so they have no case and no style. Their modifiers are exercised
    /// by `PageBarTests`, which is where a page is described.
    ///
    /// A TextSpan is one run of text inside a Text - text and a font, and no
    /// opacity, no margin, no size - so it can neither be built alone nor
    /// styled. TextSpans is the collection holding the runs. Both are exercised by
    /// the Text case, which builds them.
    ///
    /// ContextMenu is the one written by a MODIFIER rather than by a type:
    /// `.contextMenu` on any view appends it. It is a menu, not a view - and
    /// the entries in it are the menu bar's, already here. Covered by
    /// ContextMenuTests rather than by a control case, for the reason the
    /// toolbar's are: there is no control to build one on. A Sheet is written
    /// by a modifier too, and stands over the window rather than in a view:
    /// SheetTests covers it.
    /// A Marker is a map's marker - a label, an address and a point - so it
    /// cannot be built alone or styled, and its modifiers are exercised by the
    /// Map case, which builds both.
    static let notViews: Set<String> = [
        "TextSpans", "TextSpan",
        "ToolbarGroup", "ToolbarButton", "ToolbarLabel", "ToolbarSearchField", "ToolbarToggle", "ToolbarSpacer", "ControlContent", "MenuBar",
        "Menu", "Overlay", "MenuItem", "MenuToggle", "MenuSeparator", "MenuPicker", "MenuHeading", "ButtonMenu",
        "ContextMenu", "Popover", "Sheet",
        "MapMarker", "ScrollEdge",
    ]

    /// The files of the shared view tier: the tiers every view wears, whose
    /// properties one case covers rather than every control's.
    /// Design: docs/design/views/tiers.md#the-shared-view-tier
    static let sharedTier = [
        "PropertyContainer.swift", "ModifiableElement.swift", "VisualElement.swift",
        "VisualElement+Properties.swift", "VisualElement+Accessibility.swift", "View.swift",
        "View+Placement.swift", "View+Gestures.swift", "LayoutElement.swift", "StackElement.swift",
        "Shape.swift", "FilledShape.swift", "CorneredShape.swift", "TextInput.swift",
    ]

    /// The files under Views/ that describe controls, by name: a file's folder
    /// is its topic, and a guard reads it by the name the sources keep unique.
    ///
    /// Application.swift, Node+Page.swift, Node+Window.swift and the style
    /// files describe the application, the window and the page a view stands
    /// on and the styles its controls are given - none a control, and each with
    /// tests of its own; the shared tier's files and ViewBuilder.swift describe
    /// no type at all.
    ///
    /// NavigationStack.swift and TabView.swift are the same kind of thing: a
    /// PAGE arranges other pages, so there is no control to build one on and
    /// nothing about it can be styled - what they do is a stack and a set of
    /// tabs, and NavigationStackTests and TabViewTests are where those are
    /// checked.
    ///
    /// The shared tier's files STAY IN, describing no type of their own: their
    /// property keys are the shared tier, which `testEveryModifierIsExercised`
    /// reads and `testTheSharedTierIsCoveredOnce` unwraps a case for. Skipping
    /// them would leave three guards asking about nothing.
    ///
    /// The walk RECURSES, as the build's own glob does: a control added in a
    /// folder under Views/ compiles, and one this could not see would be a
    /// control no guard ever asked about.
    static func controlSources() throws -> [String] {
        let views = sources.appendingPathComponent("Views")
        let skipped: Set = [
            "Application.swift", "Node+Page.swift", "Node+Window.swift", "ViewBuilder.swift",
            "Style.swift", "Styling+Properties.swift", "StyleBuilder.swift", "StyleSheet.swift",
            "StyleTarget.swift", "ControlState.swift",
            "StyleTarget+ControlStates.swift",
            "NavigationStack.swift", "TabView.swift", "SidebarView.swift",
        ]

        guard let walk = FileManager.default.enumerator(atPath: views.path) else {
            throw WalkReadAlmostNothing(root: views.path, read: 0)
        }
        var found: [String] = []

        for case let path as String in walk {
            let name = Self.name(of: path.replacingOccurrences(of: "\\", with: "/"))

            guard name.hasSuffix(".swift"), !skipped.contains(name) else { continue }

            found.append(name)
        }

        return try refusingAlmostNothing(found.sorted(), readFrom: views, moreThan: 40)
    }

    /// What a walk found, refused unless it read more than `floor` files - a
    /// floor well under what the tree holds, so a walk that moved or filters
    /// everything out fails where it is read.
    private static func refusingAlmostNothing<Found>(
        _ found: [Found], readFrom root: URL, moreThan floor: Int
    ) throws -> [Found] {
        guard found.count > floor else { throw WalkReadAlmostNothing(root: root.path, read: found.count) }

        return found
    }
}

extension String {
    /// The pieces `occurrences(between:and:)` finds, but only where `opening` starts a WORD.
    ///
    /// `set(.` is the private setter a type that cannot write `setValue` keeps
    /// - and it is also the tail of `offset(.` and `inset(.`, which set
    /// nothing. Requiring the character before it to be one an identifier
    /// cannot contain is what tells the two apart.
    func words(before opening: String, upTo closing: String) -> [String] {
        var found: [String] = []
        var rest = Substring(self)

        while let start = rest.range(of: opening) {
            let previous = rest[..<start.lowerBound].last
            rest = rest[start.upperBound...]

            guard let end = rest.range(of: closing) else { break }

            if previous == nil || !(previous!.isLetter || previous!.isNumber || previous! == "_") {
                found.append(String(rest[..<end.lowerBound]))
            }

            rest = rest[end.upperBound...]
        }

        return found
    }

    /// Every piece of text between an opening marker and the next closing one.
    /// An empty opening marker means "from here". The ONE copy of this helper,
    /// internal so every guard reading a source reads it with the same eyes.
    func occurrences(between opening: String, and closing: String) -> [String] {
        var found: [String] = []
        var rest = Substring(self)

        while true {
            if opening.isEmpty {
                guard let end = rest.range(of: closing) else { break }
                found.append(String(rest[..<end.lowerBound]))
                return found
            }

            guard let start = rest.range(of: opening) else { break }
            rest = rest[start.upperBound...]

            guard let end = rest.range(of: closing) else { break }
            found.append(String(rest[..<end.lowerBound]))
            rest = rest[end.upperBound...]
        }

        return found
    }
}

extension HostPatch {
    /// The child patch for an identity, or nil when the message says nothing
    /// about it - which is the usual answer and the one worth asserting.
    func child(_ id: ElementID) -> HostPatch? {
        children.first { $0.id == id }
    }

    func child(_ id: String) -> HostPatch? { child(.named(id)) }

    var propertyKeys: [PropertyKey] { properties.keys.sorted() }
}

extension ElementID: CustomStringConvertible {
    public var description: String {
        switch self {
        case .numbered(let value): return "\(value)"
        case .named(let value): return "\"\(value)\""
        }
    }
}

/// A label, as short as the tests need one.
@MainActor
func label(_ text: String, id: String? = nil) -> Node {
    Node(type: "Text", id: id, properties: ["text": .string(text)])
}

/// A button with a click handler, for the tests about handler ids.
@MainActor
func button(_ text: String, id: String? = nil, onClicked: @escaping @MainActor () throws -> Void) -> Node {
    var node = Node(type: "Button", id: id, properties: ["text": .string(text)])
    node.addHandler("clicked", onClicked)
    return node
}

@MainActor
func stack(_ children: [Node], id: String? = nil) -> Node {
    Node(type: "Stack", id: id, children: children)
}

/// Runs the closure with the system theme set to `theme`, and puts back
/// whatever it was.
///
/// The theme is what the differ reads as it builds an element wearing a pair
/// - see Color.swift - so this is how a test asks for the other half.
/// The provider is the one the host pushes into, which is exactly what a real
/// theme change writes.
@MainActor
func withTheme(_ theme: Theme, _ body: () -> Void) {
    let held = StandardEnvironment.application.info.theme
    StandardEnvironment.application.info.theme = theme
    defer { StandardEnvironment.application.info.theme = held }

    body()
}

/// Says where a number stands, the way the HOST says it: through the typed
/// boundary, on the channel the state rides - a whole value on a plain state or
/// a feed, the named parts of a channel on a moving property - so a test walks
/// the path a report walks rather than a shortcut of its own.
///
/// - Parameters:
///   - number: which number, by the number it was issued.
///   - lanes: the value, lane by lane; a channel's value, destination and
///     velocity in that order.
///   - mask: which of those lanes are being said. All of them, unless said; a
///     channel's are said a part at a time.
@MainActor
func moved(_ number: Int32, to lanes: [Double], mask: UInt64 = ~0) {
    guard let attachment = hostAttachment(of: number) else {
        return XCTFail("state \(number) rides no host channel")
    }

    guard attachment.door == .animated else {
        XCTAssertTrue(
            HostBoundary.report(.lanes(lanes), through: attachment),
            "the host's report of state \(number) was refused")
        return
    }

    guard let standing = HostBoundary.value(for: attachment).flatMap(HostBoundary.channelLanes(from:)) else {
        return XCTFail("state \(number) holds no channel lanes")
    }

    // A channel's lanes are its value, destination and velocity, one group each.
    let width = standing.value.count
    let groups: [(named: HostChannelLaneGroups, standing: [Double])] = [
        (.value, standing.value), (.destination, standing.destination), (.velocity, standing.velocity),
    ]
    var said: [[Double]] = []
    var update: HostChannelLaneGroups = []

    for (index, group) in groups.enumerated() {
        let range = (index * width)..<((index + 1) * width)
        let named = range.contains { mask & (UInt64(1) << UInt64($0)) != 0 }

        if named, range.upperBound <= lanes.count {
            said.append(Array(lanes[range]))
            update.insert(group.named)
        } else {
            said.append(group.standing)
        }
    }

    XCTAssertEqual(
        mask & ~((UInt64(1) << UInt64(width * 3)) - 1), 0,
        "a host reports a channel's value, destination and velocity, never its law")

    let reported = HostChannelLanes(
        value: said[0], destination: said[1], velocity: said[2],
        law: standing.law, completion: standing.completion, stopped: standing.stopped)

    XCTAssertTrue(
        HostBoundary.report(reported, updating: update, through: attachment),
        "the host's report of state \(number) was refused")
    // The host shows the frame it reported: the readings of it are taken then.
    HostBoundary.frameApplied(at: Renderer.shared.board.frameTime)
}

/// Says where the user SCROLLED a scroller to, the way the HOST says it for a
/// channel the user moved: where it is AND where it is going, and standing
/// still - with the law, the waiter and the stop counter left as they were.
///
/// - Parameters:
///   - number: which number, by the number it was issued.
///   - point: where the user left the offset.
@MainActor
func slid(_ number: Int32, to point: Point) {
    moved(number, to: [point.x, point.y, point.x, point.y, 0, 0], mask: 0b111111)
}

/// Says what the user TYPED into a field the host carries the text of, the
/// way the host says it: the words whole.
///
/// - Parameters:
///   - number: which number, by the number it was issued.
///   - text: what was typed.
@MainActor
func typed(_ number: Int32, _ text: String) {
    guard let attachment = hostAttachment(of: number) else {
        return XCTFail("state \(number) rides no host channel")
    }

    XCTAssertTrue(
        HostBoundary.report(.string(text), through: attachment),
        "the host's report of state \(number) was refused")
}

/// The channel a host would be handed a state on, both ways, or nil where no
/// host rides it.
@MainActor
private func hostAttachment(of number: Int32) -> HostStateAttachment? {
    guard let storage = Renderer.shared.storage(of: number), let kind = storage.door else { return nil }

    return HostStateAttachment(state: number, direction: .inOut, door: kind, laneKind: storage.laneKind)
}

/// The same, for a value of one lane.
@MainActor
func moved(_ number: Int32, to value: Double) {
    moved(number, to: [value], mask: 1)
}

/// Says where a THUMB was dragged to, the way the host's tie says it for a
/// value it walks: the value and its destination together, and a
/// speed of nought - so nothing is left to travel.
@MainActor
func dragged(_ number: Int32, to value: Double) {
    moved(number, to: [value, value, 0], mask: 0b111)
}

/// What a state holds, read back the way the host reads it.
///
/// - Parameters:
///   - number: which number, by the number it was issued.
///   - kind: what to read it as.
/// - Returns: the value, or nothing where the state has gone, rides no host
///   channel, or does not make one.
@MainActor
func standing<Value: CarriedValue>(_ number: Int32, as kind: Value.Type) -> Value? {
    hostAttachment(of: number)
        .flatMap(HostBoundary.value(for:))
        .flatMap(Value.init(carried:))
}

extension RenderedNode {
    /// Whether the view reads where its layout puts it, or where it is `drawn`.
    func reads(frameOf drawn: Bool) -> Bool {
        shown.contains { $0.property == (drawn ? .presentationFrame : .layoutFrame) }
    }

    /// Tells the view's readings of its frame that it is `numbers`, and takes them.
    func stands(_ numbers: MemberValue, drawn: Bool = false) {
        for reading in shown where reading.property == (drawn ? .presentationFrame : .layoutFrame) { reading.tell(numbers) }
        HostBoundary.frameApplied(at: 0)
    }
}
