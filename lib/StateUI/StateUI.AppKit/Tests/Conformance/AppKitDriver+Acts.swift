// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance

/// What a user does, through the path AppKit's own input takes into the host: a control's action, an accessibility
/// action, the field editor, a recognizer's report, a menu's item, the window's notifications.
/// Design: docs/design/platforms/appkit/conformance.md#what-the-driver-does
extension AppKitDriver {
    /// Does `act`, what AppKit autoreleases on the way let go as it ends.
    func perform(_ act: DriverAction, on element: MountedElement) throws {
        try autoreleasepool { try performing(act, on: element) }
    }

    private func performing(_ act: DriverAction, on element: MountedElement) throws {
        layOutWindows()
        if element.type == .mapMarker { return try performOnMarker(act, element) }
        let native = element.native as? AppKitElement
        let view = native?.view?.standingControl
        switch (act, view) {
        case (.tap(let count), let map as AppKitMapView):
            // A click on a map is the map's, and the view's where it hears taps too.
            tap(native, map, count: count)
            map.tapped(at: NSPoint(x: map.bounds.midX, y: map.bounds.midY))
        case (.endContent, let web as WebKitView):
            // As WebKit tells it when the page's process dies.
            web.navigationDelegate?.webViewWebContentProcessDidTerminate?(web)
        case (.activate, _) where element.parent?.type == .itemsView, (.tap, _) where element.parent?.type == .itemsView:
            // A click on the item's cell, as the collection takes it from the window.
            let count = if case .tap(let count) = act { count } else { 1 }
            guard let items = (element.parent?.native as? AppKitElement)?.view as? AppKitItemsView,
                  case .named(let identity) = element.id, items.clickForTesting(identity, count: count)
            else { throw DriverCannot(act, on: element) }
        case (.choose(let place), let items as AppKitItemsView): items.chooseForTesting(place)
        case (.choose(let place), _) where element.type == .menuPicker:
            // The row chosen from the menu it stands in, as AppKit's menu performs an item's action.
            let row = try shownRow(place, of: element)
            guard let menu = row.menu else { throw DriverCannot(act, on: element) }
            menu.performActionForItem(at: menu.index(of: row))
        case (.scroll(let target), let items as AppKitItemsView):
            items.holders.userScrolled()
            items.scrollForTesting(to: target)
        case (.activate, _): try activate(element, view)
        case (.pressKeys(let shortcut), _): try pressKeys(shortcut, on: element, view)
        case (.toggle, let toggle as AppKitSwitchView): _ = toggle.control.accessibilityPerformPress()
        case (.toggle, let check as AppKitCheckBoxView): check.performClick(nil)
        case (.toggle, let button as AppKitToggleButtonView): button.performClick(nil)
        case (.toggle, let split as AppKitSidebarView): split.toggleForTesting()
        case (.slide(let value), let slider as AppKitSliderView):
            slider.doubleValue = value
            slider.sendAction(slider.action, to: slider.target)
        case (.enterWords, is AppKitStepperView):
            throw DriverCannot("type words into a Stepper", because: "the Mac's stepper is two arrows, with no field")
        case (.step(let up), let stepper as AppKitStepperView):
            // What a click on either arrow does: the value one increment on, within the range, then the action.
            let stepped = stepper.doubleValue + (up ? stepper.increment : -stepper.increment)
            stepper.doubleValue = min(max(stepped, stepper.minValue), stepper.maxValue)
            stepper.sendAction(stepper.action, to: stepper.target)
        case (.type(let words), let field as AppKitTextFieldView): try type(words, into: field.textField)
        case (.type(let words), let search as AppKitSearchFieldView): try type(words, into: search)
        case (.type(let words), let editor as AppKitTextEditorView): try type(words, into: editor.textView)
        case (.edit(let command), let field as AppKitTextFieldView): try edit(command, in: field.textField, element)
        case (.edit(let command), let search as AppKitSearchFieldView): try edit(command, in: search, element)
        case (.edit(let command), let editor as AppKitTextEditorView): try edit(command, in: editor.textView, element)
        case (.selectText(let selection), let field as AppKitTextFieldView): try select(selection, in: field.textField)
        case (.selectText(let selection), let search as AppKitSearchFieldView): try select(selection, in: search)
        case (.selectText(let selection), let editor as AppKitTextEditorView): try select(selection, in: editor.textView)
        case (.submit, let field as AppKitTextFieldView): try submit(field.textField)
        case (.submit, let search as AppKitSearchFieldView): try submit(search)
        case (.choose(let place), let picker as any AppKitChoosing): picker.chooseForTesting(index: place)
        case (.choose(let place), let tabs as AppKitTabView): try choose(place, of: tabs, element)
        case (.open, let picker as AppKitPickerView): picker.menuWillOpen(NSMenu())
        case (.close, let picker as AppKitPickerView): picker.menuDidClose(NSMenu())
        case (.pickDate(let day), let picker as AppKitDatePickerView): picker.chooseForTesting(day)
        case (.pickTime(let time), let picker as AppKitTimePickerView): picker.chooseForTesting(time)
        case (.pickColor(let color), let picker as AppKitColorPickerView):
            // What the color panel does as the user chooses: the well takes the color, then sends its action.
            picker.color = nsColor(color.memberValue) ?? .black
            picker.sendAction(picker.action, to: picker.target)
        case (.pressDown(let point), _) where native?.handReader != nil: native?.handReader?.dragging.pressed(at: point)
        case (.drag(let point), _) where native?.handReader != nil: native?.handReader?.dragging.moved(to: point)
        case (.lift, _) where native?.handReader != nil: native?.handReader?.dragging.released()
        // AppKit taking the drag away: its recognizer's cancelled state, as its action tells it.
        case (.cancelPress, _) where native?.handReader != nil:
            native?.handReader?.dragging.recognized(.cancelled, at: .zero, moved: .zero)
        // A private value: its drag and drop's way, told as the session tells it, step by step.
        case (.pressDown(let point), _) where native?.dragSource?.carriesPart == true:
            heldPan = (element.mount, point)
            native?.dragSource?.dragged(.began, x: 0, y: 0, from: point)
        case (.drag(let point), _) where heldPan?.mount == element.mount && native?.dragSource?.carriesPart == true:
            let start = heldPan?.start ?? .zero
            native?.dragSource?.dragged(.changed, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.lift(let point), _) where heldPan?.mount == element.mount && native?.dragSource?.carriesPart == true:
            let start = heldPan?.start ?? .zero
            heldPan = nil
            native?.dragSource?.dragged(.ended, x: point.x - start.x, y: point.y - start.y, from: start)
        // A press held on a view that hears only a press dragged: its pan, moved and let go step by step.
        case (.pressDown(let point), _) where native?.panRecognizer != nil && native?.tapRecognizer != nil:
            heldPan = (element.mount, point)
            native?.panRecognizer?.dragged(.began, x: 0, y: 0, from: point)
        case (.drag(let point), _) where heldPan?.mount == element.mount:
            let start = heldPan?.start ?? .zero
            native?.panRecognizer?.dragged(.changed, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.lift(let point), _) where heldPan?.mount == element.mount:
            let start = heldPan?.start ?? .zero
            heldPan = nil
            native?.panRecognizer?.dragged(.ended, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.pressDown(let point), let view?): try press(view, native, down: true, at: point, element)
        case (.lift(let point), let view?): try press(view, native, down: false, at: point, element)
        case (.cancelPress, let view?): try takeAway(view, native, element)
        case (.drag(let point), _) where native?.pressRecognizer != nil || native?.pointerRecognizer != nil:
            native?.pressRecognizer?.press(.changed, at: point)
            native?.pointerRecognizer?.pointed(.pointerMoved, at: point)
        case (.hover(let point), _) where native?.pointerRecognizer != nil:
            native?.pointerRecognizer?.pointed(.pointerEntered, at: point)
            native?.pointerRecognizer?.pointed(.pointerMoved, at: point)
        case (.leave, _) where native?.pointerRecognizer != nil:
            native?.pointerRecognizer?.pointed(.pointerExited, at: Point(x: 0, y: 0))
        case (.tap(let count), let view?) where native?.tapRecognizer != nil: tap(native, view, count: count)
        case (.longPress, _) where native?.longPressRecognizer != nil:
            native?.longPressRecognizer?.longPressed()
        case (.pan(let offset), _) where native?.panRecognizer != nil:
            // Pressed in the view's middle, as a hand does.
            let size = native?.view?.bounds.size ?? .zero
            let middle = Point(x: Double(size.width) / 2, y: Double(size.height) / 2)
            native?.panRecognizer?.dragged(.began, x: 0, y: 0, from: middle)
            native?.panRecognizer?.dragged(.changed, x: offset.x, y: offset.y, from: middle)
            native?.panRecognizer?.dragged(.ended, x: offset.x, y: offset.y, from: middle)
        case (.sweep(let offset, let velocity), _) where native?.handReader != nil:
            native?.handReader?.hand(.began, moved: .zero)
            native?.handReader?.hand(.changed, moved: offset)
            native?.handReader?.hand(.ended, moved: .zero, velocity: velocity)
        // A view that hears no hand - an axis of keyframes alone - holds no reader of the host's: a sweep reaches
        // nothing, as AppKit hands it to no one.
        case (.sweep, _) where !element.hearing.contains(.hand):
            break
        case (.notch(let notches), _) where native?.handReader != nil:
            native?.handReader?.notched(notches)
        case (.pinch(let scale, let point), _) where native?.pinchRecognizer != nil:
            native?.pinchRecognizer?.pinched(.began, scale: 1, at: point)
            native?.pinchRecognizer?.pinched(.changed, scale: scale, at: point)
            native?.pinchRecognizer?.pinched(.ended, scale: scale, at: point)
        case (.rotate(let degrees, _), _) where native?.rotationRecognizer != nil:
            native?.rotationRecognizer?.rotated(.began, degrees: 0)
            native?.rotationRecognizer?.rotated(.changed, degrees: degrees)
            native?.rotationRecognizer?.rotated(.ended, degrees: degrees)
        case (.scroll(let offset), let scroll as AppKitScrollView):
            // A live scroll: its start, the user's move, and its rest.
            scroll.beginMovementForTesting()
            scroll.moveAsUserForTesting(to: NSPoint(offset))
            scroll.restForTesting()
        case (.focus, let view?):
            guard let window = view.window, let focusable = AppKitFocus.focusable(in: view) else {
                throw DriverCannot(act, on: element)
            }
            window.makeFirstResponder(focusable)
        case (.answer(let button, let words), _):
            guard runtime?.actToolkit.showing?.pressForTesting(button, typing: words) == true else {
                throw DriverCannot("press \(button): no question shows it")
            }
        case (.dragAndDrop(let target, let across), _):
            try dragAndDrop(element, onto: target, across: across)
        case (.dropFiles(let names), let view?):
            try dropFiles(names, on: view, element)
        case (.answerShare(let shared), _):
            guard let sheet = runtime?.actToolkit.sharing else { throw DriverCannot("answer a share sheet: none shows") }
            sheet.answerForTesting(shared: shared)
        case (.answerFiles(let names), _):
            guard let dialog = runtime?.fileToolkit.showing else { throw DriverCannot("answer a file dialog: none shows") }
            dialog.chooseForTesting(names.map { Self.files.appendingPathComponent($0) })
        case (.lockFiles(let names), _):
            for name in names {
                let path = Self.files.appendingPathComponent(name).path
                try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: path)
            }
        case (.goBack, _) where element.type == .navigationStack: try controller(of: element).toolbarForTesting
            .performForTesting(AppKitWindowToolbar.back)
        case (.goBack, _) where element.type == .window:
            // A sheet's own way back is the user's taking it away; else the toolbar's way back.
            let controller = try controller(of: element)
            if controller.modalCountForTesting > 0 {
                controller.dismissTopModalForTesting()
            } else {
                controller.toolbarForTesting.performForTesting(AppKitWindowToolbar.back)
            }
        case (.openLink(let address), _):
            runtime?.openLinks([address])
        case (.switchAway, _) where element.type == .window:
            // Another application in front takes the keyboard and the main window from every window, all AppKit tells.
            for window in windows { leaveTheFront(window) }
        case (.switchBack, _) where element.type == .window:
            comeToTheFront(try window(of: element))
        case (.bringToFront, _) where element.type == .window:
            let front = try window(of: element)
            for window in windows where window !== front { leaveTheFront(window) }
            comeToTheFront(front)
        case (.minimize, _) where element.type == .window:
            let window = try window(of: element)
            leaveTheFront(window)
            tell(NSWindow.didMiniaturizeNotification, window)
        case (.restore, _) where element.type == .window:
            let window = try window(of: element)
            tell(NSWindow.didDeminiaturizeNotification, window)
            comeToTheFront(window)
        // The close button, as its user presses it: the window's delegate is asked first.
        case (.close, _) where element.type == .window: try window(of: element).performClose(nil)
        case (.close, _) where element.type == .page:
            // The close button on the bar of the sheet the page's stack stands in, as the user presses it.
            try sheet(of: element).toolbarForTesting.performForTesting(AppKitWindowToolbar.close)
        case (.close, _) where element.type == .popover:
            // The user closing it as a click beside it does, through the popover's own close.
            guard let popover = (element.native as? AppKitElement)?.shownPopover else {
                throw DriverCannot(act, on: element)
            }
            popover.closeAsTheUser()
        case (.performAccessibilityAction(let name), let view?):
            // The action VoiceOver offers on what it meets of the view, run as VoiceOver runs it.
            let target = native?.accessibilityTarget(of: view)
            _ = target?.accessibilityCustomActions()?.first { $0.name == name }?.handler?()
        case (.accessibilityPress, let view?):
            // VoiceOver's press on what it meets of the view.
            _ = native?.accessibilityTarget(of: view).accessibilityPerformPress()
        case (.adjust(let step), let view?):
            guard let target = native?.accessibilityTarget(of: view) else { throw DriverCannot(act, on: element) }
            _ = step == .increment ? target.accessibilityPerformIncrement() : target.accessibilityPerformDecrement()
        default: throw DriverCannot(act, on: element)
        }
    }

    /// A click on a button, a menu's item chosen, a page's action taken from the toolbar, and
    /// a view that hears taps pressed as assistive technology presses it.
    private func activate(_ element: MountedElement, _ view: NSView?) throws {
        switch view {
        case let button as AppKitButtonView: button.performClick(nil)
        case let pressed as AppKitPanelView where pressed.pressAction != nil: _ = pressed.accessibilityPerformPress()
        default:
            if [.menuItem, .menuToggle].contains(element.type), let item = (element.native as? AppKitElement)?.platformMenuItem,
               let menu = item.menu {
                menu.performActionForItem(at: menu.index(of: item))
                return
            }
            if [.toolbarButton, .toolbarToggle].contains(element.type),
               let strip = strip(holding: element),
               let foot = strip.controlForTesting("StateUI.action.\(element.mount)") {
                switch foot {
                // A button whose click opens its menu is chosen by its action, its menu left closed.
                case let clicked as AppKitBarMenuButton: clicked.sendAction(clicked.action, to: clicked.target)
                case let button as NSButton: button.performClick(nil)
                case let split as AppKitBarSplit: split.button.performClick(nil)
                case let item as NSMenuItem: strip.chooseForTesting(item)
                default: throw DriverCannot(.activate, on: element)
                }
                return
            }
            if [.toolbarButton, .toolbarToggle].contains(element.type) {
                let identifier = NSToolbarItem.Identifier("StateUI.action.\(element.mount)")
                try controller(of: element).toolbarForTesting.performForTesting(identifier)
                return
            }
            throw DriverCannot(.activate, on: element)
        }
    }

    /// A quick run of clicks on the view's middle: each a press, then told with its place in the run, as AppKit's
    /// click recognizer tells it.
    private func tap(_ native: AppKitElement?, _ view: NSView, count: Int) {
        let middle = Point(x: Double(view.bounds.midX), y: Double(view.bounds.midY))
        for run in 1...max(count, 1) {
            native?.pressRecognizer?.press(.began, at: middle)
            native?.pressRecognizer?.press(.ended, at: middle)
            native?.tapRecognizer?.clicked(run: run)
        }
    }

    /// A pointer pressed down or let go: a view that hears a press or the pointer told, a button held, a slider's
    /// thumb taken.
    private func press(
        _ view: NSView, _ native: AppKitElement?, down: Bool, at point: Point, _ element: MountedElement
    ) throws {
        var done = false
        if let press = native?.pressRecognizer {
            press.press(down ? .began : .ended, at: point)
            done = true
        }
        if let pointer = native?.pointerRecognizer {
            pointer.pointed(down ? .pointerPressed : .pointerReleased, at: point)
            done = true
        }
        switch view {
        case let button as AppKitButtonView:
            down ? button.onPressed?() : button.onReleased?()
            done = true
        case let slider as AppKitSliderView:
            down ? slider.beginDrag() : slider.endDrag()
            done = true
        default: break
        }
        if !done { throw DriverCannot(down ? .pressDown(at: point) : .lift(at: point), on: element) }
    }

    /// The press under way taken away, as another gesture takes one: a view that hears a press told it is
    /// cancelled, a button let go with no click, a slider's thumb let go.
    private func takeAway(_ view: NSView, _ native: AppKitElement?, _ element: MountedElement) throws {
        var done = false
        if let press = native?.pressRecognizer {
            press.press(.cancelled, at: Point(x: 0, y: 0))
            done = true
        }
        switch view {
        case let button as AppKitButtonView:
            button.onReleased?()
            done = true
        case let slider as AppKitSliderView:
            slider.endDrag()
            done = true
        default: break
        }
        if !done { throw DriverCannot(.cancelPress, on: element) }
    }

    /// Chooses the tab at `place`: in the row beneath the window's toolbar where the window shows the tabs, else in
    /// the tab view's own.
    private func choose(_ place: Int, of tabs: AppKitTabView, _ element: MountedElement) throws {
        if tabs.tabsShownByWindow {
            try controller(of: element).tabRowForTesting.chooseForTesting(place)
        } else {
            tabs.selectForTesting(place)
        }
    }

    /// The controller of the window `element` stands in.
    func controller(of element: MountedElement) throws -> AppKitWindowController {
        guard let window = element.type == .window ? element : element.enclosing(type: .window),
              let controller = runtime?.windowsForTesting.first(where: { $0.element === window })
        else { throw DriverCannot("find the window") }
        return controller
    }

    /// The sheet `element` stands in, on its window.
    func sheet(of element: MountedElement) throws -> AppKitSheetWindowController {
        guard let presented = element.enclosing(type: .sheet)?.children.first,
              let sheet = try controller(of: element).modalsForTesting.first(where: { $0.node.element === presented })
        else { throw DriverCannot("find the sheet") }
        return sheet
    }

    /// The native windows the host shows, in the tree's order.
    var windows: [NSWindow] {
        runtime?.windowsForTesting.compactMap(\.window) ?? []
    }

    /// The native window `element` stands in.
    func window(of element: MountedElement) throws -> NSWindow {
        guard let window = runtime?.windowsForTesting.first(where: { $0.element === element })?.window else {
            throw DriverCannot("find the window")
        }
        return window
    }

    /// Tells `window`'s delegate what AppKit tells it, as `name` is posted by the window itself.
    func tell(_ name: Notification.Name, _ window: NSWindow) {
        NotificationCenter.default.post(name: name, object: window)
    }

    /// `window` comes to the front, the main window holding the keyboard, as AppKit tells a window it brings
    /// forward. The driver shows no window on the machine's screen, so no run takes the user's.
    /// Design: docs/design/platforms/appkit/conformance.md#windows
    func comeToTheFront(_ window: NSWindow?) {
        guard let window else { return }
        tell(NSWindow.didBecomeMainNotification, window)
        tell(NSWindow.didBecomeKeyNotification, window)
    }

    /// `window` leaves the front: it is neither the main window nor holds the keyboard.
    func leaveTheFront(_ window: NSWindow) {
        tell(NSWindow.didResignKeyNotification, window)
        tell(NSWindow.didResignMainNotification, window)
    }

    /// Types `words` as the whole of a field's words, through the editor AppKit gives the field that holds the
    /// keyboard: what a user's typing reports, the field reports. A field that refuses the keyboard - read-only, it
    /// takes no editor - leaves the keys to the responder the window holds, as a user's keys go.
    private func type(_ words: String, into field: NSTextField) throws {
        guard let window = field.window else { throw DriverCannot("type into a field with no window") }
        guard window.makeFirstResponder(field), let editor = field.currentEditor() as? NSTextView else {
            (window.firstResponder as? NSTextInputClient)?
                .insertText(words, replacementRange: NSRange(location: NSNotFound, length: 0))
            return
        }
        editor.selectAll(nil)
        editor.insertText(words, replacementRange: editor.selectedRange())
        // The event ends, and with it the undo group its typing opened.
        RunLoop.current.run(until: Date())
    }

    /// Types `words` as the whole of an editor's words, as the keyboard does.
    private func type(_ words: String, into editor: NSTextView) throws {
        guard let window = editor.window, window.makeFirstResponder(editor) else {
            throw DriverCannot("type into an editor in no window")
        }
        editor.selectAll(nil)
        editor.insertText(words, replacementRange: editor.selectedRange())
        // The event ends, and with it the undo group its typing opened.
        RunLoop.current.run(until: Date())
    }

    /// An Edit menu's undo or redo, as ⌘Z and ⇧⌘Z do it: on the undo of the field holding the keyboard - an editor's
    /// own, a field's its field editor's while it edits. Its other entries touch the clipboard, which a run leaves be.
    private func edit(_ command: EditCommand, in view: NSView, _ element: MountedElement) throws {
        // A field already editing keeps its field editor, and with it its steps.
        guard command == .undo || command == .redo, let window = view.window,
              (view as? NSTextField)?.currentEditor() != nil || window.firstResponder === view
                || window.makeFirstResponder(view)
        else { throw DriverCannot(.edit(command), on: element) }
        let editing = (view as? NSTextView) ?? (view as? NSTextField)?.currentEditor() as? NSTextView
        guard let undo = editing?.undoManager else { throw DriverCannot(.edit(command), on: element) }
        if command == .undo { undo.undo() } else { undo.redo() }
    }

    /// Selects in `field` as the keyboard and the pointer do, through the editor AppKit gives the field that holds
    /// the keyboard.
    private func select(_ selection: TextSelection, in field: NSTextField) throws {
        guard let window = field.window, window.makeFirstResponder(field),
              let editor = field.currentEditor() as? NSTextView
        else { throw DriverCannot("select in a field with no editor") }
        try select(selection, in: editor)
    }

    /// Selects in `editor` as the keyboard and the pointer do: the range set, which the editor tells its delegate.
    private func select(_ selection: TextSelection, in editor: NSTextView) throws {
        guard let window = editor.window, window.firstResponder === editor || window.makeFirstResponder(editor) else {
            throw DriverCannot("select in an editor in no window")
        }
        let units = InputWordsArithmetic.utf16Selection(start: selection.start, length: selection.count, in: editor.string)
        editor.setSelectedRange(NSRange(location: units.start, length: units.length))
    }

    /// Presses Return in `field`, which ends its editing as the keyboard's Return does.
    private func submit(_ field: NSTextField) throws {
        guard let window = field.window, window.makeFirstResponder(field),
              let editor = field.currentEditor() as? NSTextView
        else { throw DriverCannot("submit a field with no editor") }
        editor.insertNewline(nil)
    }
    /// `element` dragged onto the view of id `target` - across the one of id `across` first - as AppKit's dragging
    /// session tells it: its source starts, the window's root hears the drag over each view's middle and let go
    /// there, and the source ends.
    func dragAndDrop(_ element: MountedElement, onto target: String, across: String?) throws {
        let act = DriverAction.dragAndDrop(onto: target, across: across)
        let native = element.native as? AppKitElement
        guard let source = native?.dragSource, let root = native?.view?.window?.contentView,
              let drops = (root as? AppKitWindowContentView)?.drops
        else { throw DriverCannot(act, on: element) }
        func middle(_ id: String) throws -> NSPoint {
            guard let view = (runtime?.runtime.tree.root?.first(id: .named(id))?.native as? AppKitElement)?.view else {
                throw DriverCannot(act, on: element)
            }
            return view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
        }
        let carried = AppKitDrops.Carried(words: source.words)
        source.started()
        _ = drops.entered(at: try middle(across ?? target), carrying: carried, in: root)
        if across != nil { _ = drops.moved(to: try middle(target), carrying: carried, in: root) }
        _ = drops.dropped(carried)
        source.ended()
    }

    /// Files of `names`, written in the driver's folder, dragged from the system onto `view` and let go there, as
    /// AppKit's dragging destination tells the window's root.
    func dropFiles(_ names: [String], on view: NSView, _ element: MountedElement) throws {
        guard let root = view.window?.contentView,
              let drops = (root as? AppKitWindowContentView)?.drops
        else { throw DriverCannot(.dropFiles(names), on: element) }
        let files = names.map { Self.files.appendingPathComponent($0) }
        for file in files { try Data(file.lastPathComponent.utf8).write(to: file) }
        let carried = AppKitDrops.Carried(files: files)
        _ = drops.entered(at: view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil), carrying: carried, in: root)
        _ = drops.dropped(carried)
    }

    /// A shortcut pressed while the element's window is in front: the key-down AppKit makes of it, offered to the
    /// window's key equivalents, then the main menu's, then to the view holding the keyboard, as AppKit offers it.
    private func pressKeys(_ shortcut: KeyboardShortcut, on element: MountedElement, _ view: NSView?) throws {
        // What a keyboard sends, not what a key equivalent is spelled with: Delete is DEL there.
        let spelled = (key: AppKitShortcuts.typed(of: shortcut), modifiers: AppKitShortcuts.equivalent(of: shortcut).modifiers)
        let controller = try? controller(of: element)
        guard let window = view?.window ?? controller?.window ?? NSApp.windows.first(where: \.isVisible),
              let event = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: spelled.modifiers, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: spelled.key,
                charactersIgnoringModifiers: spelled.key, isARepeat: false, keyCode: 0)
        else { throw DriverCannot(.pressKeys(shortcut), on: element) }
        // The window in front: its page's menus on the menu bar, as AppKit puts them there for the key window - and
        // off it again, so no later window finds them.
        if NSApp.mainMenu == nil { NSApp.mainMenu = AppKitHost.mainMenu(newWindow: nil) }
        controller?.host?.installPageMenus(controller?.pageMenus ?? [])
        defer { controller?.host?.installPageMenus([]) }
        // The application's key monitor first, as AppKit hands it every key: one a view takes ends there.
        guard let offered = AppKitWindow.offered(event) else { return }
        if window.performKeyEquivalent(with: offered) || NSApp.mainMenu?.performKeyEquivalent(with: offered) == true {
            return
        }
        window.sendEvent(offered)
    }
}

extension NSPoint {
    /// A point of StateUI's, in AppKit's units.
    init(_ point: Point) {
        self.init(x: point.x, y: point.y)
    }
}
#endif
