// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An arrangement's own insets: around its pages, in the order written, and standing as the pages change.
extension SafeAreaInsetFamily {
    @MainActor
    static var aroundAnArrangement: [ConformanceCase] {
        [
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
