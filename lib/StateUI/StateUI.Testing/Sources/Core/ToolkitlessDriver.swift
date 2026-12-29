// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The window of a test with no platform's toolkit: the core and the host layer on a clock the window winds, each
/// view a native half that keeps nothing - so what a view holds is what the tree gave it, and a user's act is the
/// report a host makes of it.
/// Design: docs/design/host/testing.md#a-window-with-no-toolkit
@MainActor
final class ToolkitlessDriver: HostDriver {
    let host = "Core"
    let register = HostRegister(records: [])
    let cannot: [String: String] = [:]

    private(set) var runtime: HostRuntime?
    var layout: TestLayout?
    var responses: TestResponses?
    var nextReply = 0
    var pending: [Int: Task<Void, Never>] = [:]
    private let clock = ToolkitlessClock()

    /// The window's presentation: what a host's window controller keeps, so the page hears it is shown.
    private(set) var presentations: [UInt64: ShownWindow] = [:]
    var installApplication: (() -> Void)?

    /// The element holding the keyboard; nil for none.
    private weak var focused: MountedElement?
    private var hadFocus = false

    func focused(_ element: MountedElement) throws -> Bool { focused === element }

    /// The press under way; nil with none.
    var press: ToolkitlessPress?

    func start(
        clock: StateUIHost.DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        self.clock.wound = clock
        if let installApplication {
            installApplication()
            self.installApplication = nil
        } else {
            Renderer.shared.setApplication(OneWindowApplication(page: page))
        }
        let runtime = HostRuntime(
            clock: self.clock, reducesMotion: { reducesMotion }, makeNative: { [weak self] in
                ToolkitlessView(element: $0, runtime: self?.runtime)
            }, log: { _ in })
        runtime.toolkit = self
        self.runtime = runtime
        presentations.removeAll()
        runtime.connectWindow()
        runtime.pump.turn()
        return runtime.tree
    }

    func step() {
        guard runtime != nil else {
            _ = HostBoundary.runJobs()
            return
        }
        frame()
        turn()
    }

    func turn() {
        runtime?.pump.turn()
        if let runtime, hadFocus, focused?.acceptsAction != true { moveFocus(to: nil, in: runtime) }
        checkPress()
    }

    func frame() {
        // A clock wound by hand says the frame's time; with none the window winds its own, a frame at a time.
        if clock.wound == nil { clock.time += 1_000 / 60 }
        runtime?.displayCycle.frame(now: clock.now())
        checkPress()
    }

    private func checkPress() {
        guard let runtime, let press else { return }
        guard let element = press.element else { self.press = nil; return }
        if !element.acceptsContact { try? endPress(at: nil, on: element, in: runtime) }
    }

    func close() {
        for reply in pending.values { reply.cancel() }
        pending.removeAll()
        runtime?.endPresentation()
        runtime = nil
        clock.held = false
        clock.onFrame = nil
        presentations.removeAll()
        focused = nil
        press = nil
    }

    func perform(_ act: StateUIHost.DriverAction, on element: MountedElement) throws {
        // As the user: nothing on a disabled view, an act only on a view offering it, no words into a read-only
        // field, words as the field holds them; a thumb within its range, a step, a day, a time and a color as the
        // control offers them, by the host layer's rules.
        // Design: docs/design/host/testing.md#a-window-with-no-toolkit
        guard let runtime else { throw DriverCannot(act, on: element) }
        // A press under way ends whatever became of its view: one disabled since hears it as cancelled.
        if act == .cancelPress { return try endPress(at: nil, on: element, in: runtime) }
        if case .lift(let point) = act { return try endPress(at: point, on: element, in: runtime) }
        guard element.isEffectivelyEnabled else { throw DriverCannot("\(act) on \(element.type.name)", because: "it is disabled") }
        switch act {
        case .pressKeys(let shortcut):
            if KeyPresses.press(shortcut.key, modifiers: shortcut.modifiers, focused: focused,
                                page: presentations[element.mount]?.frontPage, in: runtime) { return }
            if KeyboardShortcuts.listTakes(shortcut, focused: focused),
               let list = (focused?.native as? ToolkitlessView)?.collection {
                let press = list.items.userPressed(shortcut.key)
                if let id = press.selected?.first, list.bringIntoView(id) { arrange() }
                if press.isTaken { return }
            }
            let typing: Typing = focused.map { WornMembers.element($0.type, wears: TextInputContract.self) == true } == true
                ? .words : .none
            guard KeyboardShortcuts.press(shortcut, under: element, in: runtime, typing: typing, focused: focused) else {
                throw DriverCannot("press \(shortcut)", because: "no active command or view took the key")
            }
        case .pressDown(let point):
            try pressDown(at: point, on: element, in: runtime)
        case .drag(let point):
            try drag(to: point, on: element, in: runtime)
        case .activate where element.handler(.clicked) != nil:
            element.send(.clicked, [], in: runtime)
        case .activate, .tap(count: 1):
            if tapItem(at: element, count: 1) { return }
            guard Self.tapTaker(of: element).hear(.tap(run: 1), in: runtime) else { throw DriverCannot(act, on: element) }
        case .tap(let count):
            if tapItem(at: element, count: count) { return }
            let taker = Self.tapTaker(of: element)
            for run in 1...max(count, 1) { taker.hear(.tap(run: run), in: runtime) }
        case .toggle where WornMembers.element(element.type, wears: ToggleElementContract.self) != false:
            let on = element.value(.isOn)?.bool ?? false
            element.reportUserChange(.isOn, .toggled, .bool(!on), in: runtime)
        case .type(let words) where element.type == ToolbarSearchFieldContract.nodeType:
            element.reportUserChange(.text, nil, .string(words), in: runtime)
        case .type(let words) where WornMembers.element(element.type, wears: TextInputContract.self) != false:
            guard element.value(.isReadOnly)?.bool != true else {
                throw DriverCannot("\(act) on \(element.type.name)", because: "it is read-only")
            }
            let held = InputWordsArithmetic.held(
                words, in: element.value(.textCase)?.enumeration.flatMap(TextCase.init(rawValue:)),
                toBound: element.whole(.maximumLength), composing: false)
            element.reportUserChange(.text, .textChanged, .string(held ?? words), in: runtime)
        case .selectText(let asked) where WornMembers.element(element.type, wears: TextInputContract.self) != false:
            // Held to the words the field holds, as a host's field holds it, and told as its user's.
            let words = element.value(.text)?.string ?? ""
            let held = InputWordsArithmetic.heldSelection(asked, in: words)
            element.reportUserChange(.selection, .selectionChanged, held.memberValue, in: runtime)
        case .submit where WornMembers.element(element.type, wears: SubmitElementContract.self) != false:
            element.send(.submitted, [], in: runtime)
        case .slide(let value) where element.type == .slider:
            try slide(to: value, on: element, in: runtime)
        case .choose(let place):
            element.reportUserChange(.selectedIndex, .selectedIndexChanged, place.memberValue, in: runtime)
        case .step(let up) where element.type == .stepper:
            try step(up: up, on: element, in: runtime)
        case .pickDate(let day) where element.type == .datePicker:
            let range = (element.value(DatePickerContract.minimum.token), element.value(DatePickerContract.maximum.token))
            guard CalendarArithmetic.held(day, earliest: range.0.flatMap(LocalDate.init(memberValue:)),
                                          latest: range.1.flatMap(LocalDate.init(memberValue:))) == day else {
                throw DriverCannot("\(act) on \(element.type.name)", because: "its calendar offers no such day")
            }
            element.reportUserChange(DatePickerContract.date.token, .dateChanged, day.memberValue, in: runtime)
        case .pickTime(let time) where element.type == .timePicker:
            guard CalendarArithmetic.clock(time) == time else {
                throw DriverCannot("\(act) on \(element.type.name)", because: "its clock shows no such time")
            }
            element.reportUserChange(.time, .timeChanged, time.memberValue, in: runtime)
        case .pickColor(let color) where element.type == .colorPicker:
            let chosen = ColorChoiceArithmetic.reported(
                color.memberValue.fractions ?? (0, 0, 0, 1),
                choosesOpacity: element.bool(ColorPickerContract.choosesOpacity.token) ?? false)
            element.reportUserChange(.color, .colorChanged, chosen.memberValue, in: runtime)
        case .focus where WornMembers.element(element.type, wears: FocusElementContract.self) != false:
            moveFocus(to: element, in: runtime)
        case .close where element.type == .window:
            // The window's close button: a page of it is asked first where one answers, else it goes at once.
            if runtime.userAsksToClose(element) { runtime.userClosed(element) }
        case .performAccessibilityAction(let name):
            guard element.hear(.accessibilityAction(name), in: runtime) else { throw DriverCannot(act, on: element) }
        case .adjust(let step):
            guard element.hear(.accessibilityAdjustment(step), in: runtime) else { throw DriverCannot(act, on: element) }
        default:
            throw DriverCannot(act, on: element)
        }
    }

    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
        element.presented(property)
    }

    /// None served: a test window's requests go where its application sends them.
    func served() throws -> String {
        throw DriverCannot("serve a request")
    }

    /// None held: the window stands up no server.
    func heldRequests() throws -> (taken: Int, stopped: Int) {
        throw DriverCannot("count the requests held")
    }

    /// A slider's thumb let go at `value`: past an end it stands at that end, and a value that is no number no thumb
    /// reaches.
    private func slide(to value: Double, on element: MountedElement, in runtime: HostRuntime) throws {
        guard value.isFinite else {
            throw DriverCannot("slide on \(element.type.name)", because: "its thumb reaches no such value")
        }
        let given = RangeArithmetic.ends(
            of: element.type, minimum: element.number(RangeElementContract.minimum.token),
            maximum: element.number(RangeElementContract.maximum.token))
        let ends = RangeArithmetic.range(given.minimum, given.maximum)
        let reached = RangeArithmetic.clamped(value, lower: ends.lower, upper: ends.upper)
        element.reportUserChange(RangeElementContract.value.token, .valueChanged, .number(reached), in: runtime)
    }

    /// One step of a stepper, as its buttons take it: none where its way is at the range's end.
    private func step(up: Bool, on element: MountedElement, in runtime: HostRuntime) throws {
        let given = RangeArithmetic.ends(
            of: element.type, minimum: element.number(RangeElementContract.minimum.token),
            maximum: element.number(RangeElementContract.maximum.token))
        let ends = RangeArithmetic.range(given.minimum, given.maximum)
        let value = element.number(RangeElementContract.value.token) ?? ends.lower
        let ways = RangeArithmetic.stepsWay(value, lower: ends.lower, upper: ends.upper)
        guard up ? ways.up : ways.down else {
            throw DriverCannot("step on \(element.type.name)", because: "it stands at the end of its range")
        }
        let stepped = RangeArithmetic.step(
            from: value, up: up, step: RangeArithmetic.step(element.number(StepperContract.step.token)),
            lower: ends.lower, upper: ends.upper)
        element.reportUserChange(RangeElementContract.value.token, .valueChanged, .number(stepped), in: runtime)
    }

    /// The view a tap on `element` reaches: the nearest view hearing taps from it outward through passive parts, as a
    /// toolkit hands a click up to the view listening for it - none past a control, which takes its own - else
    /// `element` itself.
    static func tapTaker(of element: MountedElement) -> MountedElement {
        var each: MountedElement? = element
        while let view = each {
            if view.hearing.contains(.taps) { return view }
            guard TestCollection.isPassive(view) else { return element }
            each = view.parent
        }
        return element
    }

    func tapItem(at element: MountedElement, count: Int) -> Bool {
        guard let row = TestCollection.row(at: element) else { return false }
        focus(row.list)
        for run in 1...max(count, 1) { row.items.userTapped(row.id, count: run) }
        return true
    }

    /// The keyboard moved to `element`: every element following the focus hears where it now is, as a host's
    /// toolkit tells it.
    private func moveFocus(to element: MountedElement?, in runtime: HostRuntime) {
        focused = element
        hadFocus = element != nil
        runtime.tree.root?.reportFocus(in: runtime) { holder in
            var candidate = self.focused
            while let view = candidate {
                if view === holder { return true }
                candidate = view.parent
            }
            return false
        }
    }
}

/// No windows around the tree: the one window's page hears it is shown as a host's window shows it, what a test
/// reads is the tree's, and an act - a question, a file - is answered as a host answers one it cannot perform.
extension ToolkitlessDriver: RuntimeToolkit {
    /// A test's device stands in UTC, wherever it runs.
    var localClock: HostLocalClock { HostLocalClock(setsSeconds: true) { _ in 0 } }

    func presentRendered(touchedChrome: Bool) {
        guard let runtime else { return }
        let windows = runtime.tree.root?.windows ?? []
        let mounts = Set(windows.map(\.mount))
        presentations = presentations.filter { mounts.contains($0.key) }
        for window in windows {
            let shown = presentations[window.mount] ?? ShownWindow()
            presentations[window.mount] = shown
            _ = shown.show(window, in: runtime.sessionPhases)
        }
        arrange()
    }

    func presentFrame(movedChrome: Bool) { arrange() }

    func perform(_ call: HostActCall) {
        if respond(call) { return }
        if let runtime, call.act == .scrollTo {
            do {
                let element = try runtime.tree.element(for: call)
                guard let list = (element.native as? ToolkitlessView)?.collection else {
                    runtime.core.fail(call, "The list is unavailable", log: { _ in })
                    return
                }
                // The host layer holds the item and answers once it stands where its alignment says, as a host's.
                list.items.scroll(
                    to: call.arguments.value(1)?.string ?? "",
                    alignment: call.arguments.value(2).flatMap(ScrollAlignment.init(memberValue:)) ?? .nearest,
                    answering: call)
                arrange()
            } catch {
                runtime.core.fail(call, error.reason, log: { _ in })
            }
            return
        }
        if let runtime, call.act == .focus || call.act == .unfocus {
            do {
                let target = try runtime.tree.element(for: call)
                if call.act == .unfocus {
                    if focused === target { moveFocus(to: nil, in: runtime) }
                    runtime.core.reply(call, [])
                } else {
                    if target.acceptsAction { moveFocus(to: target, in: runtime) }
                    runtime.core.reply(call, [.bool(focused === target)])
                }
            } catch {
                runtime.core.fail(call, error.reason, log: { _ in })
            }
            return
        }
        guard let completion = call.completion else { return }
        runtime?.core.fail(completion, reason: "a test's window performs no act, and `\(call.act.name)` asks for one")
    }

    func open(link address: String) {}

    func focus(_ element: MountedElement) {
        if let runtime, element.acceptsAction { moveFocus(to: element, in: runtime) }
    }

    func cancelBarSearch(_ element: MountedElement) {
        guard let runtime else { return }
        element.reportUserChange(.text, nil, .string(""), in: runtime)
        moveFocus(to: nil, in: runtime)
    }

    /// The toggle's control is the tree's: the turn is reported as a host's control reports the user's.
    func turn(_ toggle: MountedElement) {
        guard let runtime else { return }
        toggle.reportUserChange(.isOn, .toggled, .bool(!(toggle.value(.isOn)?.bool ?? false)), in: runtime)
    }
}

/// The clock a test's window winds, a frame at a time - or the test's own, wound by hand.
@MainActor
private final class ToolkitlessClock: FrameClock {
    var time = 0.0
    var wound: StateUIHost.DriverClock?
    var now: () -> Double { { [unowned self] in wound?.now ?? time } }
    var held = false
    var onFrame: ((Double) -> Void)?
}

/// A view's native half with nothing behind it: the tree holds what it shows.
@MainActor
final class ToolkitlessView: NativeElement, PlacedView, ViewFrameReporter {
    private weak var element: MountedElement?
    private weak var runtime: HostRuntime?
    /// How its children travel to their places, where it is a layout whose children travel.
    let places = TravelingPlaces()
    var travelingPlaces: TravelingPlaces? { places }
    /// Where it stands in the layout placing it, `holder`, or in the window with none; nil while nothing places it.
    var placed: Rect?
    weak var holder: ToolkitlessView?
    var collection: TestCollection?
    /// Whether the view is a list's row standing at the estimated size, nothing measuring it.
    var estimatedRow = false

    init(element: MountedElement, runtime: HostRuntime?) {
        self.element = element
        self.runtime = runtime
        places.travelingLayouts = runtime?.travelingLayouts
    }

    var placedFrame: Rect {
        get { placed ?? Rect(x: 0, y: 0, width: 0, height: 0) }
        set { placed = newValue }
    }

    /// Where its top left corner stands in the window: its holder's corner and its place there, as it stands now.
    var corner: Point? {
        guard let placed else { return nil }
        guard let holder else { return Point(x: placed.x, y: placed.y) }
        return holder.corner.map { Point(x: $0.x + placed.x, y: $0.y + placed.y) }
    }

    func frameNumbers() -> [Double]? {
        guard let placed, let corner else { return nil }
        return MountedElement.frameNumbers(place: placed, corner: corner, content: Point(x: 0, y: 0))
    }
    func measured(width: Double?, height: Double?) -> HostChildSize {
        guard let element, let driver = runtime?.toolkit as? ToolkitlessDriver else {
            return HostChildSize(size: .zero, firstBaseline: nil)
        }
        return driver.measureChild(element, width: width, height: height)
    }
    let presentsView = true
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    // The host layer walks every property it can, on the window's clock: a movement stands where it has got to.
    func animates(_ property: PropertyKey) -> Bool { true }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        element?.configureLayoutMotion()
        viewFrameReadersChanged()
    }
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func deactivate() {}

    /// Its frame read, it says where it stands on the display's frames as a host's view does: a place on its way
    /// included, which no arrangement of the window follows.
    func viewFrameReadersChanged() {
        guard let element, let runtime else { return }
        runtime.frames.follow(self, of: element, reads: element.readsOwnFrame)
    }

    func reportFrame() {
        guard let element, let runtime, let numbers = frameNumbers() else { return }
        element.reportFrame(numbers, in: runtime)
    }
}
