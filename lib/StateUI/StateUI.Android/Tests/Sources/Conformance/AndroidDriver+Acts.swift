// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// What the Android driver does as the user: a click, a toggle, words typed, a dialog answered, the activity's
/// lifecycle, and a finger's or a mouse's input as the view's own touches and hovering take it - motion events
/// dispatched to the view, in its pixels.
/// Design: docs/design/platforms/android/conformance.md#what-the-driver-does
extension AndroidDriver {
    /// Opens a bar's search from behind its magnifier before anything is done in it, as the user reaches its field; typing and
    /// submitting take the keyboard there too.
    private func reach(_ field: AndroidView, of element: MountedElement, for act: DriverAction) throws {
        guard element.type == .toolbarSearchField, !Self.isInWindow(field) else { return }
        switch act {
        case .focus:
            guard Self.openSearch(holding: field, of: element) else { throw DriverCannot(act, on: element) }
            step()
        case .type, .submit, .selectText, .edit: try perform(.focus, on: element)
        default: return
        }
    }

    func perform(_ act: DriverAction, on element: MountedElement) throws {
        let view = (element.native as? AndroidElement)?.view
        if let view { try reach(view, of: element, for: act) }
        if let field = view as? AndroidDateFieldView, try performOnDateField(act, field) { return }
        switch (act, view) {
        case (.pressKeys(let shortcut), _ as AndroidItemsView) where shortcut.key == .return && shortcut.modifiers.isEmpty:
            throw DriverCannot(
                "\(act) on ItemsView",
                because: "Return is a desktop list's key: a list on Android opens an item by a tap")
        case (.tap(let count), _) where element.parent?.type == .itemsView && count > 1:
            throw DriverCannot(
                "\(act) on an item of ItemsView",
                because: "Android clicks a list's item on every tap: a touch's tap starts its own run")
        case (.activate, _) where element.parent?.type == .itemsView, (.tap, _) where element.parent?.type == .itemsView:
            // A tap on the cell showing the item: its click, as the recycler's cell takes it.
            guard let items = (element.parent?.native as? AndroidElement)?.view as? AndroidItemsView,
                  case .named(let identity) = element.id, let cell = items.cellForTesting(identity)
            else { throw DriverCannot(act, on: element) }
            _ = Java.callBool(cell.reference, JavaAPI.performClick)
        case (.choose(let place), let items as AndroidItemsView):
            let identities = items.holders.entries.sections.flatMap(\.items)
            guard identities.indices.contains(place), let cell = items.cellForTesting(identities[place]) else {
                throw DriverCannot(act, on: element)
            }
            _ = Java.callBool(cell.reference, JavaAPI.performClick)
        case (.scroll(let target), let items as AndroidItemsView):
            items.holders.userScrolled()
            items.scrollForTesting(to: target)
        case (.endContent, let web as AndroidWebView): try Self.endContent(of: web)
        case (.activate, _) where [.menuItem, .menuToggle, .toolbarButton, .toolbarToggle].contains(element.type): try choose(element)
        case (.choose(let place), _) where element.type == .menuPicker: try heldRow(place, of: element).choose()
        case (.openMenu, let view?):
            // The view's own `showContextMenu`, as a long press asks for it.
            let said = try menu(of: element)
            guard Java.callStaticBool(Self.testMenus, Self.showContextMenu, .object(view.reference)) else {
                throw DriverCannot(act, on: element)
            }
            openedMenu = said
        // A touch clicks no view that is not enabled; `performClick` would.
        case (.activate, let button as AndroidButtonView): if Java.callBool(button.reference, JavaAPI.isEnabled) { button.click() }
        case (.toggle, let toggle as AndroidToggleView): toggle.click()
        case (.toggle, let split as AndroidSidebarView):
            // The scrim's tap hides the sidebar, the bar's button shows it: both the host's own entry.
            (element.native as? AndroidElement)?.changeSidebarVisibility(to: !split.isPresented)
        case (.type(let words), let field as AndroidTextInputView): Self.type(words, into: field)
        // The field's own undo and redo, the entries of the menu Android gives a field's words; its other entries
        // touch the clipboard, which a run leaves be.
        case (.edit(.undo), let field as AndroidTextInputView):
            guard Java.callBool(field.reference, Self.textMenuItem, .int(Self.undoItem)) else {
                throw DriverCannot(act, on: element)
            }
        case (.edit(.redo), let field as AndroidTextInputView):
            guard Java.callBool(field.reference, Self.textMenuItem, .int(Self.redoItem)) else {
                throw DriverCannot(act, on: element)
            }
        case (.selectText(let selection), let field as AndroidTextInputView): Self.select(selection, in: field)
        case (.submit, let field as AndroidTextInputView):
            // The keyboard's own action, as the field's return key says it - done where it says nothing.
            let action = Java.callInt(field.reference, Self.getImeOptions) & 0xff
            Java.call(field.reference, Self.onEditorAction, .int(action == 0 ? 6 : action))
        case (.answer(let button, let words), _):
            let (role, place): (AndroidQuestionAnswer, Int32) = switch button {
            case .accept: (.accept, -1)
            case .cancel: (.cancel, -1)
            case .action(let place): (.action, Int32(place))
            }
            let answered = Java.frame {
                Java.callStaticBool(
                    Self.dialogs, Self.answer, .int(role.rawValue), .int(place), .object(words.flatMap(Java.string)))
            }
            guard answered else { throw DriverCannot("answer by \(button)") }
        case (.dragAndDrop(let target, let across), _):
            try dragAndDrop(element, onto: target, across: across)
        case (.dropFiles(let names), let view?):
            guard view.offered.takesFiles else { throw DriverCannot(act, on: element) }
            view.heardDroppedFiles(addresses: names.map { filesFolder + $0 }, names: names)
        case (.answerFiles(let names), _):
            let answered = Java.frame {
                Java.callStaticBool(
                    Self.files, Self.answerForTesting, .object(TestContext.window.reference),
                    .object(Java.strings(names.map { filesFolder + $0 })))
            }
            guard answered else { throw DriverCannot("answer a file dialog: none is held") }
        case (.lockFiles(let names), _):
            // The folder is the address of a file's document: its path follows the scheme.
            let folder = filesFolder.hasPrefix("file://") ? String(filesFolder.dropFirst(7)) : filesFolder
            for name in names where chmod(folder + name, 0o444) != 0 { throw DriverCannot(act, on: element) }
        case (.choose(let place), let picker as AndroidPickerView) where picker.kind != .menu:
            Java.callStatic(Self.testPicker, Self.tapChoice, .object(picker.reference), .int(Int32(place)))
        case (.choose(let place), let picker as AndroidPickerView):
            // The row after the title's, as the user's tap on it in the open list chooses it.
            Java.callStatic(Self.testPicker, Self.choosePicker, .object(picker.reference), .int(Int32(place + 1)))
        case (.slide(let target), let slider as AndroidSliderView):
            guard Self.slide(slider, to: target) else { throw DriverCannot(act, on: element) }
        case (.step(let up), let stepper as AndroidStepperView):
            // A tap on its button, which a button turned off at the range's end does not take.
            Self.tap(up ? stepper.buttons.up : stepper.buttons.down, count: 1)
        case (.enterWords, is AndroidStepperView):
            throw DriverCannot("type words into a Stepper", because: "Android's stepper is two buttons, with no field")
        case (.scroll(let target), let scroll as AndroidScrollView): Self.scroll(scroll, to: target)
        case (.pullToRefresh, let pulled as any AndroidRefreshing):
            // The swipe to refresh spins as a pull far enough leaves it, then tells what hears it.
            guard let swipe = pulled.refresh?.layout.reference, Java.callBool(swipe, JavaAPI.isEnabled) else {
                throw DriverCannot(act, on: element)
            }
            Java.call(swipe, JavaAPI.setRefreshing, .bool(true))
            Java.call(swipe, JavaAPI.refreshPulled)
        case (.choose(let place), let tabs as AndroidTabView):
            guard Self.tap(tab: place, of: tabs) else { throw DriverCannot(act, on: element) }
        case (.tap(let count), let view?): Self.tap(view, count: count)
        case (.longPress, let view?): Self.longPress(view)
        case (.pan(let offset), let view?): Self.pan(view, by: offset)
        case (.sweep(let offset, let velocity), let view?):
            // One finger as the listener tells it, lifted at `velocity`: a sweep shorter than the slop goes past it its
            // way first, as a finger begins a hand only there, and back.
            let (down, move, up) = (AndroidPressPhase.down, AndroidPressPhase.move, AndroidPressPhase.letGo)
            let length = (offset.x * offset.x + offset.y * offset.y).squareRoot()
            let past = Self.pastTheSlop(offset, length: length, of: view)
            _ = view.heardFinger(phase: down.rawValue, finger: 0, at: .zero, inView: .zero, velocity: .zero)
            for point in past == offset ? [offset] : [past, offset] {
                _ = view.heardFinger(phase: move.rawValue, finger: 0, at: point, inView: point, velocity: .zero)
            }
            _ = view.heardFinger(phase: up.rawValue, finger: 0, at: offset, inView: offset, velocity: velocity)
        case (.notch(let notches), let view?):
            _ = view.heardNotches(notches)
        case (.pinch(let scale, let point), let view?):
            let (width, height) = (Float(view.frame.width), Float(view.frame.height))
            TestTouches.pinch(view, x: Float(point.x) * width, y: Float(point.y) * height, by: Float(scale))
        case (.rotate(let degrees, let point), let view?):
            let (width, height) = (Float(view.frame.width), Float(view.frame.height))
            TestTouches.rotate(view, x: Float(point.x) * width, y: Float(point.y) * height, by: Float(degrees))
        // A private value: its drag and drop's way, told as the listener tells it, step by step.
        case (.pressDown(let point), let view?) where view.carriesPart:
            view.partFrom = point
            view.partDragged(.began, x: 0, y: 0, from: point)
        case (.drag(let point), let view?) where view.carriesPart:
            view.partDragged(.changed, x: point.x - view.partFrom.x, y: point.y - view.partFrom.y, from: view.partFrom)
        case (.lift(let point), let view?) where view.carriesPart:
            view.partDragged(.ended, x: point.x - view.partFrom.x, y: point.y - view.partFrom.y, from: view.partFrom)
        case (.cancelPress, let view?) where view.carriesPart:
            view.partDragged(.cancelled, x: 0, y: 0, from: view.partFrom)
        // What a view hearing the pointer is pressed by is a pen: a finger moves over nothing.
        case (.pressDown(let point), let view?) where element.hearing.contains(.pointer):
            TestTouches.touch(view, Self.down, x: Self.pixels(point.x), y: Self.pixels(point.y), by: .pen)
        case (.drag(let point), let view?) where element.hearing.contains(.pointer):
            TestTouches.touch(view, Self.move, x: Self.pixels(point.x), y: Self.pixels(point.y), by: .pen)
        case (.lift(let point), let view?) where element.hearing.contains(.pointer):
            TestTouches.touch(view, Self.up, x: Self.pixels(point.x), y: Self.pixels(point.y), by: .pen)
        case (.pressDown(let point), let view?): view.touch(Self.down, x: Self.pixels(point.x), y: Self.pixels(point.y))
        case (.drag(let point), let view?): view.touch(Self.move, x: Self.pixels(point.x), y: Self.pixels(point.y))
        case (.lift(let point), let view?): view.touch(Self.up, x: Self.pixels(point.x), y: Self.pixels(point.y))
        // Android taking the touch away: its own cancel, dispatched as a parent taking the touch dispatches it.
        case (.cancelPress, let view?): view.touch(Self.takenAway, x: 0, y: 0)
        case (.hover(let point), let view?):
            TestTouches.hover(view, action: Self.hoverEnter, x: Self.pixels(point.x), y: Self.pixels(point.y))
            TestTouches.hover(view, action: Self.hoverMove, x: Self.pixels(point.x), y: Self.pixels(point.y))
        case (.leave, let view?): TestTouches.hover(view, action: Self.hoverExit, x: 0, y: 0)
        case (.focus, let view?):
            // The keyboard brought to the view as a tap on a field brings it: Android's own request for the focus.
            guard Java.callStaticBool(JavaAPI.views, JavaAPI.focus, .object(view.reference), .bool(true)) else {
                throw DriverCannot(act, on: element)
            }
        case (.pressKeys(let shortcut), _):
            // The key as the activity hands it on: to a view taking it, then to the views, then - none taking it -
            // to the host's shortcuts; its going up after.
            guard let pressed = AndroidShortcuts.pressed(shortcut) else { throw DriverCannot(act, on: element) }
            let character = shortcut.key.character?.unicodeScalars.first.map { Int32($0.value) } ?? 0
            if runtime?.taken(down: true, code: pressed.code, character: character, meta: pressed.meta) == true {
                _ = runtime?.taken(down: false, code: pressed.code, character: character, meta: pressed.meta)
                return
            }
            guard !TestWindow.dispatch(code: pressed.code, meta: pressed.meta) else { return }
            _ = runtime?.pressed(code: pressed.code, character: character, meta: pressed.meta)
        case (.goBack, _) where element.type == .window || element.type == .navigationStack:
            // The system's back, as the activity hands it on; what it reached, the case reads.
            _ = runtime?.goBack()
        case (.openLink(let address), _): runtime?.runtime.openLink(address)
        case (.switchAway, _) where element.type == .window: runtime?.setPhase(.inactive)
        case (.switchBack, _) where element.type == .window: runtime?.setPhase(.active)
        case (.minimize, _) where element.type == .window:
            runtime?.setPhase(.inactive)
            runtime?.setPhase(.background)
        case (.restore, _) where element.type == .window: runtime?.setPhase(.active)
        case (.close, let popover as AndroidPopoverView):
            // As a touch beside it: Android's popup window dismissed, which tells its listener.
            guard let window = popover.window else { throw DriverCannot(act, on: element) }
            Java.call(window.reference, JavaAPI.dismissPopover)
        case (.close, _) where element.type == .page:
            // The close button on the bar over the page, as a touch presses it.
            guard Self.pressNavigation(over: element) else { throw DriverCannot(act, on: element) }
        case (.close, _) where element.type == .window:
            // Back is how its user closes a window a page of which is asked first: the system's entry, as pressed.
            if HostRuntime.isAskedToClose(element), runtime?.goBack() == true { return }
            runtime?.setPhase(.inactive)
            runtime?.setPhase(.background)
            runtime?.destroying()
        case (.answerShare(let shared), _):
            guard runtime?.actToolkit.sharing != nil else { throw DriverCannot("answer a share sheet: none shows") }
            runtime?.actToolkit.answerShareForTesting(shared: shared)
        case (.performAccessibilityAction(let name), let view?):
            // The action TalkBack offers on the view's node, performed as TalkBack performs it.
            _ = TestAccessibility.perform(name, on: view)
        case (.accessibilityPress, let view?):
            // TalkBack's double tap: the click the view's node offers.
            _ = TestAccessibility.press(view)
        case (.adjust(let step), let view?):
            _ = TestAccessibility.step(up: step == .increment, on: view)
        default: throw DriverCannot(act, on: element)
        }
    }

    /// A quick run of `count` taps in the middle of `view`, each put down and lifted soon after the last.
    private static func tap(_ view: AndroidView, count: Int) {
        let (x, y) = (Float(view.frame.width) / 2, Float(view.frame.height) / 2)
        for run in 0..<Int64(max(count, 1)) {
            view.touch(down, x: x, y: y, at: run * 150)
            view.touch(up, x: x, y: y, at: run * 150 + 50)
        }
    }

    /// A finger put down in the middle of `view`, held there through Android's long-press time, and lifted.
    private static func longPress(_ view: AndroidView) {
        let (x, y) = (Float(view.frame.width) / 2, Float(view.frame.height) / 2)
        let held = Int64(Java.callStaticInt(JavaAPI.viewConfiguration, longPressTimeout)) + 100
        view.touch(down, x: x, y: y, at: 0)
        runLooper(held)
        view.touch(up, x: x, y: y, at: held)
    }

    /// A finger put down in the middle of `view`, moved by `offset` points in two steps, and lifted.
    private static func pan(_ view: AndroidView, by offset: Point) {
        let (x, y) = (Float(view.frame.width) / 2, Float(view.frame.height) / 2)
        let (across, down) = (pixels(offset.x), pixels(offset.y))
        view.touch(Self.down, x: x, y: y, at: 0)
        view.touch(move, x: x + across / 2, y: y + down / 2, at: 20)
        view.touch(move, x: x + across, y: y + down, at: 40)
        view.touch(up, x: x + across, y: y + down, at: 60)
    }

    /// The thumb moved to `value` as TalkBack's user moves it: the slider's own action setting its progress, which
    /// it says came from the user.
    private static func slide(_ slider: AndroidSliderView, to value: Double) -> Bool {
        let span = slider.maximum - slider.minimum
        let share = span > 0 ? (min(max(value, slider.minimum), slider.maximum) - slider.minimum) / span : 0
        let progress = Int32((share * Double(AndroidSliderView.steps)).rounded())
        return Java.callStaticBool(testSlider, slideTo, .object(slider.reference), .int(progress))
    }

    /// Android's scrollers moved to `target` as a finger leaves them, each along its own way: the view hears it as
    /// the user's movement.
    private static func scroll(_ scroll: AndroidScrollView, to target: Point) {
        for (scroller, across) in zip(scroll.scrollers, ways(of: scroll)) {
            let (x, y) = across ? (pixels(target.x), Float(0)) : (Float(0), pixels(target.y))
            Java.call(scroller.reference, JavaAPI.scrollTo, .int(Int32(x.rounded())), .int(Int32(y.rounded())))
        }
    }

    /// Whether each of the view's scrollers, the outermost first, moves across rather than down.
    static func ways(of scroll: AndroidScrollView) -> [Bool] {
        switch scroll.orientations {
        case .horizontal: [true]
        case .all: [false, true]
        default: [false]
        }
    }

    /// `points` in the driver's pixels, two a point.
    private static func pixels(_ points: Double) -> Float {
        Float(points * 2)
    }

    static let testSlider = Java.findClass("stateui/android/test/TestSlider")
    static let slideTo = Java.staticMethod(testSlider, "slide", "(Landroid/widget/SeekBar;I)Z")
    static let testPicker = Java.findClass("stateui/android/test/TestPicker")
    static let choosePicker = Java.staticMethod(testPicker, "choose", "(Landroid/widget/Spinner;I)V")
    static let pickerRows = Java.staticMethod(testPicker, "rows", "(Landroid/widget/Spinner;)[Ljava/lang/String;")
    static let shownWords = Java.staticMethod(testPicker, "shown", "(Landroid/view/ViewGroup;)[Ljava/lang/String;")
    static let choiceNames = Java.staticMethod(testPicker, "names", "(Landroid/view/ViewGroup;)[Ljava/lang/String;")
    static let choiceShows = Java.staticMethod(
        testPicker, "shows", "(Landroid/view/ViewGroup;ILandroid/graphics/Bitmap;)Z")
    static let choiceSide = Java.staticMethod(testPicker, "side", "(Landroid/view/ViewGroup;I)I")
    static let spare = Java.staticMethod(testPicker, "spare", "(Landroid/view/ViewGroup;I)I")
    static let chosenPlace = Java.staticMethod(testPicker, "chosen", "(Landroid/view/ViewGroup;)I")
    static let tapChoice = Java.staticMethod(testPicker, "tap", "(Landroid/view/ViewGroup;I)V")
    static let getSelectedItemPosition = Java.method(
        Java.findClass("android/widget/AdapterView"), "getSelectedItemPosition", "()I")

    /// Android's long-press time, in milliseconds.
    private static let longPressTimeout = Java.staticMethod(JavaAPI.viewConfiguration, "getLongPressTimeout", "()I")

    /// A motion event's actions, as Android numbers them.
    private static let (down, up, move, takenAway) = (Int32(0), Int32(1), Int32(2), Int32(3))
    private static let (hoverMove, hoverEnter, hoverExit) = (Int32(7), Int32(9), Int32(10))

    /// Types `words` as the whole of a field's words, as a keyboard does: through the input connection the field
    /// gives a keyboard - none where it is read only - its words selected and the new ones committed over them,
    /// which its watcher hears as it hears a key.
    private static func type(_ words: String, into field: AndroidTextInputView) {
        Java.frame {
            let info = Java.new(editorInfo, newEditorInfo)
            guard let connection = Java.callObject(field.reference, onCreateInputConnection, .object(info.reference)),
                  let editable = Java.callObject(field.reference, JavaAPI.getText)
            else { return }
            _ = Java.callBool(connection, setSelection, .int(0), .int(Java.callInt(editable, length)))
            _ = Java.callBool(connection, commitText, .object(Java.string(words)), .int(1))
        }
    }

    /// Selects in a field as a keyboard does: through the input connection the field gives a keyboard, in the
    /// UTF-16 units Android counts in.
    private static func select(_ selection: TextSelection, in field: AndroidTextInputView) {
        Java.frame {
            let info = Java.new(editorInfo, newEditorInfo)
            guard let connection = Java.callObject(field.reference, onCreateInputConnection, .object(info.reference))
            else { return }
            let units = InputWordsArithmetic.utf16Selection(start: selection.start, length: selection.count, in: field.text)
            _ = Java.callBool(
                connection, setSelection, .int(Int32(units.start)), .int(Int32(units.start + units.length)))
        }
    }

    static let editorInfo = Java.findClass("android/view/inputmethod/EditorInfo")
    /// A text view's menu entry done as the user chooses it, and the numbers of its undo and redo
    /// (`android.R.id.undo`, `android.R.id.redo`).
    static let textMenuItem = Java.method(JavaAPI.textView, "onTextContextMenuItem", "(I)Z")
    static let undoItem: Int32 = 0x0102_0032
    static let redoItem: Int32 = 0x0102_0033
    static let newEditorInfo = Java.method(editorInfo, "<init>", "()V")
    static let onCreateInputConnection = Java.method(
        JavaAPI.view, "onCreateInputConnection",
        "(Landroid/view/inputmethod/EditorInfo;)Landroid/view/inputmethod/InputConnection;")
    static let inputConnection = Java.findClass("android/view/inputmethod/InputConnection")
    static let setSelection = Java.method(inputConnection, "setSelection", "(II)Z")
    static let commitText = Java.method(inputConnection, "commitText", "(Ljava/lang/CharSequence;I)Z")


    /// `element` dragged onto the view of id `target` - across the one of id `across` first - as the views' drag
    /// listeners tell it (`StateUIDrags`): the drag starts, comes over the view crossed and goes, comes over the
    /// target and is let go there, and ends.
    func dragAndDrop(_ element: MountedElement, onto target: String, across: String?) throws {
        let act = DriverAction.dragAndDrop(onto: target, across: across)
        func taking(_ id: String) throws -> AndroidView {
            let found = (runtime?.runtime.tree.root?.first(id: .named(id))?.native as? AndroidElement)?.view
            guard let found, found.offered.takesWords else { throw DriverCannot(act, on: element) }
            return found
        }
        guard let source = (element.native as? AndroidElement)?.view, let words = source.offered.words else {
            throw DriverCannot(act, on: element)
        }
        source.heardDrag(kind: 0, words: nil)
        if let across {
            let crossed = try taking(across)
            crossed.heardDrag(kind: 2, words: nil)
            crossed.heardDrag(kind: 3, words: nil)
        }
        let landing = try taking(target)
        landing.heardDrag(kind: 2, words: nil)
        landing.heardDrag(kind: 4, words: words)
        source.heardDrag(kind: 1, words: nil)
    }

    /// `offset`, `length` long, or where it goes past the slop of `view`'s hand its way where it ends short of it.
    private static func pastTheSlop(_ offset: Point, length: Double, of view: AndroidView) -> Point {
        guard case .radius(let slop) = view.handRecognition.distance, length > 0, length <= slop else { return offset }
        let scale = (slop + 1) / length
        return Point(x: offset.x * scale, y: offset.y * scale)
    }
}
