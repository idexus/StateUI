// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How many items the list shows and whether it shows at all, which a test changes.
private enum Shown {
    nonisolated(unsafe) static var count = 100
    nonisolated(unsafe) static var list = true
}

private struct AwaitedScrollApplication: Application {
    var body: some Scene { WindowGroup { AwaitedScrollPage() } }
}

private struct AwaitedScrollPage: View {
    var body: some View {
        VStack {
            if Shown.list { ItemsView(0..<Shown.count) { Text("\($0)") } }
            Text("Below")
        }
    }
}

/// A native cell as the host layer holds it.
@MainActor
private final class Cell: ItemHolder {
    var identity: String?
    var shown: MountedElement?

    func hold(_ identity: String, _ item: MountedElement?) -> Bool {
        defer { (self.identity, shown) = (identity, item) }
        return shown !== item
    }

    func letGo() {
        identity = nil
        shown = nil
    }
}

/// A scroll the program's caller awaits, over the real core: answered once its item stands, and its caller's
/// cancellation as anything else takes the list first - nothing leaves a caller waiting.
@MainActor
final class AwaitedScrollTests: XCTestCase {
    private var runtime: HostRuntime!
    private var holders: ItemHolders!

    /// What each awaited scroll came to, in the order they came: `stood`, `ended` or the error thrown.
    private var heard: [String] = []

    override func setUp() async throws {
        (Shown.count, Shown.list) = (100, true)
        AwaitedScrollApplication.register()
        runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
    }

    /// A scroll asked as a handler asks it: the call the host is handed for it.
    private func asked(_ name: String) throws -> HostActCall {
        Task.immediate { @MainActor in
            do {
                _ = try await Renderer.shared.call(.scrollTo)
                self.heard.append("\(name) stood")
            } catch is CancellationError {
                self.heard.append("\(name) ended")
            } catch {
                self.heard.append("\(name) threw \(error)")
            }
        }
        return try XCTUnwrap(runtime.core.takeActCalls().first { $0.act == .scrollTo })
    }

    /// Lets every caller resumed so far run on: a caller nothing answered stays where it waits, and the test says so
    /// rather than waiting with it.
    private func resumes() async {
        for _ in 0..<20 { await Task.yield() }
    }

    private func token(_ position: Int) -> String {
        holders.entries.sections.flatMap(\.items)[position]
    }

    /// The caller waits while a cell waits for its entry and is answered at the pass that lets the item go - after
    /// that pass, whose stand comes before the caller's next line.
    func testTheCallerResumesAsTheItemStands() async throws {
        let waiting = Cell()
        holders.hold(token(79), in: waiting)
        holders.hold(token(80), in: Cell())
        waiting.shown = nil
        let scroll = try asked("80")
        holders.scroll(to: token(80), alignment: .start, answering: scroll)

        XCTAssertNotNil(holders.laidOut(), "a cell waits")
        await resumes()
        XCTAssertEqual(heard, [], "nothing stands yet")

        holders.childrenChanged()
        XCTAssertNotNil(holders.laidOut(), "the last pass still stands it")
        XCTAssertEqual(heard, [], "the answer runs nothing before the pass returns")
        await resumes()
        XCTAssertEqual(heard, ["80 stood"])
        XCTAssertNil(holders.laidOut(), "let go")
    }

    /// A later scroll ends the one before it, and the user's move ends the later one: each caller hears its
    /// cancellation and none waits on.
    func testALaterScrollOrTheUsersMoveEndsTheScrollUnderWay() async throws {
        let far = try asked("far")
        holders.scroll(to: token(90), alignment: .start, answering: far)
        let near = try asked("near")
        holders.scroll(to: token(10), alignment: .start, answering: near)
        await resumes()
        XCTAssertEqual(heard, ["far ended"])

        holders.userScrolled()
        await resumes()
        XCTAssertEqual(heard, ["far ended", "near ended"])
        XCTAssertNil(holders.laidOut(), "nothing held")
    }

    /// A scroll to an item the list no longer holds ends at once; one whose item leaves on the way ends as it leaves.
    func testAScrollWhoseItemIsGoneEnds() async throws {
        let gone = try asked("gone")
        holders.scroll(to: "no such item", alignment: .start, answering: gone)
        await resumes()
        XCTAssertEqual(heard, ["gone ended"])
        XCTAssertNil(holders.laidOut(), "nothing held")

        let leaving = try asked("leaving")
        holders.scroll(to: token(90), alignment: .start, answering: leaving)
        Shown.count = 50
        Renderer.shared.setNeedsRender()
        runtime.pump.turn()
        holders.takeEntries()
        await resumes()
        XCTAssertEqual(heard, ["gone ended", "leaving ended"])
    }

    /// The list leaving the page ends the scroll its caller awaits.
    func testAScrollWhoseListLeavesEnds() async throws {
        let scroll = try asked("80")
        holders.scroll(to: token(80), alignment: .start, answering: scroll)
        Shown.list = false
        Renderer.shared.setNeedsRender()
        runtime.pump.turn()
        await resumes()
        XCTAssertEqual(heard, ["80 ended"])
    }
}
