// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `WindowCloseElementContract` on a host: a page, and an arrangement standing as its window's page, is asked before
/// its window closes - a program's `close()` it refuses throws, the window standing with what it held, and closes it
/// once it agrees - each case made for every element wearing the tier.
@_spi(Host) public enum WindowCloseElementFamily: ConformanceFamily {
    public static let name = "WindowCloseElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(WindowCloseElementContract.self).map(answers)
    }

    /// `element`, standing as its window's page, answers whether the window closes: a close it refuses says so and
    /// leaves the window with the count it held; one it agrees to closes the window. Asked once each time.
    @MainActor
    static func answers(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).answersWhetherItsWindowCloses", proves: [
            VerdictSubject(WindowCloseElementContract.windowCloseRequested, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let asking = Asking()
            s.start { AskedPage.standing(as: element, asking) }
            let windows = { s.elements(ofType: WindowContract.nodeType).count }

            try s.perform(.activate, on: s.element("count"))
            try s.settle { try s.held(TextElementContract.text, on: s.element("counted")) == "1" }
            try s.perform(.activate, on: s.element("close"))
            s.settle { asking.said.values == ["refused"] }
            s.expect(asking.said.values, ["refused"], "the close it refused said so")
            s.expect(asking.answers.values, [false], "asked once")
            s.expect(windows(), 1, "its window stands")
            s.expect(try s.held(TextElementContract.text, on: s.element("counted")), "1", "with what it held")

            asking.agrees = true
            try s.perform(.activate, on: s.element("close"))
            s.settle { windows() == 0 }
            s.expect(windows(), 0, "its window closed once it agreed")
            s.expect(asking.answers.values, [false, true], "asked once more")
        }
    }
}

/// What a page asked before its window closes answers, each answer it gave, and what each program's close said.
@MainActor
final class Asking {
    var agrees = false
    let answers = Received<Bool>()
    let said = Received<String>()

    /// The page's answer, noted.
    func answer() -> Bool {
        answers.values.append(agrees)
        return agrees
    }
}

/// A page that counts, closes its window through the window's session and says what that threw - what an element
/// asked before its window closes shows.
struct AskedPage: View {
    @Environment(\.window) private var window
    @State private var count = 0
    let asking: Asking

    var body: some View {
        VStack {
            Text("\(count)").id("counted")
            Button("Count") { count += 1 }.id("count")
            Button("Close", policy: .ignoreWhileRunning) {
                do {
                    try await window.close()
                } catch WindowError.closeRefused {
                    asking.said.values.append("refused")
                }
            }
            .id("close")
        }
    }

    /// The page standing as its window's page in an element of `element`'s kind, which answers `asking` - said on
    /// the page's view where it is a page of its own, on the arrangement where it is one.
    @MainActor
    static func standing(as element: String, _ asking: Asking) -> AnyView {
        let page = AskedPage(asking: asking)
        let answer: @MainActor () async throws -> Bool = { asking.answer() }
        switch element {
        case "NavigationStack":
            return AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) { page }
                destination: { _ in Text("Pushed") }.onWindowCloseRequested(answer))
        case "SidebarView":
            return AnyView(SidebarView { Text("Sidebar") }
                detail: { page }.showsSidebar(State(wrappedValue: true).projectedValue).onWindowCloseRequested(answer))
        case "TabView":
            return AnyView(TabView([0]) { _ in page }.onWindowCloseRequested(answer))
        default:
            return AnyView(page.onWindowCloseRequested(answer))
        }
    }
}
