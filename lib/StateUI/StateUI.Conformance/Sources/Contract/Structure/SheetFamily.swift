// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SheetContract` on a host: a page a view presents stands over the window, the page beneath hearing it stopped
/// showing, and one presented in it over it, whatever the window arranges beneath; it closes every way it can, each
/// written onto its state - the user's way back, the application's write, the view presenting it leaving, the sheet
/// holding it closing - by a flag and by a value alike.
@_spi(Host) public enum SheetFamily: ConformanceFamily {
    public static let name = "Sheet"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aSheetStandsOverTheWindowAndOneInItOverIt", proves: [
                VerdictSubject(SheetContract.self),
            ], needs: [VerdictSubject(PageContract.disappearing), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let states = SheetStates()
                states.shows.wrappedValue = false
                states.inner.wrappedValue = false
                states.note.wrappedValue = nil
                s.start { SheetsPage(states: states) }

                try s.perform(.activate, on: s.element("present"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: s.element("outer")) == true }
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("outer")), true, "the sheet shown")
                s.expect(states.log.values.contains("beneath disappearing"), true, "the page beneath stopped showing")

                try s.perform(.activate, on: s.element("presentInner"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: s.element("inner")) == true }
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("inner")), true, "the one in it shown")
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("outer")), true, "over the first")
            },
            ConformanceCase("aSheetAtItsPagesSizeHoldsTheBarAtItsFootToo", proves: [
                VerdictSubject(SheetContract.self),
            ], needs: [VerdictSubject(ToolbarGroupContract.barEdge), VerdictSubject(ViewContract.layoutFrame, on: "Text")]) { s in
                let frames = Received<[Double]>()
                s.start(reducesMotion: true) {
                    Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                        VStack { Rectangle().width(300).height(200) }
                            .hearsLayoutFrame { frames.values.append($0) }
                            .toolbar(.bottom) { ToolbarButton("Keep").id("keep") }
                    }
                }
                // The room its page has, as far as it asked for it: the bar stands beside that, never in it.
                let room = { min(frames.values.last?[3] ?? 0, 200) }
                s.settle { room() == 200 }
                s.expect(room(), 200, "the page's room is what it asked")
            },
            ConformanceCase("aSheetStandsOverAPageArrangedBeneathIt", proves: [
                VerdictSubject(SheetContract.self),
            ], needs: [VerdictSubject(SidebarViewContract.self), VerdictSubject(NavigationStackContract.self)]) { s in
                let shows = State(wrappedValue: false)
                let (signedIn, path) = (State(wrappedValue: false), State(wrappedValue: [Int]()))
                s.start { ArrangedBeneath(shows: shows, signedIn: signedIn, path: path) }
                @MainActor func sheetReached() throws -> Bool {
                    shows.wrappedValue = true
                    try s.settle { try s.isShown("sheet") }
                    let sheet = try s.element("sheet")
                    // A sheet still entering its window - the platform's presentation - is waited for, not read as
                    // unreachable.
                    try s.settle { try s.reaches(sheet, at: Point(x: 20, y: 20)) }
                    return try s.reaches(sheet, at: Point(x: 20, y: 20))
                }

                // A sheet over the first page, taken away; the window arranged anew - a sidebar beside a stack -
                // and the next sheet over it; taken away, a page pushed, and the next over that.
                s.expect(try sheetReached(), true, "a sheet over the first page")
                shows.wrappedValue = false
                s.settle { (try? s.element("sheet")) == nil }
                signedIn.wrappedValue = true
                try s.settle { try s.isShown("inbox") }
                s.expect(try sheetReached(), true, "a sheet over the window arranged since")
                shows.wrappedValue = false
                s.settle { (try? s.element("sheet")) == nil }
                path.wrappedValue = [1]
                try s.settle { try s.isShown("pushed") }
                s.expect(try sheetReached(), true, "a sheet over a page pushed since")
            },
            ConformanceCase("aSheetClosedBeneathAnotherLeavesTheOneAbove", proves: [
                VerdictSubject(SheetContract.self),
            ]) { s in
                let (lower, upper) = (State(wrappedValue: true), State(wrappedValue: false))
                s.start { SheetsSideBySide(lower: lower, upper: upper) }
                @MainActor func reaches(_ id: String) throws -> Bool {
                    try s.settle { try s.isShown(id) }
                    let box = try s.element(id)
                    try s.settle { try s.reaches(box, at: Point(x: 20, y: 20)) }
                    return try s.reaches(box, at: Point(x: 20, y: 20))
                }

                s.expect(try reaches("lower"), true, "the first sheet")
                upper.wrappedValue = true
                s.expect(try reaches("upper"), true, "the one over it")
                lower.wrappedValue = false
                s.settle { (try? s.element("lower")) == nil }
                s.expect(try reaches("upper"), true, "the one above stands on as the one beneath it closes")
                upper.wrappedValue = false
                s.settle { (try? s.element("upper")) == nil }
                s.expect(try reaches("page"), true, "the page once both are gone")
                lower.wrappedValue = true
                s.expect(try reaches("lower"), true, "the first sheet again")
            },
        ]
    }
}

/// What `SheetsPage` presents by, each sheet shown at the start - the outer, the one in it and the value's over them -
/// and what its page beneath heard.
@MainActor
final class SheetStates {
    let presents = State(wrappedValue: true)
    let shows = State(wrappedValue: true)
    let inner = State(wrappedValue: true)
    let note = State<String?>(wrappedValue: "Inbox")
    let log = Received<String>()
}

/// A page presenting a sheet by a flag, one in it by another flag, and beside them one by a value; saying when it
/// shows and when it stops.
struct SheetsPage: View {
    let states: SheetStates

    var body: some View {
        let states = self.states
        return VStack {
            Text("beneath")
            if states.presents.wrappedValue {
                Button("Present") { states.shows.wrappedValue = true }
                    .id("present")
                    .sheet(isPresented: states.shows.projectedValue) {
                        VStack {
                            Text("Outer").id("outer")
                            Button("Another") { states.inner.wrappedValue = true }
                                .id("presentInner")
                                .sheet(isPresented: states.inner.projectedValue) {
                                    Text("Inner").id("inner")
                                }
                        }
                    }
                Text("Notes")
                    .sheet(item: states.note.projectedValue) { note in
                        Text(note).id("note")
                    }
            }
        }
        .onAppearing { states.log.values.append("beneath appearing") }
        .onDisappearing { states.log.values.append("beneath disappearing") }
    }
}

/// A page presenting two sheets by a flag each, the one shown last over the other: the page and each sheet a box a press
/// can reach.
struct SheetsSideBySide: View {
    let lower: State<Bool>
    let upper: State<Bool>

    var body: some View {
        VStack {
            Rectangle().fill(Color(hex: 0x374151)).width(240).height(160).id("page")
                .sheet(isPresented: lower.projectedValue) {
                    Rectangle().fill(Color(hex: 0x512BD4)).width(240).height(160).id("lower")
                }
            Text("Another")
                .sheet(isPresented: upper.projectedValue) {
                    Rectangle().fill(Color(hex: 0x0F766E)).width(240).height(160).id("upper")
                }
        }
    }
}

/// A window of one stack or, once `signedIn`, of a sidebar beside another - the pages `path` lists pushed on it -
/// presenting a sheet while `shows`: each page a box filling it and the sheet a box, all a press can reach.
struct ArrangedBeneath: View {
    let shows: State<Bool>
    let signedIn: State<Bool>
    let path: State<[Int]>

    var body: some View {
        let signedIn = self.signedIn.wrappedValue
        return ViewScope {
            if signedIn {
                SidebarView {
                    Text("Sections")
                } detail: {
                    NavigationStack(path.projectedValue) {
                        Rectangle()
                            .fill(Color(hex: 0x0F766E))
                            .id("inbox")
                    } destination: { _ in
                        Rectangle()
                            .fill(Color(hex: 0xC2410C))
                            .id("pushed")
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            } else {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Rectangle()
                        .fill(Color(hex: 0x374151))
                        .id("first")
                } destination: { _ in
                    Text("Next")
                }
            }
        }
        .sheet(isPresented: shows.projectedValue) {
            Rectangle()
                .fill(Color(hex: 0x512BD4))
                .width(240)
                .height(160)
                .id("sheet")
        }
    }
}
