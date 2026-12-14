// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What the window's page heard, in order; whether it is asked before its window closes, and what it answers.
@MainActor private var heard: [String] = []
@MainActor private var isAsked = true
@MainActor private var agrees = true

/// Whether the page of the switching application answers for its window's close: a state, so writing it builds the
/// page again with nothing else changed.
@MainActor
private final class Answering {
    @State var asked = false
}

@MainActor private var answering = Answering()

/// A page that answers for its window's close while a state says so, and shows the same view either way: one
/// identity in both branches, so nothing but the page's answer comes or goes.
private struct Switching: View {
    var body: some View {
        if answering.asked {
            Text("draft").id("draft").onWindowCloseRequested { true }
        } else {
            Text("draft").id("draft")
        }
    }
}

private struct SwitchingApplication: Application {
    var body: some Scene { WindowGroup { Switching() } }
}

/// A toolkit noting each render it is told to show, with whether the render touched the windows' chrome.
@MainActor
private final class Showing: RuntimeToolkit {
    var touched: [Bool] = []

    func presentRendered(touchedChrome: Bool) { touched.append(touchedChrome) }
    func presentFrame(movedChrome: Bool) {}
    func perform(_ call: HostActCall) {}
    func open(link address: String) {}
    func focus(_ element: MountedElement) {}
    func turn(_ toggle: MountedElement) {}
}

/// A window's page that says what it hears as its window goes, with the phase its window stands in then.
private struct Draft: View {
    @Environment(\.window) private var window

    var body: some View {
        let page = Text("draft")
            .onDisappearing { [window] in heard.append("disappearing, the window \(window.phase)") }
            .onDestroying { [window] in heard.append("destroying, the window \(window.phase)") }

        if isAsked {
            page.onWindowCloseRequested {
                heard.append("asked")
                return agrees
            }
        } else {
            page
        }
    }
}

private struct DraftApplication: Application {
    var body: some Scene { WindowGroup { Draft() } }
}

/// The user's request to close a window, as every host hands it to the host layer before its toolkit closes
/// anything: a window nothing in which is asked closes as its toolkit would, one a page of which is asked stays
/// until its pages agree, and then goes as a window its user closed goes.
/// Design: docs/design/host/runtime.md#a-window-asked-before-it-closes
@MainActor
final class WindowCloseRequestTests: XCTestCase {
    override func setUp() async throws {
        heard = []
        isAsked = true
        agrees = true
        answering = Answering()
    }

    /// Turns of the runtime until `done`, for a bounded while: a wait for the work.
    private func turn(_ runtime: HostRuntime, until done: () -> Bool = { true }) async {
        for _ in 0..<6 {
            runtime.pump.turn()
            await Task.yield()
        }
        for _ in 0..<10_000 {
            guard !done() else { break }
            runtime.pump.turn()
            try? await Task.sleep(nanoseconds: 200_000)
        }
    }

    private func open() async throws -> (HostRuntime, MountedElement) {
        Renderer.shared.setApplication(DraftApplication())
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        await turn(runtime)
        let window = try XCTUnwrap(runtime.tree.root?.windows.first)

        // As a host stands a window: in front, its page shown.
        runtime.windowStateChanged(window, inBackground: false, activated: true)
        window.pages.first?.setPagePresented(true, reason: .window)
        await turn(runtime)
        return (runtime, window)
    }

    private func windows(_ runtime: HostRuntime) -> Int {
        runtime.tree.root?.windows.count ?? 0
    }

    /// A window nothing in which is asked is the toolkit's to close: the rule says so, and sends the core nothing.
    func testAWindowNothingInWhichIsAskedIsItsToolkitsToClose() async throws {
        isAsked = false
        let (runtime, window) = try await open()

        XCTAssertFalse(HostRuntime.isAskedToClose(window))
        XCTAssertTrue(runtime.userAsksToClose(window), "the toolkit closes it as it would")
        await turn(runtime)

        XCTAssertEqual(windows(runtime), 1, "the rule itself closes nothing")
        XCTAssertEqual(heard, [])
    }

    /// A window a page of which is asked stays open - the host is told to keep it - until its pages agree; then the
    /// tree closes it.
    func testAWindowAskedStaysUntilItsPagesAgree() async throws {
        agrees = false
        let (runtime, window) = try await open()

        XCTAssertTrue(HostRuntime.isAskedToClose(window))
        XCTAssertFalse(runtime.userAsksToClose(window), "the host keeps it open")
        await turn(runtime) { heard == ["asked"] }
        await turn(runtime)

        XCTAssertEqual(heard, ["asked"])
        XCTAssertEqual(windows(runtime), 1, "refused: it stands")

        agrees = true
        XCTAssertFalse(runtime.userAsksToClose(window))
        await turn(runtime) { self.windows(runtime) == 0 }

        XCTAssertEqual(windows(runtime), 0, "the tree closed it once its page agreed")
        XCTAssertEqual(heard.filter { $0 == "asked" }.count, 2)
    }

    /// A window that closes once its page agreed tells what a window its user closed tells, in the same order:
    /// the two roads of a user's close are one to the page.
    func testAConsentedCloseTellsWhatAUsersCloseTells() async throws {
        isAsked = false
        var (runtime, window) = try await open()
        XCTAssertTrue(runtime.userAsksToClose(window))
        runtime.userClosed(window)
        await turn(runtime) { self.windows(runtime) == 0 }
        let closedByItsToolkit = heard

        heard = []
        isAsked = true
        (runtime, window) = try await open()
        XCTAssertFalse(runtime.userAsksToClose(window))
        await turn(runtime) { self.windows(runtime) == 0 }
        let closedOnceAgreed = heard.filter { $0 != "asked" }

        XCTAssertEqual(windows(runtime), 0)
        XCTAssertFalse(closedByItsToolkit.isEmpty, "the page hears its window go")
        XCTAssertEqual(closedOnceAgreed, closedByItsToolkit)
    }

    /// A page that comes to answer for its window's close, or no longer does, touches the window's chrome though
    /// it shows the same: a host whose toolkit's question stands only while a window is asked - the system's Back -
    /// follows the renders that touch the chrome, and reads the whole window on none other.
    func testAPageComingToBeAskedTouchesItsWindowsChrome() async throws {
        Renderer.shared.setApplication(SwitchingApplication())
        let runtime = HostRuntime.still()
        let toolkit = Showing()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        await turn(runtime)
        let window = try XCTUnwrap(runtime.tree.root?.windows.first)
        let words = try XCTUnwrap(window.first(type: .text))
        XCTAssertFalse(HostRuntime.isAskedToClose(window))

        for asked in [true, false] {
            toolkit.touched = []
            answering.asked = asked
            await turn(runtime) { HostRuntime.isAskedToClose(window) == asked }

            XCTAssertEqual(HostRuntime.isAskedToClose(window), asked)
            XCTAssertTrue(toolkit.touched.contains(true), "asked \(asked): the render touched the chrome")
            XCTAssertTrue(window.first(type: .text) === words, "the same view stands: its answer alone moved")
        }

        toolkit.touched = []
        await turn(runtime)
        XCTAssertFalse(toolkit.touched.contains(true), "a turn that changes nothing touches none")
    }

    /// The rule finds what is asked anywhere in the window, and nothing in a window that is not asked.
    func testWhatIsAskedIsFoundAnywhereInTheWindow() throws {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("application"), type: .application)
        var scene = HostPatch(id: .scene("1"), type: .scene)
        var asked = HostPatch(id: .named("asked"), type: .window)
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        var page = HostPatch(id: .named("page"), type: .page)
        page.events = .replace([.windowCloseRequested: 1])
        stack.children = .arranged([page])
        asked.children = .arranged([stack])
        var plain = HostPatch(id: .named("plain"), type: .window)
        plain.children = .arranged([HostPatch(id: .named("other"), type: .page)])
        scene.children = .arranged([asked, plain])
        root.children = .arranged([scene])
        runtime.tree.apply(root, complete: true)
        let windows = runtime.tree.root?.windows ?? []

        XCTAssertEqual(windows.map(HostRuntime.isAskedToClose), [true, false])
        XCTAssertTrue(runtime.userAsksToClose(windows[1]))
        XCTAssertTrue(
            runtime.userAsksToClose(windows[0]),
            "a window with no handler of its own for the request closes as its toolkit would: nothing would answer")
    }
}
