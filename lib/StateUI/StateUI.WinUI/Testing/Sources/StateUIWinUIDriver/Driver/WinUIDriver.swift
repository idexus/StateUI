// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@_spi(Host) import StateUIConformance

/// The WinUI host as the conformance suite drives it: each user's act through UI Automation's pattern or the path
/// WinUI's own input takes into the host, and each read from the control itself.
/// Design: docs/design/host/conformance.md#the-driver
@MainActor
final class WinUIDriver: HostDriver {
    /// Why a field holds no word for its return key on WinUI.
    static let noReturnWord = "WinUI gives a text box no word for the return key of the keyboard on the screen"

    /// Why a field holds nothing its platform fills it in from on WinUI.
    static let nothingFilledIn = "WinUI's text box keeps no saved names, passwords or codes to fill it in from"

    /// Why a view that is no control holds no `isEnabled` on WinUI.
    static let noEnabledState =
        "WinUI keeps no enabled state on a view that is no control; the host layer holds the hand from it"

    let host = "WinUI 3"
    let cannot: [String: String] = [:]
    let platformHasNone = [
        "stand a page under what stands over it":
            "A Windows desktop window keeps no area of its content clear: nothing of the window stands over its content",
        "stand the window under a keyboard": "Windows docks no keyboard over a desktop window",
        "notch on Layout":
            "A wheel reaches the layout as WinUI's own scroller takes it, its tracker's: the tracker tells no notch",
        "read submitLabel of TextField": WinUIDriver.noReturnWord,
        "read what the platform fills in of TextField": WinUIDriver.nothingFilledIn,
        "read what the platform fills in of SearchField": WinUIDriver.nothingFilledIn,
        "read what the platform fills in of TextEditor": WinUIDriver.nothingFilledIn,
        "read submitLabel of SearchField": WinUIDriver.noReturnWord,
        "read isEnabled of Canvas": WinUIDriver.noEnabledState,
        "read isEnabled of Capsule": WinUIDriver.noEnabledState,
        "read isEnabled of Separator": WinUIDriver.noEnabledState,
        "read isEnabled of Ellipse": WinUIDriver.noEnabledState,
        "read isEnabled of Surface": WinUIDriver.noEnabledState,
        "read isEnabled of Grid": WinUIDriver.noEnabledState,
        "read isEnabled of SplitView": WinUIDriver.noEnabledState,

        "read isEnabled of Stack": WinUIDriver.noEnabledState,
        "read isEnabled of Image": WinUIDriver.noEnabledState,
        "read isEnabled of Line": WinUIDriver.noEnabledState,
        "read isEnabled of Path": WinUIDriver.noEnabledState,
        "read isEnabled of Polygon": WinUIDriver.noEnabledState,
        "read isEnabled of Polyline": WinUIDriver.noEnabledState,
        "read isEnabled of Rectangle": WinUIDriver.noEnabledState,
        "read isEnabled of Spacer": WinUIDriver.noEnabledState,
        "read isEnabled of Text": WinUIDriver.noEnabledState,
        "read isEnabled of ZStack": WinUIDriver.noEnabledState,
        "read isEnabled of SafeAreaInset": WinUIDriver.noEnabledState,
        "read isEnabled of Toolbar": WinUIDriver.noEnabledState,
        "read isEnabled of Layout": WinUIDriver.noEnabledState,
        "read growsWithText of TextEditor":
            "an editor's growing is StateUI's measuring, which no property of WinUI's holds; its frames prove it",
        "read contentMode of Rectangle": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read contentMode of Capsule": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read contentMode of Ellipse": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read contentMode of Line": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read contentMode of Path": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read contentMode of Polygon": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read contentMode of Polyline": "WinUI places a shape's figure itself, and holds no aspect; its drawing proves it",
        "read geometryTransform of Rectangle": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read geometryTransform of Capsule": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read geometryTransform of Ellipse": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read geometryTransform of Line": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read geometryTransform of Path": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read geometryTransform of Polygon": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read geometryTransform of Polyline": "WinUI folds a shape's transform into its figure; its drawing proves it",
        "read format of TimePicker":
            "WinUI's time picker holds no format: it writes hours and minutes in the user's own clock",
        "read maximumLength of TextField":
            "WinUI bounds UTF-16 units, not characters, so the host cuts what is typed; typing proves it",
        "read maximumLength of TextEditor":
            "WinUI bounds UTF-16 units, not characters, so the host cuts what is typed; typing proves it",
        "read maximumLength of SearchField":
            "WinUI bounds UTF-16 units, not characters, so the host cuts what is typed; typing proves it",
        "read padding of Grid": "WinUI's panel places its children where StateUI's layout says; their frames prove it",
        "read padding of SplitView": "WinUI's panel places its children where StateUI's layout says; their frames prove it",
        "read padding of Stack": "WinUI's panel places its children where StateUI's layout says; their frames prove it",
        "read padding of ZStack": "WinUI's panel places its children where StateUI's layout says; their frames prove it",
        "read padding of ScrollView": "WinUI's panel places its children where StateUI's layout says; their frames prove it",
        "read spacing of Stack": "WinUI's panel places its children where StateUI's layout says; their frames prove it",
    ]

    /// The host the driver started last.
    var runtime: WinUIRuntime? {
        didSet { layoutFailure = nil }
    }

    // Design: docs/design/platforms/winui/layout.md#a-layout-that-does-not-settle
    private var layoutFailure: LayoutFailure?

    func didLayOut(_ result: Int32) {
        if result != 0, layoutFailure == nil { layoutFailure = LayoutFailure(code: result) }
    }

    func checkLayout() throws {
        if let layoutFailure { throw layoutFailure }
    }

    private struct LayoutFailure: Error, CustomStringConvertible {
        let code: Int32

        var description: String {
            let value = UInt32(bitPattern: code)
            let cause = value == 0x88000fa8 || value == 0x802b0014 ? " (XAML layout cycle)" : ""
            return "WinUI UpdateLayout failed with 0x" + String(value, radix: 16) + cause
        }
    }

    /// Where the press on a private value began, while the driver holds it.
    var heldPart: Point?

    /// What the host wrote to its log since the driver started it.
    let written = WinUILogLines()

    var register: HostRegister { WinUIRealization.register.and(backendRecords) }

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        written.listen()
        Self.emptyStore()
        Self.emptyFiles()
        WinUITestHost.closeFileDialogs()
        let runtime = WinUIRuntime.running(clock: clock, reducesMotion: reducesMotion, page)
        runtime.actToolkit.holdsShareForTesting = true
        runtime.actToolkit.announcedForTesting = []
        runtime.fileToolkit.holdsLaunchesForTesting = true
        self.runtime = runtime
        return runtime.runtime.tree
    }

    func forgetWhatIsKept() {
        Self.emptyStore()
    }

    func step() {
        if let runtime { didLayOut(runtime.step()) }
        else {
            WinUITestHost.pump(0.002)
            _ = HostBoundary.runJobs()
        }
    }

    func close() {
        runtime?.finish()
        runtime = nil
    }

    func turn() {
        runtime?.runtime.pump.turn()
    }

    func frame() {
        if let runtime { didLayOut(runtime.frame()) }
    }

    func perform(_ act: DriverAction, on element: MountedElement) throws {
        if try backendPerforms(act, on: element) { return }
        let view = (element.native as? WinUIElement)?.view
        switch (act, view) {
        case (.activate, _) where element.parent?.type == .itemsView:
            guard let items = (element.parent?.native as? WinUIElement)?.view as? WinUIItemsView,
                  case .named(let identity) = element.id, items.activateForTesting(identity)
            else { throw DriverCannot(act, on: element) }
        case (.tap(let count), _) where element.parent?.type == .itemsView:
            guard let items = (element.parent?.native as? WinUIElement)?.view as? WinUIItemsView,
                  case .named(let identity) = element.id, items.clickForTesting(identity, count: count)
            else { throw DriverCannot(act, on: element) }
        case (.choose(let place), let items as WinUIItemsView): items.chooseForTesting(place)
        case (.scroll(let target), let items as WinUIItemsView): scroll(items, to: target)
        case (.activate, _): try activate(element, view)
        case (.pressKeys(let shortcut), _):
            // The keys sent as the system sends them, to the window in front.
            guard let spelled = WinUIShortcuts.spelled(shortcut) else { throw DriverCannot(act, on: element) }
            try send(spelled, to: window(of: element))
        case (.openMenu, let view?):
            // WinUI's own `ShowAt`, as the element's context request opens its menu.
            guard stateui_winui_menu_open(view.handle) else { throw DriverCannot(act, on: element) }
        case (.toggle, let toggle as WinUIToggleView): toggle.toggle()
        case (.toggle, _) where element.type == .sidebarView: try window(of: element).titleBar.chose(-2)
        case (.slide(let value), let slider as WinUISliderView): slider.move(to: value)
        case (.step(let up), let stepper as WinUIStepperView): stateui_winui_stepper_step_as_user(stepper.handle, up)
        case (.enterWords(let words), let stepper as WinUIStepperView):
            stateui_winui_stepper_enter_as_user(stepper.handle, words)
        case (.type(let words), let search as WinUISearchFieldView):
            // A search box tells the words a moment after it takes them, as a key is told before the next is typed.
            guard takesTyping(search) else { break }
            search.type(words)
            for _ in 0..<150 {
                guard element.value(.text)?.string != words else { break }
                step()
            }
        case (.type(let words), let field as WinUITextInputView): type(words, into: field)
        // The text box's own undo and redo, as the host's Edit menu does them; its other entries touch the clipboard,
        // which a run leaves be.
        case (.edit(let command), let field as WinUITextInputView) where command == .undo || command == .redo:
            stateui_winui_field_edit(field.handle, Int32(EditCommand.allCases.firstIndex(of: command) ?? 0))
        // A selection made as the keyboard and the pointer make it: the range put, which the text box tells.
        case (.selectText(let selection), let field as WinUITextInputView) where !(field is WinUISearchFieldView):
            let units = InputWordsArithmetic.utf16Selection(start: selection.start, length: selection.count, in: field.text)
            stateui_winui_field_select(field.handle, Int32(clamping: units.start), Int32(clamping: units.length))
        case (.submit, let search as WinUISearchFieldView): stateui_winui_search_submit_as_user(search.handle)
        case (.submit, let field as WinUITextInputView) where element.type == .textField:
            // Enter as the system sends it, to the field holding the keyboard: WinUI raises a text box's KeyDown from
            // the keyboard alone.
            guard let enter = WinUIShortcuts.spelled(KeyboardShortcut(.return, modifiers: [])) else {
                throw DriverCannot(act, on: element)
            }
            _ = stateui_winui_focus(field.handle, true)
            try send(enter, to: window(of: element))
        case (.choose(let place), let picker as WinUIPickerView):
            stateui_winui_picker_choose_as_user(picker.handle, Int32(place))
        case (.choose(let place), _) where element.type == .tabView: try chooseTab(place, of: element)
        case (.choose(let place), _) where element.type == .menuPicker && barMenuRow(of: element) != nil:
            // A group in a bar button's menu: its row chosen in the bar's own menu of that button.
            guard let (button, first) = barMenuRow(of: element), (0..<Self.items(of: element)).contains(place) else {
                throw DriverCannot(act, on: element)
            }
            if let (foot, slot) = footPlace(of: button) {
                let before = Self.itemsBefore(button, behindMore: foot.drawnBehindMore[slot])
                stateui_winui_bottom_toolbar_action_menu_choose(foot.handle, Int32(slot), Int32(before + first + place))
            } else if let slot = try actionPlace(of: button) {
                let bar = try window(of: button).titleBar
                let before = Self.itemsBefore(button, behindMore: bar.drawnBehindMore[slot])
                stateui_winui_title_bar_action_menu_choose(bar.handle, Int32(slot), Int32(before + first + place))
            } else {
                throw DriverCannot(act, on: element)
            }
        case (.choose(let place), _) where element.type == .menuPicker:
            // The row chosen in the menu holding it, as assistive technology chooses an item there.
            let (owner, places) = try rowPlaces(of: element)
            guard places.contains(places.lowerBound + place) else { throw DriverCannot(act, on: element) }
            stateui_winui_menus_choose(owner.handle, Int32(places.lowerBound + place))
        case (.open, let picker as WinUIPickerView): stateui_winui_picker_open_as_user(picker.handle, true)
        case (.close, let picker as WinUIPickerView): stateui_winui_picker_open_as_user(picker.handle, false)
        case (.open, let picker as WinUIDatePickerView): stateui_winui_date_set_open(picker.handle, true)
        case (.close, let picker as WinUIDatePickerView): stateui_winui_date_set_open(picker.handle, false)
        case (.pickDate(let day), let picker as WinUIDatePickerView):
            stateui_winui_date_pick_as_user(picker.handle, Int32(day.year), Int32(day.month), Int32(day.day))
        case (.pickTime(let time), let picker as WinUITimePickerView):
            stateui_winui_time_pick_as_user(picker.handle, Int32(time.hour), Int32(time.minute))
        case (.pickColor(let color), let picker as WinUIColorPickerView):
            stateui_winui_color_pick_as_user(picker.handle, color.memberValue.argb ?? 0xFF00_0000)
        // A press over a layout reaches the host's entry as the relay would hand it: the finger down where it went,
        // each move, its lift - ✓.
        case (.pressDown(let point), let view?) where view.hearing.contains(.hand):
            _ = view.heardFinger(
                phase: Int32(StateUIPressPhase.down.rawValue), pointer: 1, at: point, inView: point, time: nil)
        case (.drag(let point), let view?) where view.hearing.contains(.hand):
            _ = view.heardFinger(
                phase: Int32(StateUIPressPhase.moved.rawValue), pointer: 1, at: point, inView: point, time: nil)
        case (.lift(let point), let view?) where view.hearing.contains(.hand):
            _ = view.heardFinger(
                phase: Int32(StateUIPressPhase.letGo.rawValue), pointer: 1, at: point, inView: point, time: nil)
        case (.cancelPress, let view?) where view.hearing.contains(.hand):
            _ = view.heardFinger(
                phase: Int32(StateUIPressPhase.takenAway.rawValue), pointer: 1, at: .zero, inView: .zero, time: nil)
        // A private value: its drag and drop's way, told as the relay tells it, step by step.
        case (.pressDown(let point), let view?) where view.carriesPart:
            heldPart = point
            view.partDragged(.began, x: 0, y: 0, from: point)
        case (.drag(let point), let view?) where view.carriesPart:
            let start = heldPart ?? point
            view.partDragged(.changed, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.lift(let point), let view?) where view.carriesPart:
            let start = heldPart ?? point
            heldPart = nil
            view.partDragged(.ended, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.cancelPress, let view?) where view.carriesPart:
            let start = heldPart ?? .zero
            heldPart = nil
            view.partDragged(.cancelled, x: 0, y: 0, from: start)
        // A press on a view that hears a drag is the press the relay tells, at its point of the window's content and of
        // the view, which the host layer's rule makes a tap or a drag - ✓.
        case (.pressDown(let point), let view?) where view.hearing.contains(.drags):
            view.heardPress(.down, at: windowPoint(point, of: view, element), inView: point)
        case (.drag(let point), let view?) where view.hearing.contains(.drags):
            view.heardPress(.moved, at: windowPoint(point, of: view, element), inView: point)
        case (.lift(let point), let view?) where view.hearing.contains(.drags):
            view.heardPress(.letGo, at: windowPoint(point, of: view, element), inView: point)
        case (.cancelPress, let view?): try takeAway(view, element)
        case (.pressDown(let point), let view?): try press(view, down: true, at: point, element)
        case (.lift(let point), let view?): try press(view, down: false, at: point, element)
        case (.drag(let point), let view?) where Self.hearsPresses(view) || view.hearing.contains(.pointer):
            if Self.hearsPresses(view) { view.heardButtonPress(.changed, at: point, byFinger: false) }
            if view.hearing.contains(.pointer) { view.heard(.pointer(.pointerMoved, point)) }
        case (.hover(let point), let view?) where view.hearing.contains(.pointer):
            view.heard(.pointer(.pointerEntered, point))
            view.heard(.pointer(.pointerMoved, point))
        case (.leave, let view?) where view.hearing.contains(.pointer):
            view.heard(.pointer(.pointerExited, Point(x: 0, y: 0)))
        // A tap is the press the relay tells, as a button takes it; a run is counted as the relay counts it.
        case (.tap(let count), let view?) where view.hearing.contains(.taps):
            let middle = Point(x: (view.placed?.width ?? 0) / 2, y: (view.placed?.height ?? 0) / 2)
            for run in 1...max(count, 1) {
                if view.tapRun != nil {
                    view.heard(.tap(run: run))
                } else {
                    view.heardButtonPress(.began, at: middle, byFinger: false)
                    view.heardButtonPress(.ended, at: middle, byFinger: false)
                }
            }
        case (.longPress, let view?) where view.hearing.contains(.longPresses):
            view.heardLongPress()
        case (.pan(let offset), let view?) where view.hearing.contains(.drags):
            // The press the relay tells from the view's middle - at its point of the window's content and of the
            // view - which the host layer's rule makes a drag.
            let corner = (element.native as? WinUIElement)?.windowCorner ?? view.origin
            let middle = Point(x: view.placedFrame.width / 2, y: view.placedFrame.height / 2)
            let on = { (moved: Point) in Point(x: corner.x + middle.x + moved.x, y: corner.y + middle.y + moved.y) }
            let inView = { (moved: Point) in Point(x: middle.x + moved.x, y: middle.y + moved.y) }
            view.heardPress(.down, at: on(.zero), inView: inView(.zero))
            view.heardPress(.moved, at: on(offset), inView: inView(offset))
            view.heardPress(.letGo, at: on(offset), inView: inView(offset))
        // A throw's speed is the pointer's times, which no input a driver sends carries: the hand reaches the
        // host's entry as the relay would hand it, with the speed - ✓.
        case (.sweep(let offset, let velocity), let view?) where view.hearing.contains(.hand):
            _ = view.heardHand(phase: GesturePhase.began.rawValue, moved: Point(x: 0, y: 0))
            _ = view.heardHand(phase: GesturePhase.changed.rawValue, moved: offset)
            _ = view.heardHand(phase: GesturePhase.ended.rawValue, moved: Point(x: 0, y: 0), velocity: velocity)
        // A view that hears no hand - an axis of keyframes alone - is told none: the relay reports a hand only where
        // the host listens for one, so a user's sweep reaches nothing there.
        case (.sweep, let view?) where !view.hearing.contains(.hand):
            break
        case (.pinch(let scale, let point), let view?) where view.hearing.contains(.pinches):
            view.heard(.pinch(.began, scale: 1, at: point))
            view.heard(.pinch(.changed, scale: scale, at: point))
            view.heard(.pinch(.ended, scale: 1, at: point))
        case (.rotate(let degrees, _), let view?) where view.hearing.contains(.rotations):
            view.heard(.rotation(.began, degrees: 0))
            view.heard(.rotation(.changed, degrees: degrees))
            view.heard(.rotation(.ended, degrees: 0))
        case (.scroll(let offset), let scroll as WinUIScrollView): scroll.scroller.move(to: offset)
        case (.pullToRefresh, let scroll as WinUIScrollView):
            // The container's own request, as a pull far enough makes it.
            guard let refresh = scroll.refresh, stateui_winui_refresh_holds(refresh.handle) else {
                throw DriverCannot(act, on: element)
            }
            stateui_winui_refresh_request(refresh.handle)
        case (.focus, let view?): _ = stateui_winui_focus(view.handle, true)
        case (.goBack, _) where element.type == .navigationStack: try window(of: element).titleBar.chose(-1)
        case (.goBack, _) where element.type == .window: try window(of: element).titleBar.chose(-3)
        case (.close, let popover as WinUIPopoverView):
            // As a click beside it: the flyout hidden while it is wanted, which tells its closing.
            guard let flyout = popover.flyout else { throw DriverCannot(act, on: element) }
            stateui_winui_popover_hide(flyout)
        // The close button, as its user presses it: the system's close command, which asks before the window goes.
        case (.close, _) where element.type == .window:
            stateui_winui_window_close_as_user(try window(of: element).handle)
        case (.close, _) where element.type == .page: try sheet(of: element).chose(-2)
        case (.minimize, _) where element.type == .window: try state(of: element, inBackground: true, activated: false)
        case (.restore, _) where element.type == .window: try state(of: element, inBackground: false, activated: true)
        case (.openLink(let address), _):
            address.withCString { WinUICallbacks.table.linkOpened($0) }
        case (.switchAway, _) where element.type == .window:
            for window in runtime?.windows ?? [] {
                WinUICallbacks.table.windowStateChanged(window.window.number, false, false)
            }
        case (.switchBack, _) where element.type == .window: try state(of: element, inBackground: false, activated: true)
        case (.bringToFront, _) where element.type == .window:
            let front = try window(of: element)
            for window in runtime?.windows ?? [] where window.window !== front {
                WinUICallbacks.table.windowStateChanged(window.window.number, false, false)
            }
            try state(of: element, inBackground: false, activated: true)
        case (.answer(let button, let words), _): try answer(button, typing: words, over: element)
        case (.answerFiles(let names), _): try answerFiles(names)
        case (.lockFiles(let names), _):
            for name in names {
                try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: Self.files + "\\" + name)
            }
        case (.answerShare(let shared), _):
            guard runtime?.actToolkit.sharing != nil else { throw DriverCannot("answer a share sheet: none shows") }
            runtime?.actToolkit.answerShareForTesting(shared: shared)
        case (.accessibilityPress, let view?):
            // Narrator's press: the Invoke of the view's automation peer.
            _ = stateui_winui_press(view.handle)
        case (.dragAndDrop(let target, let across), _): try dragAndDrop(element, onto: target, across: across)
        case (.dropFiles(let names), let view?):
            guard view.offered.takesFiles else { throw DriverCannot(act, on: element) }
            for name in names { _ = FileManager.default.createFile(atPath: Self.files + "\\" + name, contents: Data(name.utf8)) }
            view.heardDrag(.filesDropped(names.map { ChosenFile(address: Self.files + "\\" + $0, name: $0) }))
        default: throw DriverCannot(act, on: element)
        }
    }

    /// Where the element's view stands in its window's content, as WinUI laid it out - an item in its cell included.
    func place(of element: MountedElement) throws -> Rect {
        try checkLayout()
        guard let view = (element.native as? WinUIElement)?.view else {
            throw DriverCannot("read where \(element.type.name) stands")
        }
        guard stateui_winui_is_loaded(view.handle) else { throw NotPlaced(element) }
        let (corner, size) = (view.origin, view.laidOutFrame)
        return Rect(x: corner.x, y: corner.y, width: size.width, height: size.height)
    }

    func drawnRect(of element: MountedElement) throws -> Rect {
        guard let view = (element.native as? WinUIElement)?.view else {
            throw DriverCannot("read where \(element.type.name) is drawn")
        }
        var bounds = [Double](repeating: 0, count: 4)
        stateui_winui_drawn_bounds(view.handle, &bounds)
        return Rect(x: bounds[0], y: bounds[1], width: bounds[2], height: bounds[3])
    }

    /// The sheet `element` stands in, on its window.
    func sheet(of element: MountedElement) throws -> WinUISheetView {
        guard let presented = element.enclosing(type: .sheet)?.children.first,
              let sheet = runtime?.controller(of: element)?.sheetForTesting(presenting: presented)
        else { throw DriverCannot("find the sheet") }
        return sheet
    }

    /// The window `element` stands in.
    /// Keys sent as the system sends them, to `window` brought in front: where it does not come there, nothing is
    /// sent - the keys would reach another application - and the case fails saying so.
    /// Design: docs/design/host/conformance.md#the-systems-input
    private func send(_ keys: (key: Int32, modifiers: Int32), to window: WinUIWindow) throws {
        guard stateui_winui_window_bring_forward(window.handle),
              stateui_winui_send_keys(window.handle, keys.key, keys.modifiers) else { throw NotInFront() }
    }

    func window(of element: MountedElement) throws -> WinUIWindow {
        guard let window = runtime?.controller(of: element)?.window else { throw DriverCannot("find the window") }
        return window
    }

    /// Tells the state of the window `element` stands in as its own events do.
    private func state(of element: MountedElement, inBackground: Bool, activated: Bool) throws {
        WinUICallbacks.table.windowStateChanged(try window(of: element).number, inBackground, activated)
    }

    /// A click on a button or a link, a menu's item chosen, a toolbar's action chosen, a view that hears taps pressed as
    /// assistive technology presses it.
    private func activate(_ element: MountedElement, _ view: WinUIView?) throws {
        switch view {
        case let button as WinUIButtonView:
            stateui_winui_button_invoke(button.handle)
            return
        case let view? where view.hearing.contains(.taps):
            guard stateui_winui_press(view.handle) else { throw DriverCannot(.activate, on: element) }
            return
        default: break
        }
        if Self.menuEntries.contains(element.type), let (button, index) = barMenuPlace(of: element) {
            if let (foot, place) = footPlace(of: button) {
                let before = Self.itemsBefore(button, behindMore: foot.drawnBehindMore[place])
                return stateui_winui_bottom_toolbar_action_menu_choose(foot.handle, Int32(place), Int32(before + index))
            }
            if let place = try actionPlace(of: button) {
                let bar = try window(of: button).titleBar
                let before = Self.itemsBefore(button, behindMore: bar.drawnBehindMore[place])
                return stateui_winui_title_bar_action_menu_choose(bar.handle, Int32(place), Int32(before + index))
            }
        }
        if Self.menuEntries.contains(element.type), let (owner, index) = menuPlace(of: element) {
            stateui_winui_menus_choose(owner.handle, Int32(index))
            return
        }
        if [.toolbarButton, .toolbarToggle].contains(element.type), let (foot, index) = footPlace(of: element) {
            if foot.drawn[index].isEnabled, !stateui_winui_bar_action_press(foot.handle, Int32(index)) { foot.chose(index) }
            return
        }
        if [.toolbarButton, .toolbarToggle].contains(element.type), let index = try actionPlace(of: element) {
            let bar = try window(of: element).titleBar
            if bar.drawn[index].isEnabled, !stateui_winui_bar_action_press(bar.handle, Int32(index)) { bar.chose(index) }
            return
        }
        throw DriverCannot(.activate, on: element)
    }

    /// Whether the relay tells `view` a press: it hears taps, or presses with no tap.
    private static func hearsPresses(_ view: WinUIView) -> Bool {
        !view.hearing.isDisjoint(with: [.taps, .presses])
    }

    /// The press under way taken away, as the relay reports a pointer WinUI cancelled or whose capture it lost: a
    /// view that hears a press told it is cancelled, a button and a slider's thumb let go.
    private func takeAway(_ view: WinUIView, _ element: MountedElement) throws {
        var done = false
        if Self.hearsPresses(view) {
            view.heardButtonPress(.cancelled, at: .zero, byFinger: false)
            done = true
        }
        switch view {
        case let button as WinUIButtonView:
            WinUICallbacks.table.held(button.number, false)
            done = true
        case let slider as WinUISliderView:
            WinUICallbacks.table.held(slider.number, false)
            done = true
        default: break
        }
        if !done { throw DriverCannot(.cancelPress, on: element) }
    }

    /// A pointer pressed down or let go: a button held, a slider's thumb taken, and a view that hears the pointer
    /// told.
    /// `point` of `view` as a point of its window's content, where the relay tells a press.
    private func windowPoint(_ point: Point, of view: WinUIView, _ element: MountedElement) -> Point {
        let corner = (element.native as? WinUIElement)?.windowCorner ?? view.origin
        return Point(x: corner.x + point.x, y: corner.y + point.y)
    }

    private func press(_ view: WinUIView, down: Bool, at point: Point, _ element: MountedElement) throws {
        var done = false
        if Self.hearsPresses(view) {
            view.heardButtonPress(down ? .began : .ended, at: point, byFinger: false)
            done = true
        }
        if view.hearing.contains(.pointer) {
            view.heard(.pointer(down ? .pointerPressed : .pointerReleased, point))
            done = true
        }
        switch view {
        case let button as WinUIButtonView:
            WinUICallbacks.table.held(button.number, down)
            done = true
        case let slider as WinUISliderView:
            WinUICallbacks.table.held(slider.number, down)
            done = true
        default: break
        }
        if !done { throw DriverCannot(down ? .pressDown(at: point) : .lift(at: point), on: element) }
    }

    /// Chooses the tab at `place` of a tabbed view: in the window's row where the window shows its tabs, else in the row
    /// the view shows.
    private func chooseTab(_ place: Int, of element: MountedElement) throws {
        guard let tabs = (element.native as? WinUIElement)?.view as? WinUITabView else {
            throw DriverCannot(.choose(place), on: element)
        }
        let row: WinUIView = tabs.showsOwnRow ? tabs.row : try window(of: element).tabRow
        stateui_winui_tabs_choose_as_user(row.handle, Int32(place))
    }

    /// Scrolls the list to `target` as the user does, as far as it reaches: WinUI's compositor moves the view a moment
    /// later, so the act is done once the view stands there.
    private func scroll(_ items: WinUIItemsView, to target: Point) {
        let reach = items.standing.reach
        let landing = Point(x: min(max(target.x, 0), reach.x), y: min(max(target.y, 0), reach.y))
        items.holders.userScrolled()
        items.scrollForTesting(to: target)
        runtime?.settle {
            let offset = items.standing.offset
            return abs(offset.x - landing.x) < 0.5 && abs(offset.y - landing.y) < 0.5
        }
    }

    /// Answers the question showing as the user does, by its button doing `button`, its field first holding
    /// `words`: a dialog takes a press once WinUI has shown it whole, so the press is tried until it lands.
    private func answer(_ button: QuestionButton, typing words: String?, over element: MountedElement) throws {
        let contents = contents(asked: element)
        guard let content = contents.first(where: { asked(over: $0.handle) != nil }) ?? contents.first else {
            throw DriverCannot("answer a question with no window")
        }
        // The relay's buttons: 0 the accepting one, 1 the cancel, 2 and on a choice's actions.
        let pressed: Int32 = switch button {
        case .accept: 0
        case .cancel: 1
        case .action(let place): Int32(place + 2)
        }
        for _ in 0..<150 {
            if asked(over: content.handle) != nil, stateui_winui_answer(content.handle, pressed, words) {
                WinUITestHost.pump(0.05)
                return
            }
            step()
        }
        throw DriverCannot("answer by \(button)")
    }

    /// Answers the file dialog showing as the user does, by the files of `names` in the driver's folder - none
    /// cancels it: Windows shows its dialog a moment after it is asked for, and a dialog just shown may not take its
    /// answer yet, so the answer is given again until the dialog is gone.
    private func answerFiles(_ names: [String]) throws {
        let paths = names.map { Self.files + "\\" + $0 }
        var answering: Int64 = 0
        for _ in 0..<150 {
            let answered = WinUIStrings.withCStrings(paths) { pointers in
                pointers.withUnsafeBufferPointer {
                    stateui_winui_answer_file_dialog(answering, $0.baseAddress, Int32(paths.count))
                }
            }
            if answered == 0, answering != 0 { return }
            answering = answered
            WinUITestHost.pump(0.1)
        }
        throw DriverCannot("answer a file dialog by \(names)")
    }

    /// Types `words` as the whole of a field's words, as its user does - selected all, then replaced: a step the
    /// box's undo takes back; a box WinUI holds read only takes none, as its keyboard takes none.
    /// Design: docs/design/platforms/winui/conformance.md#typing
    private func type(_ words: String, into field: WinUITextInputView) {
        guard takesTyping(field) else { return }
        stateui_winui_field_type_as_user(field.handle, words)
    }

    /// Whether the keyboard reaches `field`: none reaches a text box WinUI holds read only.
    private func takesTyping(_ field: WinUITextInputView) -> Bool {
        var facts = [Int32](repeating: 0, count: 9)
        stateui_winui_field_facts(field.handle, &facts)
        return facts[0] == 0
    }

    /// The folder the host keeps the application's values in while a test drives it, its own and empty at each start.
    private static let store: String = {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("stateui-conformance-\(ProcessInfo.processInfo.processIdentifier)").path
        stateui_winui_set_store(folder)
        return folder
    }()

    /// The folder the files a test opens and saves stand in, its own and empty at each start.
    static let files: String = {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("stateui-conformance-files-\(ProcessInfo.processInfo.processIdentifier)").path
            .replacingOccurrences(of: "/", with: "\\")
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        stateui_winui_keep_test_files_in(folder)
        return folder
    }()

    private static func emptyFiles() {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: files)) ?? [] {
            try? FileManager.default.removeItem(atPath: files + "\\" + name)
        }
    }

    private static func emptyStore() {
        for file in [WinUIKeptValues.valuesFile, WinUIKeptValues.scenesFile] {
            try? FileManager.default.removeItem(atPath: store + "\\" + file)
        }
    }

    /// `element` dragged onto the view of id `target` - across the one of id `across` first - as the relay tells a
    /// drag: it starts, comes over the view crossed and goes, comes over the target and is let go there, and ends.
    func dragAndDrop(_ element: MountedElement, onto target: String, across: String?) throws {
        let act = DriverAction.dragAndDrop(onto: target, across: across)
        func taking(_ id: String) throws -> WinUIView {
            let found = (runtime?.runtime.tree.root?.first(id: .named(id))?.native as? WinUIElement)?.view
            guard let found, found.offered.takesWords else { throw DriverCannot(act, on: element) }
            return found
        }
        guard let source = (element.native as? WinUIElement)?.view, let words = source.offered.words else {
            throw DriverCannot(act, on: element)
        }
        source.heardDrag(.dragStarted)
        if let across {
            let crossed = try taking(across)
            crossed.heardDrag(.dragOver)
            crossed.heardDrag(.dragLeft)
        }
        let landing = try taking(target)
        landing.heardDrag(.dragOver)
        landing.heardDrag(.textDropped(words))
        source.heardDrag(.dragEnded)
    }
}
