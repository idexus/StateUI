// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `NavigationStackContract` on a host: the top page of the path shows, named on the window; the user's way back
/// takes it off the path, which is heard.
@_spi(Host) public enum NavigationStackFamily: ConformanceFamily {
    public static let name = "NavigationStack"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("standsAloneShowingItsRoot", proves: [
                VerdictSubject(NavigationStackContract.self),
            ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Text")]) { s in
                let frames = Received<[Double]>()
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Root").onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                    } destination: { _ in Text("Pushed") }
                }
                s.settle { MemberCases.laidOut(frames) }
                s.expect(MemberCases.laidOut(frames), true, "its root laid out in the window")
            },
            ConformanceCase("theTopPageOfThePathShows", proves: [
                VerdictSubject(NavigationStackContract.self),
            ], needs: [VerdictSubject(PageElementContract.title, on: "Page")]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) {
                        PhasePage(title: "Root", log: Received())
                    } destination: { number in PhasePage(title: "Detail \(number)", log: Received()) }
                }
                let window = try s.element(ofType: WindowContract.nodeType)
                try s.settle { try s.held(WindowContract.title, on: window) == "Root" }
                s.expect(try s.held(WindowContract.title, on: window), "Root", "the root names the window")

                path.wrappedValue = [7]
                try s.settle { try s.held(WindowContract.title, on: window) == "Detail 7" }
                s.expect(try s.held(WindowContract.title, on: window), "Detail 7", "the pushed page names it")
            },
            ConformanceCase("theUsersWayBackIsHeardAndShortensThePath", proves: [
                VerdictSubject(NavigationStackContract.popped),
            ]) { s in
                let path = State(wrappedValue: [1, 2])
                s.start {
                    NavigationStack(path.projectedValue) {
                        Text("Root")
                    } destination: { number in Text("Page \(number)") }
                }
                let stack = try s.element(ofType: NavigationStackContract.nodeType)

                try s.perform(.goBack, on: stack)
                s.settle { path.wrappedValue == [1] }
                s.expect(path.wrappedValue, [1], "one page back")
                try s.perform(.goBack, on: stack)
                s.settle { path.wrappedValue.isEmpty }
                s.expect(path.wrappedValue, [], "and back to the root")
            },
        ]
    }
}
