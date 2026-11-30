// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SidebarViewContract` on a host: the sidebar beside the detail shows as the binding says; the user hiding or showing
/// it is heard on the binding, the program's is shown; the sidebar stands on the material of its place; and it stands
/// as the root of a sheet as of a window.
@_spi(Host) public enum SidebarViewFamily: ConformanceFamily {
    public static let name = "SidebarView"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("standsAloneShowingItsDetail", proves: [
                VerdictSubject(SidebarViewContract.self),
            ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Text")]) { s in
                let frames = Received<[Double]>()
                s.start {
                    SidebarView {
                        Text("Sidebar")
                    } detail: { WideDetail(Text("Detail").onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }) }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                }
                s.settle { MemberCases.laidOut(frames) }
                s.expect(MemberCases.laidOut(frames), true, "its detail laid out in the window")
            },
            ConformanceCase("theSidebarStandsBesideTheDetail", proves: [
                VerdictSubject(SidebarViewContract.showsSidebar),
            ]) { s in
                s.start {
                    SidebarView {
                        Text("Sidebar").id("sidebar")
                    } detail: { WideDetail(Text("Detail").id("detail")) }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                }
                let split = try s.element(ofType: SidebarViewContract.nodeType)

                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == true }
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("detail")), true)
                s.expect(try s.held(SidebarViewContract.showsSidebar, on: split), true)
            },
            ConformanceCase("theUsersHidingIsHeardOnTheBinding", proves: [
                VerdictSubject(SidebarViewContract.showsSidebar), VerdictSubject(SidebarViewContract.showsSidebarChanged),
            ]) { s in
                let open = State(wrappedValue: true)
                s.start {
                    SidebarView { Text("Sidebar") } detail: { WideDetail(Text("Detail")) }.showsSidebar(open.projectedValue)
                }
                let split = try s.element(ofType: SidebarViewContract.nodeType)
                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == true }

                try s.perform(.toggle, on: split)
                s.settle { !open.wrappedValue }
                s.expect(open.wrappedValue, false, "the user hid it")
                // A host sliding the sidebar out closes its pane once it has.
                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == false }
                s.expect(try s.held(SidebarViewContract.showsSidebar, on: split), false)

                try s.perform(.toggle, on: split)
                s.settle { open.wrappedValue }
                s.expect(open.wrappedValue, true, "and showed it again")
            },
            ConformanceCase("theProgramsHidingIsShown", proves: [
                VerdictSubject(SidebarViewContract.showsSidebar),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let open = State(wrappedValue: true)
                s.start {
                    SidebarView {
                        Text("Sidebar")
                    } detail: {
                        WideDetail(VStack { Button("Hide").onClicked { open.wrappedValue = false }.id("hide") })
                    }
                    .showsSidebar(open.projectedValue)
                }
                let split = try s.element(ofType: SidebarViewContract.nodeType)
                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == true }

                try s.perform(.activate, on: s.element("hide"))
                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == false }
                s.expect(try s.held(SidebarViewContract.showsSidebar, on: split), false)
            },
            ConformanceCase("standsAsTheRootOfASheet", proves: [
                VerdictSubject(SidebarViewContract.self), VerdictSubject(SidebarViewContract.showsSidebar),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(SheetContract.self)]) { s in
                let (presented, open) = (State(wrappedValue: false), State(wrappedValue: true))
                s.start {
                    VStack { Button("Open").onClicked { presented.wrappedValue = true }.id("open") }
                        .sheet(isPresented: presented.projectedValue) {
                            SidebarView {
                                Text("Sidebar")
                            } detail: {
                                WideDetail(VStack { Button("Hide").onClicked { open.wrappedValue = false }.id("hide") })
                            }
                            .showsSidebar(open.projectedValue)
                        }
                }
                try s.perform(.activate, on: s.element("open"))
                s.settle { (try? s.element(ofType: SidebarViewContract.nodeType)) != nil }
                let split = try s.element(ofType: SidebarViewContract.nodeType)
                try s.settle {
                    try s.held(SidebarViewContract.showsSidebar, on: split) == true
                        && s.held(VisualElementContract.isVisible, on: s.element("hide")) == true
                }
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("hide")), true, "its detail in the sheet")
                s.expect(try s.held(SidebarViewContract.showsSidebar, on: split), true, "its sidebar beside it")

                try s.perform(.activate, on: s.element("hide"))
                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == false }
                s.expect(try s.held(SidebarViewContract.showsSidebar, on: split), false, "hidden as the program says")
            },
            standsOn(SidebarViewContract.sidebarBackground, "theSidebarStandsOnItsMaterialBesideTheDetail") {
                $0.sidebarBackground($1)
            },
            standsOn(SidebarViewContract.sidebarOverlayBackground, "theSidebarStandsOnItsOverlayMaterialOverTheDetail") {
                $0.sidebarOverlayBackground($1)
            },
            overlayUnsaid,
            follows(SidebarViewContract.sidebarBackground, "theSidebarFollowsAMaterialStateBesideTheDetail") {
                $0.sidebarBackground($1)
            },
            follows(SidebarViewContract.sidebarOverlayBackground, "theSidebarFollowsAMaterialStateOverTheDetail") {
                $0.sidebarOverlayBackground($1)
            },
            offersItsToggle(fromAState: false, "theBarOffersTheSidebarsToggleAsTheTreeSays"),
            offersItsToggle(fromAState: true, "theBarOffersTheSidebarsToggleAsAStateSays"),
            placeIsHeard(startingOver: true, "theSidebarsPlaceIsHeardOnAStateSayingOver"),
            placeIsHeard(startingOver: false, "theSidebarsPlaceIsHeardOnAStateSayingBeside"),
        ]
    }

    /// The sidebar view's bar offers no toggle for the sidebar while the sidebar view says so, and offers it once it says
    /// otherwise - as the tree says it, or from a state handed on as `$x`.
    @MainActor
    private static func offersItsToggle(fromAState: Bool, _ name: String) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(SidebarViewContract.showsSidebarToggle)], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let offered = State(wrappedValue: false)
            s.start {
                let split = SidebarView {
                    Text("Sidebar")
                } detail: {
                    WideDetail(VStack { Button("Offer").onClicked { offered.wrappedValue = true }.id("offer") })
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
                return fromAState
                    ? split.showsSidebarToggle(offered.projectedValue)
                    : split.showsSidebarToggle(offered.wrappedValue)
            }
            let split = try s.element(ofType: SidebarViewContract.nodeType)
            try s.settle { try s.held(SidebarViewContract.showsSidebarToggle, on: split) == false }
            s.expect(try s.held(SidebarViewContract.showsSidebarToggle, on: split), false, "no toggle while it offers none")

            try s.perform(.activate, on: s.element("offer"))
            try s.settle { try s.held(SidebarViewContract.showsSidebarToggle, on: split) == true }
            s.expect(try s.held(SidebarViewContract.showsSidebarToggle, on: split), true, "the toggle once it offers it")
        }
    }

    /// Where the host stands the sidebar - over the detail or beside it - is heard on the state its place drives,
    /// whatever the state said first: in a wide window, then in one narrower than every desktop's breakpoint. Of the
    /// two cases, one starts on the place the host does not stand it in, so every host proves the report.
    @MainActor
    private static func placeIsHeard(startingOver first: Bool, _ name: String) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(SidebarViewContract.sidebarOverlays)], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let over = State(wrappedValue: first)
            s.start {
                SidebarView {
                    Text("Sidebar")
                } detail: {
                    WideDetail(NarrowingButton())
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
                .sidebarOverlays(into: over.projectedValue)
            }
            let split = try s.element(ofType: SidebarViewContract.nodeType)
            try s.settle { try s.held(SidebarViewContract.sidebarOverlays, on: split) == over.wrappedValue }
            s.expect(over.wrappedValue, try s.held(SidebarViewContract.sidebarOverlays, on: split),
                     "where the sidebar stands in a wide window")

            try s.perform(.activate, on: s.element("narrow"))
            try s.settle { try s.held(SidebarViewContract.sidebarOverlays, on: split) == over.wrappedValue }
            s.expect(over.wrappedValue, try s.held(SidebarViewContract.sidebarOverlays, on: split),
                     "and in a narrow one")
        }
    }

    /// The sidebar stands on the material `member` says from a state handed on as `$x` - the color the state holds,
    /// then the one written into it: a material's channel.
    @MainActor
    private static func follows(
        _ member: ElementProperty<SidebarViewContract, Material>, _ name: String,
        _ write: @escaping @MainActor (SidebarView, Binding<Material>) -> SidebarView.Modified
    ) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(member)], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let (first, changed) = (Material.color(Color(hex: 0x0F766E)), Material.color(Color(hex: 0x512BD4)))
            let value = State(wrappedValue: first)
            s.start {
                write(SidebarView {
                    Text("Sidebar")
                } detail: {
                    WideDetail(VStack { Button("Change").onClicked { value.wrappedValue = changed }.id("change") })
                }
                .showsSidebar(State(wrappedValue: true).projectedValue), value.projectedValue)
            }
            let split = try s.element(ofType: SidebarViewContract.nodeType)
            try s.settle { try s.held(member, on: split) == first }
            s.expect(try s.held(member, on: split), first, "the material the state holds")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(member, on: split) == changed }
            s.expect(try s.held(member, on: split), changed, "the material written into it")
        }
    }

    /// The sidebar over the detail that its sidebar view says nothing of stands on its window's background, as any
    /// surface over the page does, and follows it.
    @MainActor
    private static var overlayUnsaid: ConformanceCase {
        ConformanceCase("theSidebarOverTheDetailStandsOnTheWindowsBackgroundUnsaid", proves: [
            VerdictSubject(SidebarViewContract.sidebarOverlayBackground),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(BackgroundElementContract.background, on: WindowContract.self)]) { s in
            let (first, changed) = (Material.color(Color(hex: 0x2A2154)), Material.color(Color(hex: 0x0F766E)))
            s.start {
                SidebarView {
                    Text("Sidebar")
                } detail: {
                    GroundingDetail(first: first, changed: changed)
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let split = try s.element(ofType: SidebarViewContract.nodeType)
            try s.settle { try s.held(SidebarViewContract.sidebarOverlayBackground, on: split) == first }
            s.expect(try s.held(SidebarViewContract.sidebarOverlayBackground, on: split), first, "the window's background")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(SidebarViewContract.sidebarOverlayBackground, on: split) == changed }
            s.expect(try s.held(SidebarViewContract.sidebarOverlayBackground, on: split), changed, "the one the tree changed it to")
        }
    }

    /// The sidebar stands on the material `member` says - the color it starts with, then the one the tree changes
    /// it to.
    @MainActor
    private static func standsOn(
        _ member: ElementProperty<SidebarViewContract, Material>, _ name: String,
        _ write: @escaping @MainActor (SidebarView, Material) -> SidebarView.Modified
    ) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(member)], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let (first, changed) = (Material.color(Color(hex: 0x0F766E)), Material.color(Color(hex: 0x512BD4)))
            let value = State(wrappedValue: first)
            s.start {
                write(SidebarView {
                    Text("Sidebar")
                } detail: {
                    WideDetail(VStack { Button("Change").onClicked { value.wrappedValue = changed }.id("change") })
                }
                .showsSidebar(State(wrappedValue: true).projectedValue), value.wrappedValue)
            }
            let split = try s.element(ofType: SidebarViewContract.nodeType)
            try s.settle { try s.held(member, on: split) == first }
            s.expect(try s.held(member, on: split), first, "the material it starts with")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(member, on: split) == changed }
            s.expect(try s.held(member, on: split), changed, "the material the tree changed it to")
        }
    }
}

/// A button narrowing the window below every desktop's breakpoint for a sidebar beside the detail; a window the
/// system sizes stays as it is.
private struct NarrowingButton: View {
    @Environment(\.window) private var window

    var body: some View {
        let window = self.window
        return VStack { Button("Narrow").onClicked { window.width = 360 }.id("narrow") }
    }
}

/// A sidebar view's detail writing its window's background as it is made, and the one its button changes it to.
private struct GroundingDetail: View {
    let first: Material
    let changed: Material
    @Environment(\.window) private var window

    var body: some View {
        let (window, first, changed) = (self.window, first, changed)
        return WideDetail(VStack { Button("Change").onClicked { window.background = changed }.id("change") })
            .onCreated { window.background = first }
    }
}

/// A sidebar view's detail in a window wide enough for every desktop host to stand the sidebar beside it: in a
/// narrower one a host may lay the sidebar over the detail, and closed.
private struct WideDetail: View {
    let detail: any View

    @Environment(\.window) private var window

    init(_ detail: any View) {
        self.detail = detail
    }

    var body: some View {
        let window = self.window
        return VStack { AnyView(detail) }
            .onCreated {
                window.width = 1016
                window.height = 700
            }
    }
}
