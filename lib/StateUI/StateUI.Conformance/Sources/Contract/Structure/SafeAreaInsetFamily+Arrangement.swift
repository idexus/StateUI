// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An arrangement's own insets: around its pages, in the order written, and standing as the pages change.
extension SafeAreaInsetFamily {
    @MainActor
    static var aroundAnArrangement: [ConformanceCase] {
        [
            ConformanceCase("aStacksFirstInsetWrittenLaterStandsAroundIt", proves: [
                VerdictSubject(SafeAreaInsetContract.self), VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                let (plays, path) = (State(wrappedValue: false), State(wrappedValue: [Int]()))
                s.start(reducesMotion: true) { LatePlayer(plays: plays, path: path) }
                let page = try s.element("page 0")
                let foot = { let place = try s.place(of: page); return place.y + place.height }
                s.settle { (try? foot()).map { $0 > 60 } == true }
                let alone = try foot()

                plays.wrappedValue = true
                s.settle { (try? foot()).map { abs($0 - alone + 60) < 1 } == true }
                s.expect(try s.element("page 0") === page, true, "the same page all along")
                s.expect(try foot(), alone - 60, within: 1, "the pages end above the player")
                s.expect(try s.place(of: s.element("player")).height, 60, within: 1, "the player stands")

                plays.wrappedValue = false
                s.settle { (try? foot()).map { abs($0 - alone) < 1 } == true }
                s.expect(try foot(), alone, within: 1, "its room the pages' again")
            },
            railInATab,
            ConformanceCase("aPagesTopReadsZeroInItsSafeArea", proves: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                for framed in [true, false] {
                    let seen = Received<Rect>()
                    s.start {
                        if framed {
                            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                                Rectangle().fill(.red).samples(\.layoutFrame[in: .safeArea]) { seen.values.append($0) }
                                    .pageTitle("Page")
                            } destination: { _ in Text("Next") }
                            .safeAreaInset(edge: .top) { band("banner", 40) }
                        } else {
                            Rectangle().fill(.red).samples(\.layoutFrame[in: .safeArea]) { seen.values.append($0) }
                                .toolbar { Button("Add") {} }
                        }
                    }
                    s.settle { seen.values.last.map { abs($0.y) < 1 && $0.height > 0 } == true }
                    s.expect(seen.values.last?.y ?? -1, 0, within: 1,
                             framed ? "under a stack's banner" : "on a window's one page, under its bar")
                }
            },
            ConformanceCase("ofTwoInsetsOverlappingTheLastWrittenStandsOver", proves: [
                VerdictSubject(SafeAreaInsetContract.spacing),
            ]) { s in
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { shown(0) } destination: { shown($0) }
                        .safeAreaInset(edge: .bottom) { Rectangle().fill(.green).height(40).id("inner") }
                        .safeAreaInset(edge: .bottom, spacing: -10) { Rectangle().fill(.blue).height(40).id("outer") }
                }
                let (inner, outer) = (try s.element("inner"), try s.element("outer"))
                let overlap = { try s.place(of: inner).y + s.place(of: inner).height - s.place(of: outer).y }
                s.settle { (try? abs(overlap() - 10) < 1) == true }
                s.expect(abs(try overlap() - 10) < 1, true, "the inner 10 into the outer: \(try overlap())")
                s.expect(try s.reaches(outer, at: Point(x: 50, y: 5)), true, "the last written over the other, as on a view")
            },
            ConformanceCase("aStacksInsetGrownMovesItsPages", proves: [
                VerdictSubject(SafeAreaInsetContract.self), VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                let tall = State(wrappedValue: 40.0)
                s.start(reducesMotion: true) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        ScrollView { Rectangle().fill(.red).height(3000) }.id("rows").pageTitle("Rows")
                    } destination: { shown($0) }
                        .safeAreaInset(edge: .top) { band("banner", tall.wrappedValue) }
                        .safeAreaInset(edge: .bottom) { band("player", 60) }
                }
                let (banner, player, rows) = (try s.element("banner"), try s.element("player"), try s.element("rows"))
                let stands = { (height: Double) in
                    let (top, foot, page) = (try s.place(of: banner), try s.place(of: player), try s.place(of: rows))
                    return abs(top.height - height) < 1 && page.y >= top.y + top.height - 1
                        && page.y + page.height <= foot.y + 1
                }
                for height in [40.0, 100, 40] {
                    tall.wrappedValue = height
                    s.settle { (try? stands(height)) == true }
                    s.expect(try stands(height), true, "the banner \(height) tall: \(try s.place(of: banner)), "
                        + "\(try s.place(of: rows)), \(try s.place(of: player))")
                }
            },
            ConformanceCase("aStacksInsetStandsItsPagesApartOrOverThem", proves: [
                VerdictSubject(SafeAreaInsetContract.spacing),
            ]) { s in
                let spacing = State(wrappedValue: 0.0)
                s.start(reducesMotion: true) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { shown(0) } destination: { shown($0) }
                        .safeAreaInset(edge: .bottom, spacing: spacing.wrappedValue) { band("player", 60) }
                }
                let player = try s.element("player")
                let foot = { let page = try s.place(of: s.element("page 0")); return page.y + page.height }
                s.settle { (try? abs(foot() - s.place(of: player).y)) ?? 9 < 1 && (try? s.place(of: player).height) ?? 0 > 59 }
                let touching = try foot()
                for apart in [16.0, -10] {
                    spacing.wrappedValue = apart
                    try s.settle { try abs(foot() - (touching - apart)) < 1 }
                    s.expect(try foot(), touching - apart, within: 1, "the page's foot, \(apart) from the player")
                }
            },
            ConformanceCase("aStacksInsetsStandAroundItsPagesAsOneIsPushed", proves: [
                VerdictSubject(SafeAreaInsetContract.self), VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) { shown(0) } destination: { shown($0) }
                        .safeAreaInset(edge: .top) { band("banner", 40) }
                        .safeAreaInset(edge: .bottom) { band("player", 60) }
                }
                try standAround(s) { path.wrappedValue = $0 == 0 ? [] : [$0] }
            },
            ConformanceCase("tabsInsetsStandAroundTheirPagesAsAnotherIsChosen", proves: [
                VerdictSubject(SafeAreaInsetContract.self), VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                let tab = State(wrappedValue: 0)
                s.start {
                    TabView([0, 1]) { shown($0) }
                        .selection(tab.projectedValue)
                        .safeAreaInset(edge: .top) { band("banner", 40) }
                        .safeAreaInset(edge: .bottom) { band("player", 60) }
                }
                try standAround(s) { tab.wrappedValue = $0 }
            },
            ConformanceCase("aStacksInsetGoneGivesItsRoomToThePages", proves: [
                VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                let shows = State(wrappedValue: true)
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { shown(0) } destination: { shown($0) }
                        .safeAreaInset(edge: .bottom) { band("player", 60).isVisible(shows.wrappedValue) }
                }
                let foot = { let page = try s.place(of: s.element("page 0")); return page.y + page.height }
                let player = try s.element("player")
                s.settle { (try? abs(foot() - s.place(of: player).y)) ?? 9 < 1 && (try? s.place(of: player).height) ?? 0 > 59 }
                let above = try foot()
                shows.wrappedValue = false
                try s.settle { try abs(foot() - above - 60) < 1 }
                s.expect(try abs(foot() - above - 60) < 1, true, "its room the page's: \(above) to \(try foot())")
                // Shown again at once, as it still fades where it stood: its own size never turned.
                shows.wrappedValue = true
                try s.settle { try abs(foot() - above) < 1 }
                s.expect(try abs(foot() - above) < 1, true, "and back: \(try foot())")
            },
            ConformanceCase("aSidebarViewsInsetsStandAroundItsDetail", proves: [
                VerdictSubject(SafeAreaInsetContract.self), VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                s.start {
                    SidebarView { Text("Menu").pageTitle("Menu") } detail: { shown(0) }
                        .safeAreaInset(edge: .top) { band("banner", 40) }
                        .safeAreaInset(edge: .bottom) { band("player", 60) }
                }
                try standAround(s, turn: nil)
            },
            ConformanceCase("aFieldInAStacksInsetKeepsTheKeyboardThroughAPush", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [
                VerdictSubject(FocusElementContract.focus, on: "TextField"),
                VerdictSubject(FocusElementContract.isFocusedChanged, on: "TextField"),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let (path, typed) = (State(wrappedValue: [Int]()), State(wrappedValue: ""))
                let (handle, heard) = (FocusHandle(), Received<Bool>())
                s.start {
                    NavigationStack(path.projectedValue) { shown(0) } destination: { shown($0) }
                        .safeAreaInset(edge: .bottom) {
                            HStack {
                                ViewDressing.wearing(TextField(typed.projectedValue).placeholder("Message"), handle)
                                    .onEvent(FocusElementContract.isFocusedChanged) { heard.values.append($0) }
                                    .id("field")
                                Button("Focus", policy: .ignoreWhileRunning) { _ = try await handle.focus() }
                                    .id("focus")
                            }
                        }
                }
                let field = try s.element("field")
                try s.perform(.activate, on: s.element("focus"))
                s.settle { heard.values == [true] }
                s.expect(heard.values, [true], "the keyboard came to the field")

                path.wrappedValue = [1]
                s.settle { (try? s.place(of: s.element("page 1")).width > 0) == true }
                s.expect(try s.focused(field), true, "the field keeps the keyboard, another page shown")
                s.expect(heard.values, [true], "and hears no going")
            },
        ]
    }

    /// Page `number`, filled to its safe area.
    @MainActor
    private static func shown(_ number: Int) -> some View {
        Rectangle().fill(.red).id("page \(number)").pageTitle("Page \(number)")
    }

    @MainActor
    private static func band(_ id: String, _ height: Double) -> some View {
        Rectangle().fill(.blue).height(height).id(id)
    }

    /// The banner stands over the page shown and the player under it, each as tall as it asks; `turn`, where there is one,
    /// shows page 1, page 0 and page 1 again between them, and neither moves from one to the next.
    @MainActor
    private static func standAround(_ s: CaseHarness, turn: ((Int) -> Void)?) throws {
        let (banner, player) = (try s.element("banner"), try s.element("player"))
        let bands = { (banner: try s.place(of: banner), player: try s.place(of: player)) }
        let between = { (number: Int) in
            let (page, bands) = (try s.place(of: s.element("page \(number)")), try bands())
            return abs(bands.banner.height - 40) < 1 && abs(bands.player.height - 60) < 1 && page.height > 0
                && page.y >= bands.banner.y + bands.banner.height - 1 && page.y + page.height <= bands.player.y + 1
        }
        s.settle { (try? between(0)) == true }
        s.expect(try between(0), true, "page 0 between them: \(try bands()), \(try s.place(of: s.element("page 0")))")
        guard let turn else { return }
        // The first turn stands the window's own bars at rest, so each later one tells of the bands alone.
        var stood: (banner: Rect, player: Rect)?
        for number in [1, 0, 1] {
            turn(number)
            s.settle { (try? between(number)) == true }
            s.expect(try between(number), true, "page \(number) between them: \(try bands())")
            let now = try bands()
            if let stood {
                s.expect(now.banner, stood.banner, within: 1, "page \(number): the banner where it stood")
                s.expect(now.player, stood.player, within: 1, "page \(number): the player where it stood")
            }
            stood = now
        }
    }
}

extension SafeAreaInsetFamily {
    /// A stack in a tab, with a rail 80 wide at its start: the rail stands where the reading starts, the stack's page
    /// beside it.
    @MainActor
    private static var railInATab: ConformanceCase {
        ConformanceCase("aStacksRailInATabStandsAtItsStart", proves: [VerdictSubject(SafeAreaInsetContract.edge)]) { s in
            s.start {
                TabView([0]) { _ in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { shown(0) } destination: { shown($0) }
                        .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(80).id("rail") }
                }
            }
            let (rail, page) = (try s.element("rail"), try s.element("page 0"))
            @MainActor func beside() -> Bool {
                guard let bar = try? s.place(of: rail), let shown = try? s.place(of: page) else { return false }
                return abs(bar.width - 80) < 1 && shown.width > 0 && bar.x + 80 <= shown.x + 1
            }
            s.settle(until: beside)
            s.expect(beside(), true, "the rail at \(try s.place(of: rail)), the page at \(try s.place(of: page))")
        }
    }
}

/// A stack whose one inset comes as a state says, the stack itself the same all along.
private struct LatePlayer: View {
    let plays: State<Bool>
    let path: State<[Int]>

    var body: some View {
        let stack = NavigationStack(path.projectedValue) {
            Rectangle().fill(.red).id("page 0").pageTitle("Page 0")
        } destination: { number in
            Rectangle().fill(.red).id("page \(number)").pageTitle("Page \(number)")
        }
        return plays.wrappedValue
            ? stack.safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(60).id("player") } : stack
    }
}
