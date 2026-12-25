// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A view the tree disables, or one standing in a disabled view, as every host takes it: it hears nothing of the
/// user's hand, a control in it is presented disabled, and the views in a branch enabled again are told so.
@MainActor
final class DisabledBranchTests: XCTestCase {
    /// A host's toolkit, which a frame shows its batch through.
    private final class Presenting: RuntimeToolkit {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let toolkit = Presenting()

    func testAViewInADisabledBranchHearsNoHand() throws {
        let runtime = running()
        let inner = try element("inner", in: runtime)

        inner.hear(.tap(run: 1), in: runtime)
        inner.hear(.pointer(.pointerEntered, Point(x: 1, y: 1)), in: runtime)
        inner.hear(.longPress, in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, [], "neither a tap, the pointer nor a long press in a disabled branch")
        XCTAssertFalse(inner.isEffectivelyEnabled)
        XCTAssertEqual(inner.presented(.isEnabled), .bool(false), "presented disabled, its own value written nowhere")
        XCTAssertNil(inner.value(.isEnabled), "its own value is what the tree wrote")
        XCTAssertTrue(born.contains(.named("inner")), "made in the branch, its view was told its isEnabled")
    }

    func testABranchEnabledAgainTellsTheViewsInIt() throws {
        let runtime = running()
        let opener = try element("opener", in: runtime)
        told = []

        opener.hear(.tap(run: 1), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }
        let inner = try element("inner", in: runtime)

        XCTAssertTrue(inner.isEffectivelyEnabled)
        XCTAssertEqual(inner.presented(.isEnabled), nil, "its own value again: none written")
        XCTAssertTrue(told.contains(.named("inner")), "the view in the branch heard its enablement turn")

        inner.hear(.tap(run: 1), in: runtime)
        inner.hear(.longPress, in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }
        XCTAssertEqual(heard, ["opened", "inner tapped", "inner held"])
    }

    /// A BRANCH TURNED BY A BOUND STATE is turned for the views in it, whether or not a body reads the state: each is
    /// out of reach, presented disabled and told so - and back as the state turns again.
    func testABranchTurnedByABoundStateTurnsTheViewsInIt() throws {
        for reads in [true, false] {
            bindingReads = reads
            let runtime = running(BoundBranchApplication.self)
            runtime.toolkit = toolkit
            let turn = try element("turn", in: runtime)
            told = []

            turn.hear(.tap(run: 1), in: runtime)
            settle(runtime)
            let inner = try element("inner", in: runtime)
            XCTAssertFalse(inner.isEffectivelyEnabled, "out of reach (reads \(reads))")
            XCTAssertEqual(inner.presented(.isEnabled), .bool(false), "presented disabled (reads \(reads))")
            XCTAssertTrue(told.contains(.named("inner")), "its view told (reads \(reads))")
            inner.hear(.tap(run: 2), in: runtime)
            try element("press", in: runtime).send(.clicked, [], in: runtime)
            settle(runtime)
            XCTAssertEqual(heard, ["turned"], "a tap and a click in the branch raise nothing (reads \(reads))")

            told = []
            turn.hear(.tap(run: 3), in: runtime)
            settle(runtime)
            XCTAssertTrue(inner.isEffectivelyEnabled, "back in reach (reads \(reads))")
            XCTAssertTrue(told.contains(.named("inner")), "its view told again (reads \(reads))")
            try element("press", in: runtime).send(.clicked, [], in: runtime)
            settle(runtime)
            XCTAssertEqual(heard, ["turned", "clicked"], "clicked once, back in reach (reads \(reads))")
        }
    }

    /// A PRESS UNDER WAY AS ITS BRANCH IS TURNED OFF ENDS: its release - the toolkit's, or the press going out at the
    /// hand's next step - reaches the control, so turned on again it is Normal, not Pressed; whether the branch is
    /// bound or stated.
    func testAPressUnderWayAsItsBranchTurnsOffEnds() throws {
        for (stated, byHand) in [(false, false), (false, true), (true, false)] {
            pressStated = stated
            let runtime = running(PressBranchApplication.self)
            runtime.toolkit = toolkit
            let pressed = byHand ? "tile" : "hold"
            let hold = try element(pressed, in: runtime)
            if byHand {
                hold.hear(.press(.began, at: Point(x: 2, y: 2), size: Size(width: 40, height: 20), byFinger: false),
                          in: runtime)
            } else {
                hold.send(.pressed, [], in: runtime)
            }
            settle(runtime)
            XCTAssertEqual(try element(pressed, in: runtime).value(.opacity), .number(0.5), "pressed (\(stated), \(byHand))")

            try element("turn", in: runtime).hear(.tap(run: 1), in: runtime)
            settle(runtime)
            if byHand {
                hold.hear(.press(.changed, at: Point(x: 3, y: 2), size: Size(width: 40, height: 20), byFinger: false),
                          in: runtime)
            } else {
                hold.send(.released, [], in: runtime)
            }
            settle(runtime)
            heard = []
            try element("turn", in: runtime).hear(.tap(run: 2), in: runtime)
            settle(runtime)

            XCTAssertNotEqual(try element(pressed, in: runtime).value(.opacity), .number(0.5),
                              "Normal again, not Pressed (\(stated), \(byHand))")
            XCTAssertFalse(heard.contains("Pressed"), "no Pressed heard on enabling (\(stated), \(byHand)): \(heard)")
        }
    }

    /// A bar's action and a menu's entry declared in a disabled branch are out of reach as every view in it is, and
    /// come back with it.
    func testAnActionDeclaredInADisabledBranchIsOutOfReach() throws {
        let runtime = running()

        XCTAssertFalse(try element("save", in: runtime).isEffectivelyEnabled, "the bar's action")
        XCTAssertFalse(MenuEntry.entry(of: try element("copy", in: runtime)).isEnabled, "the menu's entry")

        try element("opener", in: runtime).hear(.tap(run: 1), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertTrue(try element("save", in: runtime).isEffectivelyEnabled)
        XCTAssertTrue(MenuEntry.entry(of: try element("copy", in: runtime)).isEnabled)
    }

    /// What began on a view ends as the view is disabled: a drag and a pinch under way hear their end as cancelled -
    /// the drag no swipe - and a pointer over it leaves; nothing begins on it, and nothing not begun ends.
    func testWhatBeganOnAViewEndsAsItIsDisabled() throws {
        let runtime = running(LockingApplication.self)
        let pad = try element("pad", in: runtime)
        pad.hear(.pointer(.pointerEntered, Point(x: 1, y: 1)), in: runtime)
        pad.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        pad.hear(.pinch(.began, scale: 1, at: Point(x: 0.5, y: 0.5)), in: runtime)
        try element("lock", in: runtime).hear(.tap(run: 1), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }
        XCTAssertFalse(pad.isEffectivelyEnabled)

        pad.hear(.drag(.ended, x: 90, y: 0, from: .zero), in: runtime)
        pad.hear(.pinch(.ended, scale: 2, at: Point(x: 0.5, y: 0.5)), in: runtime)
        pad.hear(.pointer(.pointerExited, Point(x: 50, y: 50)), in: runtime)
        pad.hear(.pointer(.pointerExited, Point(x: 50, y: 50)), in: runtime)
        pad.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        pad.hear(.drag(.cancelled, x: 0, y: 0, from: .zero), in: runtime)
        pad.hear(.pinch(.ended, scale: 1, at: Point(x: 0.5, y: 0.5)), in: runtime)
        pad.hear(.pointer(.pointerEntered, Point(x: 1, y: 1)), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, ["entered", "pan began", "pinch began", "pan cancelled", "pinch cancelled", "exited"])
        XCTAssertFalse(pad.pointerIsOver)
    }

    /// A VIEW ITS SCOPE SETS ASIDE IS TOLD NOTHING OF IT where the scope stands as its branch did - a field told that it is disabled
    /// gives up the keyboard for good - and stands as the branch it comes back to says, whatever turned meanwhile.
    func testAKeptViewSetAsideIsToldOnlyWhereItComesBack() throws {
        for (steps, enabled, mirrored, times) in [
            ([Turn.aside, .plain], true, false, 0), ([.aside], true, false, 0),
            ([.aside, .closed], false, true, 1), ([.closed, .aside, .plain], true, false, 2),
            ([.aside, .lock, .unlock, .plain], true, false, 2), ([.aside, .lock, .plain], false, false, 1),
            ([.closed, .aside, .mirror, .straight, .closed], false, true, 3),
        ] {
            KeptApplication.steps = steps
            let runtime = running(KeptApplication.self)
            let kept = try XCTUnwrap(runtime.tree.root?.first(type: .text), "the kept text stands before the other")
            let view = try XCTUnwrap(kept.native as? TellingView)
            told = []
            for step in steps.indices {
                try element("next", in: runtime).hear(.tap(run: step + 1), in: runtime)
                settle(runtime)
            }
            XCTAssertIdentical(runtime.tree.root?.first(type: .text), kept)
            XCTAssertEqual(view.isEnabled, enabled, "\(steps)")
            XCTAssertEqual(view.isMirrored, mirrored, "\(steps)")
            XCTAssertEqual(told.count { $0 == kept.id }, times, "\(steps)")
        }
    }

    /// Turns and frames enough for what a tap wrote to be shown, a bound state carried to its views by a frame.
    private func settle(_ runtime: HostRuntime) {
        for _ in 0..<5 {
            runtime.pump.turn()
            runtime.displayCycle.frame(now: 0)
        }
    }

    private func running(_ application: (some Application).Type = BranchApplication.self) -> HostRuntime {
        heard = []
        told = []
        born = []
        offered = []
        application.register()
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { TellingView($0) }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        return runtime
    }

    private func element(_ id: String, in runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(id: .named(id)))
    }

    /// WHAT A VIEW SET ASIDE MAKES OR TURNS MEANWHILE stands, as it comes back, as its branch says: a document that finished loading
    /// behind another is typed in.
    func testWhatAViewSetAsideMakesMeanwhileStandsAsItsBranchSays() throws {
        (LoadingApplication.shown.wrappedValue, LoadingApplication.loaded.wrappedValue) = (true, false)
        let runtime = running(LoadingApplication.self)
        LoadingApplication.shown.wrappedValue = false
        settle(runtime)
        LoadingApplication.loaded.wrappedValue = true
        settle(runtime)
        LoadingApplication.shown.wrappedValue = true
        settle(runtime)
        for id in ["late", "save"] {
            let view = try XCTUnwrap(try element(id, in: runtime).native as? TellingView)
            XCTAssertTrue(view.isEnabled, "\(id) came back disabled")
            XCTAssertTrue(view.isMirrored, "\(id) came back in the scope's direction")
        }
    }

    /// A SHEET STILL SHOWN BY A VIEW SET ASIDE ANSWERS and looks as it answers, on the host that saw it go and on one made since.
    func testASheetOfAViewSetAsideStandsAlikeInACompleteMessage() throws {
        let shown = State(wrappedValue: true)
        let asking = State(wrappedValue: true)

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                VStack {
                    if shown.wrappedValue {
                        VStack { Text("Document") }.id("document")
                            .sheet(isPresented: asking.projectedValue) {
                                Button("Done") {}
                                    .opacity(1)
                                    .controlState(.disabled) { $0.opacity(0.25) }
                                    .id("done")
                            }
                    }
                }
                .layoutDirection(.rightToLeft)
            }
            .identityScope(keeping: ["document"])
            .layoutDirection(.leftToRight)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        shown.wrappedValue = false
        runtime.pump.turn()

        let live = try XCTUnwrap(runtime.tree.root?.first(id: .named("done")))
        XCTAssertTrue(live.acceptsAction)
        XCTAssertEqual(live.properties[.opacity], .number(1),
                       "the live sheet wears the parking place's disabled style")

        let whole = runtime.core.render(baseline: 0)
        XCTAssertTrue(whole.complete)
        let fresh = HostRuntime.still()
        fresh.tree.apply(whole.root, complete: true)

        let again = try XCTUnwrap(fresh.tree.root?.first(id: .named("done")))
        XCTAssertTrue(again.acceptsAction,
                      "the complete message brought back a disabled sheet")
        XCTAssertEqual(again.layoutDirection, live.layoutDirection, "the two hosts read it in two directions")
    }

    /// A VIEW SET ASIDE IS OFFERED NO KEYBOARD: it stands hidden, and is offered it again as it comes back.
    func testAViewSetAsideIsOfferedNoKeyboard() throws {
        KeptApplication.steps = [.aside, .plain]
        let runtime = running(KeptApplication.self)
        let kept = try XCTUnwrap(runtime.tree.root?.first(type: .text))
        offered = []
        for step in 1...2 {
            try element("next", in: runtime).hear(.tap(run: step), in: runtime)
            settle(runtime)
        }
        XCTAssertEqual(offered.filter { $0.id == kept.id }.map(\.keyboard), [false, true])
    }

    /// WHAT A HAND BEGAN ON A VIEW ENDS CANCELLED as its scope sets the view aside under it.
    func testADragOnAViewSetAsideEndsCancelled() throws {
        let shown = State(wrappedValue: true)
        var phases: [GesturePhase] = []
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if shown.wrappedValue { Text("Card").onPanUpdated { phases.append($0.phase) }.id("card") }
            }
            .identityScope(keeping: ["card"])
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .text))
        card.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        card.hear(.drag(.changed, x: 20, y: 0, from: .zero), in: runtime)
        shown.wrappedValue = false
        runtime.pump.turn()
        card.hear(.drag(.ended, x: 40, y: 0, from: .zero), in: runtime)
        XCTAssertEqual(phases.last, .cancelled, "a view no one sees took the drag to its end")
    }

    /// A BAR'S ITEM IS UNDER THE POINTER ON ITS BAR, though the view declaring it stands hidden.
    func testABarsItemOfAHiddenViewHearsThePointer() throws {
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("No files").isVisible(false).toolbar { Button("Add") {}.id("add") }
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let add = try element("add", in: runtime)
        XCTAssertTrue(add.hear(.pointer(.pointerEntered, Point(x: 1, y: 1)), in: runtime), "the bar shows it")
    }

    /// A COMMAND STILL ON ITS WAY DOES NOTHING FOR A VIEW SET ASIDE, in it or on its page's bar.
    func testAQueuedCommandCannotActForAParkedDocument() throws {
        let shown = State(wrappedValue: true)
        var heard: [String] = []

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if shown.wrappedValue {
                    VStack {
                        Button("Erase") { heard.append("click") }
                            .onPressed { heard.append("press") }
                            .onReleased { heard.append("release") }
                            .id("erase")
                    }
                    .toolbar {
                        Button("Archive") { heard.append("archive") }
                            .id("archive")
                    }
                    .id("document")
                }
            }
            .identityScope(keeping: ["document"])
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let button = try element("erase", in: runtime)
        let archive = try element("archive", in: runtime)
        let group = try XCTUnwrap(archive.enclosing(type: .toolbarGroup))
        let window = try XCTUnwrap(archive.enclosing(type: .window))

        button.send(.pressed, [], in: runtime)
        shown.wrappedValue = false
        runtime.pump.turn()

        XCTAssertFalse(button.standsInSight)
        XCTAssertFalse(window.groupsOnShownBars.contains(ObjectIdentifier(group)))
        button.send(.released, [], in: runtime)
        button.send(.clicked, [], in: runtime)
        button.send(.pressed, [], in: runtime)
        archive.chosen(in: runtime)

        XCTAssertEqual(heard, ["press", "release"],
                       "a command acted for the document set aside")
        XCTAssertFalse(archive.hear(
            .pointer(.pointerEntered, .zero), in: runtime),
            "the group no longer stands on any bar")
    }

    /// A LONG PRESS WAITED OUT ON A VIEW SET ASIDE BEGINS NO DRAG.
    func testAParkedCardCannotBeginADragOnTheClock() throws {
        let shown = State(wrappedValue: true)
        var states: [String] = []

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if shown.wrappedValue {
                    Rectangle().width(100).height(40)
                        .interaction(.drag(.all, begins: .longPress))
                        .controlState(.dragging) { $0.scale(1.18) }
                        .onControlStateChanged { states.append($0.name) }
                        .id("card")
                }
            }
            .identityScope(keeping: ["card"])
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))

        card.hear(.hand(.began, moved: .zero, velocity: nil,
                        point: Point(x: 10, y: 10)), in: runtime)
        XCTAssertTrue(runtime.framedHands.isOpen)

        shown.wrappedValue = false
        runtime.pump.turn()
        XCTAssertFalse(card.standsInSight)

        runtime.framedHands.pace(now: HandReading.longPress + 1, in: runtime)
        runtime.pump.turn()

        XCTAssertFalse(card.holdsView, "a hidden card began dragging")
        XCTAssertFalse(states.contains("Dragging"))
        XCTAssertFalse(runtime.framedHands.isOpen,
                       "the hidden card still holds the display clock")
    }

    /// WHAT IS CHOSEN FROM A TOOLBAR'S MENU ACTS though the toolbar hid as the menu took the pointer or the focus it was shown for.
    func testAChoiceFromAToolbarsMenuOutlivesTheToolbar() throws {
        let hovered = State(wrappedValue: true)
        var heard: [String] = []
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("Draft")
                Toolbar {
                    Menu("Format") {
                        Button("Bold") { heard.append("bold") }.id("bold")
                    }
                    Button("Archive") { heard.append("archive") }
                        .id("archive")
                        .placement(at: .overflow)
                }
                .isVisible(hovered.wrappedValue)
                .id("tools")
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let bold = try element("bold", in: runtime)
        let archive = try element("archive", in: runtime)

        hovered.wrappedValue = false
        runtime.pump.turn()
        XCTAssertFalse(try element("tools", in: runtime).standsShown)

        bold.chosen(in: runtime)
        archive.chosen(in: runtime)
        XCTAssertEqual(heard, ["bold", "archive"], "an open menu's entry did nothing")
    }

    /// A PANEL SHUT TO NOTHING TAKES NO CLICK, and a hand waiting in it begins no drag.
    func testShuttingAPanelEndsItsWaitingHandAndRefusesItsClick() throws {
        let shut = State(wrappedValue: false)
        var clicks = 0

        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) {
                VStack {
                    Button("Delete") { clicks += 1 }.id("delete")
                    Rectangle().height(40)
                        .interaction(.drag(.all, begins: .longPress))
                        .id("card")
                }
                .splitLength(shut.wrappedValue ? .fixed(0) : .fill)
                .id("files")
                Text("Draft")
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        let owner = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
        let split = try XCTUnwrap(owner.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 300, height: 120)
        _ = split.places(in: room)
        let card = try element("card", in: runtime)
        let button = try element("delete", in: runtime)

        card.hear(.hand(.began, moved: .zero, velocity: nil,
                        point: Point(x: 5, y: 5)), in: runtime)
        XCTAssertTrue(runtime.framedHands.isOpen)

        shut.wrappedValue = true
        runtime.pump.turn()
        _ = split.places(in: room)
        XCTAssertFalse(card.standsInSight)

        button.send(.clicked, [], in: runtime)
        runtime.framedHands.pace(now: HandReading.longPress + 1, in: runtime)

        XCTAssertEqual(clicks, 0, "a shut panel accepted Delete")
        XCTAssertFalse(card.holdsView, "a shut panel began dragging")
        XCTAssertFalse(runtime.framedHands.isOpen)
    }

    /// A VIEW COMING INTO A PANEL THAT OPENS WITH IT IS OFFERED ITS KEYBOARD, though the split was last laid out with the panel shut.
    func testAViewComingIntoAnOpeningPanelIsOfferedTheKeyboard() throws {
        KeptApplication.steps = []
        let opens = State(wrappedValue: false)
        func draft() -> some View { Text("Draft").id("draft") }
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if !opens.wrappedValue { VStack { draft() } }
                SplitView(.horizontal) {
                    VStack { if opens.wrappedValue { draft() } }.splitLength(opens.wrappedValue ? .fill : .fixed(0)).id("side")
                    Rectangle()
                }
            }
            .identityScope(keeping: ["draft"])
        })
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { TellingView($0) }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let split = try XCTUnwrap(runtime.tree.root?.first(type: .splitView)?.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 300, height: 100))
        XCTAssertTrue(split.shuts(.named("side")))
        let kept = try XCTUnwrap(runtime.tree.root?.first(type: .text))
        offered = []

        opens.wrappedValue = true
        runtime.pump.turn()
        XCTAssertEqual(offered.filter { $0.id == kept.id }.map(\.keyboard), [true])
    }
}

/// What the views heard of the user's hand, in order.
@MainActor private var heard: [String] = []

/// The views told their `isEnabled` changed after they were made.
@MainActor private var told: [ElementID] = []

/// The views told their `isEnabled` as they were made.
@MainActor private var born: [ElementID] = []

/// What each view was told of the keyboard as it finished a native move.
@MainActor private var offered: [(id: ElementID, keyboard: Bool)] = []

/// A native half that notes each later `isEnabled` it is told.
@MainActor
private final class TellingView: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    let id: ElementID
    let presentsView = true
    private weak var element: MountedElement?
    /// As it was last told.
    private(set) var isEnabled = true
    private(set) var isMirrored = false
    init(_ element: MountedElement) { (id, self.element) = (element.id, element) }
    func prepareToMove() -> (@MainActor (Bool) -> Void)? { { [id] in offered.append((id, $0)) } }
    func directionChanged() { isMirrored = element?.layoutDirection == .rightToLeft }
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if changed.contains(.isEnabled) { isEnabled = element?.presented(.isEnabled)?.bool ?? true }
        if changed.contains(.isEnabled) { if wasDescribed { told.append(id) } else { born.append(id) } }
    }
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func deactivate() {}
}

private struct BranchPage: View {
    @State private var open = false

    var body: some View {
        VStack {
            VStack {
                Text("Inner").onTapped { @MainActor in heard.append("inner tapped") }.id("inner")
                    .onPointerEntered { @MainActor in heard.append("inner entered") }
                    .onLongPressed { @MainActor in heard.append("inner held") }
                    .contextMenu { Button("Copy").id("copy") }
                    .toolbar { Button("Save").id("save") }
            }
            .isEnabled(open)
            .id("branch")
            Text("Open").onTapped { @MainActor in
                heard.append("opened")
                open = true
            }
            .id("opener")
        }
    }
}

private struct BranchApplication: Application {
    var body: some Scene { WindowGroup { BranchPage() } }
}

/// Whether the bound branch's page reads its state in its body, as a button's words saying it do.
@MainActor private var bindingReads = true

/// A branch turned by a bound state a tap beside it writes, a view in it hearing taps.
private struct BoundBranchPage: View {
    @State private var enabled = true

    var body: some View {
        VStack {
            VStack {
                Text(bindingReads ? (enabled ? "Hold me" : "Disabled") : "Hold me")
                    .onTapped { @MainActor in heard.append("inner tapped") }
                    .id("inner")
                Button("Press") { @MainActor in heard.append("clicked") }.id("press")
            }
            .isEnabled($enabled)
            Text("Turn").onTapped { @MainActor in
                if !heard.contains("turned") { heard.append("turned") }
                enabled.toggle()
            }
            .id("turn")
        }
    }
}

private struct BoundBranchApplication: Application {
    var body: some Scene { WindowGroup { BoundBranchPage() } }
}

/// Whether the press branch's page states its enablement rather than binding it.
@MainActor private var pressStated = false

/// A button with a pressed look in a branch a tap beside it turns off and on.
private struct PressBranchPage: View {
    @State private var enabled = true

    var body: some View {
        VStack {
            let held = VStack {
                Button("Hold")
                    .controlState(.pressed) { $0.opacity(0.5) }
                    .onControlStateChanged { @MainActor in heard.append($0.name) }
                    .id("hold")
                Text("Tile")
                    .onTapped {}
                    .controlState(.pressed) { $0.opacity(0.5) }
                    .onControlStateChanged { @MainActor in heard.append($0.name) }
                    .id("tile")
            }
            if pressStated { held.isEnabled(enabled) } else { held.isEnabled($enabled) }
            Text("Turn").onTapped { @MainActor in enabled.toggle() }.id("turn")
        }
    }
}

private struct PressBranchApplication: Application {
    var body: some Scene { WindowGroup { PressBranchPage() } }
}

/// A pad hearing the hand, the pointer, a pinch and swipes, locked by a tap beside it.
private struct LockingPage: View {
    @State private var locked = false

    var body: some View {
        VStack {
            Text("Pad").id("pad")
                .onPanUpdated { @MainActor in heard.append("pan \($0.phase)") }
                .onSwiped { @MainActor _ in heard.append("swiped") }
                .onPinchUpdated { @MainActor in heard.append("pinch \($0.phase)") }
                .onPointerEntered { @MainActor in heard.append("entered") }
                .onPointerExited { @MainActor in heard.append("exited") }
                .isEnabled(!locked)
            Text("Lock").onTapped { @MainActor in locked = true }.id("lock")
        }
    }
}

private struct LockingApplication: Application {
    var body: some Scene { WindowGroup { LockingPage() } }
}

/// What the kept text's page turns to at a step: where the text stands, or what stands around its scope.
private enum Turn { case plain, closed, aside, lock, unlock, mirror, straight }

private struct KeptPage: View {
    let steps: [Turn]
    @State private var step = 0

    /// Where the text stands after the steps taken.
    private var place: Turn { last([.plain, .closed, .aside]) ?? .plain }

    private func last(_ turns: [Turn]) -> Turn? { steps.prefix(step).last { turns.contains($0) } }

    var body: some View {
        VStack {
            VStack {
                if place == .plain { VStack { Text("Kept").id("kept") } }
                VStack { if place == .closed { Text("Kept").id("kept") } }.isEnabled(false).layoutDirection(.rightToLeft)
            }
            .identityScope(keeping: ["kept"])
            .isEnabled(last([.lock, .unlock]) != .lock)
            .layoutDirection(last([.mirror, .straight]) == .mirror ? .rightToLeft : .leftToRight)
            Text("Next").onTapped { step += 1 }.id("next")
        }
    }
}

private struct KeptApplication: Application {
    @MainActor static var steps: [Turn] = []

    var body: some Scene {
        WindowGroup { KeptPage(steps: Self.steps) }
    }
}

/// A document that a branch shows or not, and that finishes loading meanwhile.
private struct LoadingDocument: View {
    @Binding var loaded: Bool

    var body: some View {
        VStack {
            if loaded { Text("Words").id("late") }
            Button("Save") {}.isEnabled(loaded).id("save")
        }
    }
}

private struct LoadingPage: View {
    @Binding var shown: Bool
    @Binding var loaded: Bool

    var body: some View {
        VStack {
            VStack { if shown { LoadingDocument(loaded: $loaded).id("document") } }.layoutDirection(.rightToLeft)
        }
        .identityScope(keeping: ["document"])
    }
}

private struct LoadingApplication: Application {
    @MainActor static let shown = State(wrappedValue: true)
    @MainActor static let loaded = State(wrappedValue: false)

    var body: some Scene {
        WindowGroup { LoadingPage(shown: Self.shown.projectedValue, loaded: Self.loaded.projectedValue) }
    }
}
