// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) @testable import StateUIConformance
import XCTest

/// A driver that holds no keyboard and performs nothing passes no case needing the keyboard: a case proves its key
/// reached a view that holds it, not merely that nothing happened.
@MainActor final class IdleDriverTests: XCTestCase {
    /// A failed Android window copy after the red frame cannot prove Clear.
    func testAnUnavailableAndroidDrawingCannotProveClear() throws {
        try checkRelay(premultiplied: false)
    }

    /// Missing GTK renderer or texture data cannot prove Clear.
    func testAnUnavailableGTKDrawingCannotProveClear() throws {
        try checkRelay(premultiplied: true)
    }

    private func checkRelay(premultiplied: Bool) throws {
        let example = try XCTUnwrap(CanvasFamily.cases.first { $0.name == "aDrawingTheTreeEmptiesLeavesTheCanvasBare" })
        for frame: [UInt32]? in [nil, [], [0]] {
            let driver = IdleDriver()
            driver.canvas = true
            driver.relay = premultiplied
            driver.frameAfterClear = frame
            let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
            if frame == [0] {
                try example.body(harness)
                XCTAssertEqual(harness.failures, 0)
            } else {
                XCTAssertThrowsError(try example.body(harness)) { error in
                    XCTAssertEqual((error as? DriverCannot)?.ability, frame == nil
                        ? "read the colors of Canvas" : "obtain a complete drawing of Canvas")
                }
            }
            XCTAssertEqual(driver.changes, 1)
            XCTAssertEqual(driver.steps, frame == [] ? 150 : 0)
        }
    }

    /// Clear needs a completed transparent pixel. A pending drawing proves neither transparency nor ink.
    func testAnIncompleteDrawingCannotProveTheCanvasCleared() throws {
        let example = try XCTUnwrap(CanvasFamily.cases.first { $0.name == "aDrawingTheTreeEmptiesLeavesTheCanvasBare" })
        for afterClear in [true, false] {
            let driver = IdleDriver()
            driver.canvas = true
            driver.unavailable = afterClear ? 1 : 0
            let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
            XCTAssertThrowsError(try example.body(harness)) { error in
                XCTAssertEqual((error as? DriverCannot)?.ability, "obtain a complete drawing of Canvas")
            }
            XCTAssertEqual(driver.changes, afterClear ? 1 : 0)
            XCTAssertEqual(driver.steps, afterClear ? 151 : 150, "150 retries plus the initial red frame when available")
        }
    }

    /// A step can complete either the first red drawing or the transparent drawing after Clear.
    func testACompletedDrawingSuppliesBothInkAndTransparency() throws {
        let example = try XCTUnwrap(CanvasFamily.cases.first { $0.name == "aDrawingTheTreeEmptiesLeavesTheCanvasBare" })
        let driver = IdleDriver()
        driver.canvas = true
        let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
        try example.body(harness)
        XCTAssertEqual(harness.failures, 0, harness.firstFailure ?? example.name)
        XCTAssertEqual(driver.changes, 1)
        XCTAssertEqual(driver.steps, 2)
    }

    /// Each tint is judged on the frame that completed the wait. A later draw may still be pending.
    func testATintUsesTheCompletedFrameForEveryPixel() throws {
        for example in [TintElementFamily.anIconIsDrawnInItsTint, TintElementFamily.aPictureOfItsOwnKeepsItsColors] {
            let driver = IdleDriver()
            driver.pictures = true
            let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
            try example.body(harness)
            XCTAssertEqual(harness.failures, 0, harness.firstFailure ?? example.name)
            XCTAssertEqual(driver.reads, driver.changes + 1, "one completed frame for each appearance")
        }
    }

    func testReturnInAListSelectingManyNeedsTheListToHoldTheKeyboard() throws {
        let example = try XCTUnwrap(ItemsViewFamily.cases.first { $0.name == "returnOpensNothingInAListSelectingMany" })
        let harness = CaseHarness(driver: IdleDriver(), case: example.name, report: { _ in })
        do {
            try example.body(harness)
        } catch is DriverCannot {
            return
        }
        XCTAssertGreaterThan(harness.failures, 0, "a list that never held the keyboard proves nothing of Return")
    }

    /// A failed layout must reach the row case before it sends focus or waits for the keyboard.
    func testAFailedLayoutEndsTheRowCaseBeforeFocus() throws {
        let example = try XCTUnwrap(LayoutFamily.cases.first { $0.name == "aRowTurnedColumnKeepsItsFieldsAndTheKeyboard" })
        let driver = IdleDriver()
        driver.layout = { _ in throw LayoutError.cycle }
        let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
        XCTAssertThrowsError(try example.body(harness)) {
            XCTAssertEqual($0 as? LayoutError, .cycle)
        }
        XCTAssertFalse(driver.requestedFocus)
        XCTAssertEqual(driver.steps, 0)
        XCTAssertEqual(harness.failures, 0, harness.firstFailure ?? example.name)
    }

    /// The field can be mounted before it has a native frame. Focus waits for a nonempty one.
    func testARowWaitsForItsFieldToBePlacedBeforeFocus() throws {
        let example = try XCTUnwrap(LayoutFamily.cases.first { $0.name == "aRowTurnedColumnKeepsItsFieldsAndTheKeyboard" })
        for attached in [false, true] {
            let driver = IdleDriver()
            driver.layout = { [unowned driver] field in
                guard attached || driver.ready else { throw NotPlaced(field) }
                return Rect(x: 0, y: 0, width: 150, height: driver.ready ? 32 : 0)
            }
            let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
            XCTAssertThrowsError(try example.body(harness)) {
                XCTAssertEqual($0 as? LayoutError, .focusRequested)
            }
            XCTAssertTrue(driver.ready)
            XCTAssertTrue(driver.requestedFocus)
            XCTAssertEqual(harness.failures, 0)
        }
    }

    /// Replacing content can mount the new control before its view joins the window. Only a placed row takes input.
    func testAControlReplacingItsContentWaitsForPlacementBeforeInput() throws {
        for example in [ControlContentElementFamily.gone(.button), ToggleContentCases.gone(.checkbox),
                        ToggleContentCases.gone(.button), LinkContentCases.gone] {
            let driver = IdleDriver()
            driver.content = true
            defer {
                driver.runtime.tree.root?.leave()
                _ = Renderer.shared.clearApplication(expected: Renderer.shared.applicationRegistration)
            }
            let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
            XCTAssertNoThrow(try example.body(harness), example.name)
            XCTAssertTrue(driver.delayedRow, example.name)
            XCTAssertTrue(driver.actedOnReplacement, example.name)
            XCTAssertEqual(harness.failures, 0, harness.firstFailure ?? example.name)
        }
    }

    private enum LayoutError: Error { case cycle, focusRequested }

    /// A host without a toolkit. A step supplies a pending frame or attaches a waiting view.
    @MainActor private final class IdleDriver: HostDriver {
        let host = "Idle"
        let register = HostRegister(records: [])
        let cannot: [String: String] = [:]
        let runtime = HostRuntime(clock: Clock(), reducesMotion: { true }, makeNative: { _ in Row() }, log: { _ in })

        var layout: ((MountedElement) throws -> Rect)?
        var content = false
        var pending: MountedElement?
        var placed: MountedElement?
        var delayedRow = false
        var actedOnReplacement = false
        var addresses: [String] = []
        var requestedFocus = false
        var relay: Bool?
        var frameAfterClear: [UInt32]?
        var canvas = false
        var unavailable: Int?
        var steps = 0
        var pictures = false
        var changes = 0
        var reads = 0
        var ready = false

        func color(of element: MountedElement, at point: Point) throws -> Color? {
            if let relay {
                return try completedARGB(of: element, at: [point], premultiplied: relay) {
                    changes == 0 ? [0xffff0000] : frameAfterClear
                }[0]
            }
            if canvas {
                return try completedColors(of: element, at: [point]) {
                    guard ready, changes != unavailable else { return nil }
                    return [changes == 0 ? .red : nil]
                }[0]
            }
            guard ready else { return nil }
            ready = false
            reads += 1
            return [Color(red: 255, green: 0, blue: 0), Color(red: 0, green: 0, blue: 255), .black][changes]
        }

        func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
            Array(repeating: try color(of: element, at: .zero), count: points.count)
        }

        func start(clock: DriverClock?, reducesMotion: Bool,
                   @ViewBuilder _ page: @escaping @MainActor () -> any View) -> MountedTree {
            if content {
                Renderer.shared.setApplication(OneWindowApplication(page: page))
                runtime.connectWindow()
                runtime.pump.turn()
                return runtime.tree
            }
            if layout != nil {
                runtime.tree.apply(HostPatch(id: .named("name"), type: TextFieldContract.nodeType), complete: true)
                return runtime.tree
            }
            if canvas || pictures {
                var patch = HostPatch(id: .named("root"), type: StackContract.nodeType)
                patch.children = .arranged([HostPatch(id: .named(canvas ? "canvas" : "image"),
                                                      type: canvas ? CanvasContract.nodeType : ImageContract.nodeType),
                                            HostPatch(id: .named("change"), type: ButtonContract.nodeType)])
                runtime.tree.apply(patch, complete: true)
                return runtime.tree
            }
            let ids = ["zero", "one", "two", "three"]
            var patch = HostPatch(id: .named("list"), type: ItemsViewContract.nodeType)
            patch.properties[ItemsViewContract.items.token] = ItemsEntries(sections: [.init("s", items: ids)]).memberValue
            patch.properties[ItemsViewContract.selectedItems.token] = .strings(["three"])
            patch.children = .arranged(ids.map { HostPatch(id: .named($0), type: TextContract.nodeType) })
            runtime.tree.apply(patch, complete: true)
            return runtime.tree
        }
        func place(of element: MountedElement) throws -> Rect {
            if content {
                guard placed === element else {
                    pending = element
                    if element.id == .named("row") { delayedRow = true }
                    throw NotPlaced(element)
                }
                return Rect(x: 0, y: 0, width: 120, height: 32)
            }
            guard let layout else { throw DriverCannot("read a frame") }
            return try layout(element)
        }
        func focused(_ element: MountedElement) throws -> Bool { false }
        func perform(_ act: DriverAction, on element: MountedElement) throws {
            if content {
                if runtime.tree.root?.first(id: .named("words")) == nil {
                    guard placed === element else { throw NotPlaced(element) }
                    actedOnReplacement = true
                }
                if act == .toggle {
                    element.reportUserChange(ToggleElementContract.isOn.token, ToggleElementContract.toggled.token, .bool(true), in: runtime)
                } else if act == .activate {
                    if let address = ButtonForm.address(of: element) { addresses.append(address) }
                    element.send(.clicked, [], in: runtime)
                }
                return
            }
            if layout != nil, act == .focus {
                requestedFocus = true
                throw LayoutError.focusRequested
            }
            if canvas || pictures, act == .activate { changes += 1; ready = false }
        }
        func launched() throws -> [String] { addresses }
        func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
            if content, property == VisualElementContract.isVisible.token { return .bool(true) }
            return element.value(property)
        }
        func step() {
            steps += 1
            ready = true
            if content {
                if let pending { placed = pending; self.pending = nil }
                runtime.pump.turn()
            }
        }
        func turn() {}
        func frame() {}
        func close() {}
    }

    @MainActor private final class Clock: FrameClock {
        let now: () -> Double = { 0 }
        var held = false
        var onFrame: ((Double) -> Void)?
    }

    @MainActor private final class Row: NativeElement {
        let presentsView = true
        func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
        func animates(_ property: PropertyKey) -> Bool { false }
        func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {}
        func presentFrame(_ changed: Set<PropertyKey>) {}
        func measured(width: Double?, height: Double?) -> HostChildSize {
            HostChildSize(size: .zero, firstBaseline: nil)
        }
        func arrangeChildren() {}
        func layOutAgain() {}
        func orderChildren() {}
        func invalidateMeasurements() {}
            func deactivate() {}
    }

    /// A SEARCH STANDING ON NO BAR PROVES NO BAR: a host whose tree alone holds the search, showing it nowhere, passes no
    /// case that says which bar it stands on.
    func testASearchStandingOnNoBarProvesNoBar() throws {
        let example = try XCTUnwrap(ToolbarSearchFieldFamily.cases.first { $0.name == "aSearchStandsOnTheBarItIsWrittenOn" })
        let driver = TreeDriver()
        defer { driver.close() }
        let harness = CaseHarness(driver: driver, case: example.name, report: { _ in })
        try example.body(harness)
        XCTAssertGreaterThan(harness.failures, 0, "a search on no bar proved the bar it stands on")
    }

    func testTheLeavingWalkKeepsItsButtonAheadOfTheChangingRows() throws {
        let driver = TreeDriver()
        defer { driver.close() }
        let tree = driver.start(clock: nil, reducesMotion: false) {
            ComingAndGoing(element: "ItemsView", worn: [])
        }
        let button = try XCTUnwrap(tree.root?.first(id: .named("toggle")))
        for shown in [true, false, true] {
            XCTAssertEqual(tree.root?.first(id: .named("specimen")) != nil, shown)
            XCTAssertTrue(button.placingParent?.arrangedChildren.first === button,
                          "the moving row must not shift the next click")
            try driver.perform(.activate, on: button)
            driver.step()
        }
    }

    /// A host that holds what the tree says and shows none of it.
    @MainActor private final class TreeDriver: HostDriver {
        let host = "Tree"
        let register = HostRegister(records: [])
        let cannot: [String: String] = [:]
        private var runtime: HostRuntime?

        func start(clock: DriverClock?, reducesMotion: Bool,
                   @ViewBuilder _ page: @escaping @MainActor () -> any View) -> MountedTree {
            close()
            Renderer.shared.setApplication(OneWindowApplication(page: page))
            let made = HostRuntime(clock: Clock(), reducesMotion: { true }, makeNative: { _ in Row() }, log: { _ in })
            runtime = made
            made.connectWindow()
            made.pump.turn()
            return made.tree
        }
        func perform(_ act: DriverAction, on element: MountedElement) throws {
            guard let runtime else { return }
            switch act {
            case .type(let words): element.reportUserChange(.text, nil, .string(words), in: runtime)
            case .activate: element.send(.clicked, [], in: runtime)
            default: throw DriverCannot(act, on: element)
            }
        }
        func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? { element.value(property) }
        /// It shows no bar.
        func bar(showing search: MountedElement) throws -> BarPlace? { nil }
        func step() { runtime?.pump.turn() }
        func turn() { runtime?.pump.turn() }
        func frame() {}
        func close() {
            runtime?.tree.root?.leave()
            runtime = nil
            _ = Renderer.shared.clearApplication(expected: Renderer.shared.applicationRegistration)
        }
    }
}
