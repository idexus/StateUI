// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `PageContract` on a host: a page shows its content, hears each phase of its life in order as pages are pushed
/// and popped over it, and stands with the bar, the way back and the background its view says of it - as a value,
/// and from a state the host follows.
@_spi(Host) public enum PageFamily: ConformanceFamily {
    public static let name = "Page"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aWindowsPageShowsItsContent", proves: [VerdictSubject(PageContract.self)]) { s in
                s.start { VStack { Text("On the page").id("label") } }

                _ = try s.element(ofType: PageContract.nodeType)
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("label")), true)
            },
            ConformanceCase("theRootAppearsAndIsNavigatedTo", proves: [
                VerdictSubject(PageContract.appearing), VerdictSubject(PageContract.navigatedTo),
            ]) { s in
                let log = Received<String>()
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        PhasePage(title: "Root", log: log)
                    } destination: { _ in PhasePage(title: "Pushed", log: log) }
                }

                s.settle { log.values == ["Root appearing", "Root navigatedTo"] }
                s.expect(log.values, ["Root appearing", "Root navigatedTo"])
            },
            ConformanceCase("aPushIsHeardByThePagesInOrder", proves: [
                VerdictSubject(PageContract.appearing), VerdictSubject(PageContract.disappearing), VerdictSubject(PageContract.navigatedTo),
                VerdictSubject(PageContract.navigatingFrom), VerdictSubject(PageContract.navigatedFrom),
            ]) { s in
                let path = State(wrappedValue: [Int]())
                let log = Received<String>()
                s.start {
                    NavigationStack(path.projectedValue) {
                        PhasePage(title: "Root", log: log)
                    } destination: { _ in PhasePage(title: "Pushed", log: log) }
                }
                s.settle { log.values.count == 2 }

                log.values = []
                path.wrappedValue = [1]
                s.settle { log.values.count == 5 }
                s.expect(log.values, [
                    "Root navigatingFrom", "Root disappearing", "Root navigatedFrom",
                    "Pushed appearing", "Pushed navigatedTo",
                ], "the root leaves before the pushed page comes")
            },
            ConformanceCase("aPopBringsThePageBeneathBack", proves: [
                VerdictSubject(PageContract.appearing), VerdictSubject(PageContract.navigatedTo),
            ]) { s in
                let path = State(wrappedValue: [1])
                let log = Received<String>()
                s.start {
                    NavigationStack(path.projectedValue) {
                        PhasePage(title: "Root", log: log)
                    } destination: { _ in PhasePage(title: "Pushed", log: log) }
                }
                s.settle { log.values.contains("Pushed navigatedTo") }

                log.values = []
                path.wrappedValue = []
                s.settle { log.values.suffix(2) == ["Root appearing", "Root navigatedTo"] }
                s.expect(Array(log.values.suffix(2)), ["Root appearing", "Root navigatedTo"], "the page beneath comes back")
            },
            ConformanceCase("aPageThePathCutsHearsItDisappearsAsItGoes", proves: [
                VerdictSubject(PageContract.disappearing),
            ]) { s in
                let path = State(wrappedValue: [1])
                let log = Received<String>()
                s.start {
                    NavigationStack(path.projectedValue) {
                        PhasePage(title: "Root", log: log)
                    } destination: { _ in
                        PhasePage(title: "Pushed", log: log).onDestroying { log.values.append("Pushed destroying") }
                    }
                }
                s.settle { log.values.contains("Pushed navigatedTo") }

                log.values = []
                path.wrappedValue = []
                s.settle { log.values.contains("Root navigatedTo") }
                s.expect(Array(log.values.prefix(2)), ["Pushed disappearing", "Pushed destroying"],
                         "the page the tree took away hears it goes, then that it is destroyed")
            },
            pushedHolds(PageContract.showsBackButton, false, then: true) { $0.showsBackButton($1) },
            pushedHolds(PageContract.backButtonTitle, "Notes", then: "All notes") { $0.backButtonTitle($1) },
            pushedHolds(PageContract.showsNavigationBar, false, then: true) { $0.showsNavigationBar($1) },
            // A title to show: a page with none shows nothing either way.
            pushedHolds(PageContract.showsTitle, false, then: true) { $0.pageTitle("Notes").showsTitle($1) },
            pushedFollows(PageContract.showsBackButton, false, then: true) { $0.showsBackButton($1) },
            pushedFollows(PageContract.backButtonTitle, "Notes", then: "All notes") { $0.backButtonTitle($1) },
            pushedFollows(PageContract.showsNavigationBar, false, then: true) { $0.showsNavigationBar($1) },
            pushedFollows(PageContract.showsTitle, false, then: true) { $0.pageTitle("Notes").showsTitle($1) },
            comesToTheStart("standsAtTheStartAsItsViewSays") { value in
                Saying(value: value, second: .start) { $0.pageTitle("Notes").pageTitlePosition($1) }
            },
            comesToTheStart("standsAtTheStartAsItsStateSays") { value in
                changing(value, to: .start).pageTitle("Notes").pageTitlePosition(value.projectedValue)
            },
            sheetsStackHolds(PageContract.showsCloseButton, false, then: true) { $0.showsCloseButton($1) },
            closesItsSheet,
        ]
    }

    /// `member` of the page a stack standing in a sheet shows holds what its view says, and what it says once its
    /// body - and nothing around it - is built again.
    @MainActor
    static func sheetsStackHolds<Value: HostRepresentable & Sendable & Equatable>(
        _ member: ElementProperty<PageContract, Value>, _ first: Value, then second: Value,
        _ say: @escaping @MainActor (Stack, Value) -> Stack
    ) -> ConformanceCase {
        ConformanceCase("Page.\(member.name).holdsWhatItsViewSaysInASheetsStack", proves: [
            VerdictSubject(member),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(PresentedElementContract.isPresented, on: SheetContract.self)]) { s in
            let value = State(wrappedValue: first)
            s.start {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Saying(value: value, second: second, say: say)
                    } destination: { _ in
                        Text("Next")
                    }
                }
            }
            try held(member, first, then: second, s)
        }
    }

    /// The user pressing the close button on the bar a stack brings to a sheet closes the sheet, false onto its
    /// state.
    @MainActor
    static var closesItsSheet: ConformanceCase {
        ConformanceCase("Page.showsCloseButton.closesTheSheetOntoItsState", proves: [
            VerdictSubject(PageContract.showsCloseButton),
        ], needs: [VerdictSubject(PresentedElementContract.isPresented, on: SheetContract.self)]) { s in
            let shows = State(wrappedValue: true)
            s.start {
                Text("Beneath").sheet(isPresented: shows.projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("In the sheet").pageTitle("Sheet")
                    } destination: { _ in
                        Text("Next")
                    }
                }
            }
            try s.settle { try s.held(PageContract.showsCloseButton, on: pushedPage(s)) == true }
            try s.perform(.close, on: pushedPage(s))
            s.settle { !shows.wrappedValue }
            s.expect(shows.wrappedValue, false, "the close written onto the sheet's state")
        }
    }

    /// `member` of a page pushed over the root holds what its view says, and what it says once its body - and
    /// nothing around it - is built again.
    @MainActor
    static func pushedHolds<Value: HostRepresentable & Sendable & Equatable>(
        _ member: ElementProperty<PageContract, Value>, _ first: Value, then second: Value,
        _ say: @escaping @MainActor (Stack, Value) -> Stack
    ) -> ConformanceCase {
        ConformanceCase("Page.\(member.name).holdsWhatItsViewSaysAndChanges", proves: [
            VerdictSubject(member),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let value = State(wrappedValue: first)
            s.start {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    Text("Root")
                } destination: { _ in
                    Saying(value: value, second: second, say: say)
                }
            }
            try held(member, first, then: second, s)
        }
    }

    /// `member` of a page pushed over the root holds the state its view says it from, and follows the state as it
    /// is written, no view built again.
    @MainActor
    static func pushedFollows<Value: HostRepresentable & CarriedValue & Sendable & Equatable>(
        _ member: ElementProperty<PageContract, Value>, _ first: Value, then second: Value,
        _ say: @escaping @MainActor (Stack, Binding<Value>) -> Stack
    ) -> ConformanceCase {
        ConformanceCase("Page.\(member.name).followsItsState", proves: [
            VerdictSubject(member),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let value = State(wrappedValue: first)
            s.start {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    Text("Root")
                } destination: { _ in
                    say(changing(value, to: second), value.projectedValue)
                }
            }
            try held(member, first, then: second, s)
        }
    }

    /// Words and a button writing `second` into `value`.
    @MainActor
    static func changing<Value>(_ value: State<Value>, to second: Value) -> Stack {
        VStack {
            Text("Page")
            Button("Change") { value.wrappedValue = second }.id("change")
        }
    }

    /// The title of a page pushed over the root stands at its bar's start once `page` says so - where it stood before
    /// is the platform's own place, which no host is held to.
    @MainActor
    static func comesToTheStart(
        _ aspect: String, _ page: @escaping @MainActor (State<TitlePosition>) -> any View
    ) -> ConformanceCase {
        ConformanceCase("Page.titlePosition.\(aspect)", proves: [
            VerdictSubject(PageContract.titlePosition),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let value = State(wrappedValue: TitlePosition.automatic)
            s.start {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    Text("Root")
                } destination: { _ in
                    AnyView(page(value))
                }
            }
            _ = try pushedPage(s)
            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(PageContract.titlePosition, on: pushedPage(s)) == .start }
            s.expect(try s.held(PageContract.titlePosition, on: pushedPage(s)), .start, "at the bar's start")
        }
    }

    /// The pushed page holds `first`, then `second` once the button is clicked.
    @MainActor static func held<Owner: Contract, Value: HostRepresentable & Equatable>(
        _ member: ElementProperty<Owner, Value>, _ first: Value, then second: Value, _ s: CaseHarness
    ) throws {
        let pushed = try pushedPage(s)
        try s.settle { try s.held(member, on: pushedPage(s)) == first }
        s.expect(try s.held(member, on: pushed), first, "what its view said")

        try s.perform(.activate, on: s.element("change"))
        try s.settle { try s.held(member, on: pushedPage(s)) == second }
        s.expect(try s.held(member, on: pushedPage(s)), second, "what it was changed to")
    }

    /// The page pushed over the root: the last page the tree holds.
    @MainActor static func pushedPage(_ s: CaseHarness) throws -> MountedElement {
        guard let page = s.elements(ofType: PageContract.nodeType).last else {
            throw DriverCannot("find a pushed page")
        }
        return page
    }
}

/// A page whose body says `value` of its page, and is built again - alone - when the button writes `second`.
struct Saying<Value: HostRepresentable & Sendable & Equatable>: View {
    let value: State<Value>
    let second: Value
    let say: @MainActor (Stack, Value) -> Stack

    var body: some View {
        say(PageFamily.changing(value, to: second), value.wrappedValue)
    }
}

/// A page saying each phase of its life, as its title and the phase.
struct PhasePage: View {
    let title: String
    let log: Received<String>

    var body: some View {
        let (title, log) = (self.title, self.log)
        return Text(title).pageTitle(title).loggingPhases(log, as: title)
    }
}
