// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A sheet stands as large as its page asks, so what moves the page's measure - by a render or on a frame - has the toolkit
/// fit its sheets again, and nothing else does.
/// Design: docs/design/host/pages.md#a-sheets-size
@MainActor
final class SheetMeasureTests: XCTestCase {
    private final class Fitting: RuntimeToolkit {
        var fitted = 0
        var chrome = 0
        func fitSheets() { fitted += 1 }
        func presentRendered(touchedChrome: Bool) { if touchedChrome { chrome += 1 } }
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let toolkit = Fitting()

    private func shown() -> (HostRuntime, step: () -> Int) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        form = Form()
        Renderer.shared.setApplication(FormApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        let step = { [clock, toolkit] in
            let before = toolkit.fitted
            for _ in 0..<3 {
                clock.time += 16
                runtime.pump.turn()
                runtime.displayCycle.frame(now: clock.time)
            }
            return toolkit.fitted - before
        }
        _ = step()
        return (runtime, step)
    }

    func testWhatMovesThePagesMeasureFitsTheSheetAgain() {
        let (runtime, step) = shown()
        XCTAssertNotNil(runtime.tree.root?.first(type: .sheet)?.first(id: .named("form")))

        form.height = 320
        XCTAssertGreaterThan(step(), 0, "a height a state carries")
        form.words = "Two lines\nof words"
        XCTAssertGreaterThan(step(), 0, "words a render wrote")
        form.rows = 3
        XCTAssertGreaterThan(step(), 0, "rows that came")
        form.tall = true
        XCTAssertGreaterThan(step(), 0, "a view of another kind in its place")
    }

    /// Words grown by the size of text the user asks the platform for grow the page as any other.
    func testTheUsersTextSizeFitsTheSheetAgain() async {
        let (runtime, _) = shown()
        let before = toolkit.fitted

        runtime.textSizeChanged()
        for _ in 0..<100 {
            guard toolkit.fitted == before else { break }
            await Task.yield()
        }
        XCTAssertGreaterThan(toolkit.fitted, before)
    }

    /// A view taking the room it is given, come to the page or gone from it, turns whether the page asks a size of its own: the
    /// sheets are presented again, on the hosts too whose sheets read it as they are.
    func testAListComingOrGoingPresentsTheSheetAgain() {
        let (_, step) = shown()

        for ready in [true, false] {
            toolkit.chrome = 0
            form.takesRoom = ready
            _ = step()
            XCTAssertGreaterThan(toolkit.chrome, 0, ready ? "a list came" : "the list went")
        }
        toolkit.chrome = 0
        form.rows = 3
        _ = step()
        XCTAssertEqual(toolkit.chrome, 0, "a row like the others")
    }

    func testWhatMovesNoMeasureOfThePageLeavesTheSheet() {
        let (_, step) = shown()

        form.shade = 0.4
        XCTAssertEqual(step(), 0, "an opacity a state carries")
        form.under = 90
        XCTAssertEqual(step(), 0, "the page under the sheet")
        form.takesRoom = true
        _ = step()
        form.height = 400
        XCTAssertEqual(step(), 0, "a page holding a list asks no size")
    }
}

@MainActor private var form = Form()

@MainActor private final class Form {
    @State var height = 200.0
    @State var under = 40.0
    @State var shade = 1.0
    @State var words = "Words"
    @State var rows = 1
    @State var takesRoom = false
    @State var tall = false
}

private struct FormApplication: Application {
    var body: some Scene { WindowGroup { FormPage() } }
}

private struct FormPage: View {
    @State private var shown = true

    var body: some View {
        Rectangle().height(form.$under).sheet(isPresented: $shown) {
            VStack {
                Rectangle().height(form.$height).opacity(form.$shade)
                Text(form.words)
                ForEach(0..<form.rows) { Text("Row \($0)") }
                form.tall ? AnyView(Rectangle().height(300)) : AnyView(Text("Short"))
                if form.takesRoom { ItemsView([1, 2]) { Text("\($0)") } }
            }
            .id("form")
        }
    }
}
