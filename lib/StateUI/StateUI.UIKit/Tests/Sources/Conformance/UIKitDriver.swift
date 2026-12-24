// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// The UIKit host as the conformance suite drives it: each user's act through the control event or the delegate
/// call UIKit's own input takes into the host, and each read from the control itself.
/// Design: docs/design/host/conformance.md#the-driver
@MainActor
final class UIKitDriver: HostDriver {
    let host = "UIKit"
    let cannot = [
        "read the line of a shape drawing no outline":
            "UIKit draws no outline for a shape given no stroke, and holds none of its line",
        "read verticalScrollIndicator of ScrollView":
            "UIKit shows a scroll indicator only while the user scrolls: always and as UIKit decides show alike",
        "read horizontalScrollIndicator of ScrollView":
            "UIKit shows a scroll indicator only while the user scrolls: always and as UIKit decides show alike",
    ]
    let platformHasNone = UIKitDriver.none()

    /// What UIKit holds none of: a shape's figure placed and moved by StateUI into its path, a layout's outline held
    /// as a path, where StateUI's layout places the children and what StateUI measures - each proven by its effect
    /// in another case.
    private static func none() -> [String: String] {
        var none = [
            "read growsWithText of TextEditor":
                "an editor's growing is StateUI's measuring, which no property of UIKit's holds; its frames prove it",
        ]
        for shape in ["Capsule", "Ellipse", "Line", "Path", "Polygon", "Polyline", "Rectangle"] {
            for member in ["contentMode", "geometryTransform"] {
                none["read \(member) of \(shape)"] =
                    "StateUI places and moves a shape's figure into its layer's path, which holds no \(member); its drawing proves it"
            }
        }
        for region in ["Surface", "Spacer"] {
            none["read shape of \(region)"] = "UIKit holds a box's outline as its layer's path, no shape; its drawing proves it"
        }
        for layout in ["Grid", "Stack", "ZStack", "ScrollView"] {
            none["read shape of \(layout)"] =
                "UIKit holds a layout's outline as its layer's path, no shape; its drawing proves it"
            for member in ["padding", "ignoresSafeArea"] {
                none["read \(member) of \(layout)"] =
                    "UIKit's view places its children where StateUI's layout says; their frames prove it"
            }
        }
        none["read spacing of Stack"] = "UIKit's view places its children where StateUI's layout says; their frames prove it"
        return none
    }

    /// What the families ask of a driver that UIKit's has no path for yet says so, and stands as a dot (`·`) in
    /// UIKit's column with why, rather than failing.
    func reason(cannot ability: String) -> String? {
        cannot[ability] ?? "UIKit's driver has no path for it yet"
    }

    /// The host the driver started last.
    private(set) var runtime: UIKitRuntime?

    /// What the hosts wrote to their log since the last one started.
    private let written = UIKitLogLines()

    /// The press a finger holds down between the acts that put it down, drag it and lift it.
    var press: (pan: DrivenPan, dragging: Bool)?

    /// A private value, held by the driver: its mount and where the press began.
    var heldPart: (mount: UInt64, start: Point)?

    var register: HostRegister { UIKitRealization.register }

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        close()
        forgetWhatIsKept()
        written.listen()
        let runtime = UIKitRuntime.running(clock: clock, reducesMotion: reducesMotion, page)
        self.runtime = runtime
        Self.holdFiles(of: runtime)
        return runtime.runtime.tree
    }

    /// Runs `application` on a new host, as the next launch does: what the last kept stands.
    func start(clock: DriverClock?, application: @escaping @MainActor () -> any Application) throws -> MountedTree {
        close()
        written.listen()
        let runtime = UIKitRuntime.running(clock: clock, application: application)
        self.runtime = runtime
        Self.holdFiles(of: runtime)
        return runtime.runtime.tree
    }

    func forgetWhatIsKept() {
        TestScene.forgetWhatIsKept()
    }

    /// A menu item's action in the menu UIKit is handed now - the menu bar's, or the context menu of the view it
    /// stands under.
    func menuAction(of element: MountedElement) -> UIAction? {
        builtMenus(around: element)
        return (element.native as? UIKitElement)?.menuAction
    }

    /// The key commands among `elements` and in their submenus, in order.
    static func keyCommands(in elements: [UIMenuElement]) -> [UIKeyCommand] {
        elements.flatMap { element -> [UIKeyCommand] in
            if let command = element as? UIKeyCommand { return [command] }
            return (element as? UIMenu).map { keyCommands(in: $0.children) } ?? []
        }
    }

    /// The menus around `element` built, as UIKit is handed them now.
    func builtMenusForTesting(around element: MountedElement) {
        builtMenus(around: element)
    }

    /// The rows of a picker's group, as the menu UIKit is handed now holds them: an action each.
    func menuRows(of picker: MountedElement) -> [UIAction] {
        builtMenus(around: picker)
        return (picker.native as? UIKitElement)?.menuOptionActions ?? []
    }

    /// The row at `place` of a picker's group, as the menu UIKit is handed now holds it.
    func menuRow(_ place: Int, of picker: MountedElement) throws -> UIAction {
        let rows = menuRows(of: picker)
        guard rows.indices.contains(place) else { throw DriverCannot(.choose(place), on: picker) }
        return rows[place]
    }

    /// The row at `index` of `picker`'s group, held by its action: choosing it sends the action, as UIKit's menu does
    /// when the row is chosen.
    func heldRow(_ index: Int, of picker: MountedElement) throws -> HeldRow {
        let row = try menuRow(index, of: picker)
        return HeldRow { if !row.attributes.contains(.disabled) { UIButton().sendAction(row) } }
    }

    /// A menu's entry stating a shortcut, as the menu UIKit is handed now holds it: a key command.
    func menuCommand(of element: MountedElement) -> UIKeyCommand? {
        builtMenus(around: element)
        return (element.native as? UIKitElement)?.menuCommand
    }

    /// The submenu `element` stands as, as UIKit was last handed it - its menus built first.
    func menuSubmenu(of element: MountedElement) -> UIMenu? {
        builtMenus(around: element)
        return (element.native as? UIKitElement)?.menuSubmenu
    }

    /// Builds the menus `element` stands in, as UIKit asks for them: the menu bar's, or the context menu of the view
    /// it stands under.
    private func builtMenus(around element: MountedElement) {
        _ = runtime?.menuBar
        var holder = element.parent
        while let each = holder, (each.native as? UIKitElement)?.view == nil { holder = each.parent }
        _ = (holder?.native as? UIKitElement)?.builtContextMenu
    }

    /// What the hosts wrote to their log since the driver last started one.
    func logged() throws -> [String] {
        written.lines
    }

    var liveViews: Int? {
        UIKitElement.liveViewCount
    }

    /// Whether the element's view, or a view in it, holds the focus.
    func focused(_ element: MountedElement) throws -> Bool {
        guard let view = (element.native as? UIKitElement)?.view else {
            throw DriverCannot("read the focus of \(element.type.name)")
        }
        return UIKitElement.holdsFocus(view)
    }

    /// The view that takes the focus for `view`: it, or the first view in it that can.
    private static func focusable(in view: UIView) -> UIView? {
        if view.canBecomeFirstResponder { return view }
        for child in view.subviews { if let found = focusable(in: child) { return found } }
        return nil
    }

    /// Ends the host the driver started last.
    func close() {
        if keyboardTold { try? standUnderKeyboard(height: 0) }
        runtime?.finish()
        runtime = nil
    }

    /// Whether the driver told of a keyboard since none: the next case finds it gone.
    private var keyboardTold = false

    /// The keyboard docked at the screen's foot, told the host as UIKit tells where the keyboard goes - its frame in
    /// the screen's coordinates, at once; below the screen for none.
    /// Design: docs/design/platforms/uikit/conformance.md#a-keyboard
    func standUnderKeyboard(height: Double) throws {
        guard let screen = runtime?.roster.windows.first?.1.window?.screen else {
            throw DriverCannot("stand the window under a keyboard: no window shows")
        }
        let foot = screen.bounds.maxY - (height > 0 ? height : 0)
        let frame = CGRect(x: 0, y: foot, width: screen.bounds.width, height: max(height, 1))
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil, userInfo: [
            UIResponder.keyboardFrameEndUserInfoKey: NSValue(cgRect: frame),
            UIResponder.keyboardAnimationDurationUserInfoKey: 0.0,
        ])
        keyboardTold = height > 0
    }

    /// `element` dragged onto the view of id `target` - across the one of id `across` first - as UIKit's
    /// interactions tell it: the drag starts, comes over the view crossed and goes, comes over the target and is let
    /// go there, and ends.
    func dragAndDrop(_ element: MountedElement, onto target: String, across: String?) throws {
        let act = DriverAction.dragAndDrop(onto: target, across: across)
        func interactions(_ id: String) throws -> UIKitDragAndDrop {
            let found = runtime?.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement
            guard let dragAndDrop = found?.dragAndDrop, dragAndDrop.offered.takesWords else {
                throw DriverCannot(act, on: element)
            }
            return dragAndDrop
        }
        guard let source = (element.native as? UIKitElement)?.dragAndDrop, let words = source.offered.words else {
            throw DriverCannot(act, on: element)
        }
        source.hearForTesting(.dragStarted)
        if let across {
            let crossed = try interactions(across)
            crossed.hearForTesting(.dragOver)
            crossed.hearForTesting(.dragLeft)
        }
        let landing = try interactions(target)
        landing.hearForTesting(.dragOver)
        landing.hearForTesting(.textDropped(words))
        source.hearForTesting(.dragEnded)
    }

    /// The folder the files a test opens and saves stand in, the process's own.
    static let files = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-conformance-files")

    /// Empties the files folder, so no case reads a file another saved, and holds `runtime`'s launches back.
    private static func holdFiles(of runtime: UIKitRuntime) {
        try? FileManager.default.removeItem(at: files)
        try? FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        runtime.fileToolkit.holdsLaunchesForTesting = true
        runtime.actToolkit.announcedForTesting = []
        // A pasteboard of the driver's own name: a run never writes over the simulator's, which the Mac's follows.
        runtime.actToolkit.pasteboard = UIPasteboard(name: UIPasteboard.Name("org.stateui.conformance"), create: true)!
    }

    /// One pass of the main loop, 20 ms long: a case's 150 steps wait three seconds, which a page WebKit loads in a
    /// process of its own takes on a busy Mac. What UIKit autoreleases in it is let go as it ends.
    func step() {
        autoreleasepool {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
            _ = HostBoundary.runJobs()
            guard let runtime else { return }
            runtime.runtime.pump.turn()
            runtime.layOut()
            // What the application's turns do once a pass is laid out (`RunLoopTurns`' `laidOut`).
            runtime.letHiddenFieldGo()
            if runtime.frameClock.held { runtime.frame() }
        }
    }

    func turn() {
        runtime?.runtime.pump.turn()
        runtime?.layOut()
        runtime?.letHiddenFieldGo()
    }

    func frame() {
        runtime?.frame()
        runtime?.layOut()
    }

    /// Does `act`, what UIKit autoreleases on the way let go as it ends.
    func perform(_ act: DriverAction, on element: MountedElement) throws {
        try autoreleasepool { try performing(act, on: element) }
    }

    private func performing(_ act: DriverAction, on element: MountedElement) throws {
        if element.type == .mapMarker { return try performOnMarker(act, element) }
        let view = (element.native as? UIKitElement)?.view
        switch (act, view) {
        case (.focus, let items as UIKitItemsView):
            let list = items.collection
            guard list.allowsFocus else {
                throw DriverCannot("\(act) on ItemsView", because: "Only a single-selection list offers keyboard focus to its cells")
            }
            guard let focus = UIFocusSystem.focusSystem(for: list) else {
                throw DriverCannot("\(act) on ItemsView", because: "No keyboard focus system is active in this window")
            }
            focus.requestFocusUpdate(to: list)
            focus.updateFocusIfNeeded()
        case (.pressKeys(let shortcut), let items as UIKitItemsView) where shortcut.key == .return && shortcut.modifiers.isEmpty:
            let list = items.collection
            guard let cell = UIFocusSystem.focusSystem(for: list)?.focusedItem as? UICollectionViewCell,
                  let path = list.indexPath(for: cell) else {
                throw DriverCannot("\(act) on ItemsView", because: "UIKit has no focused cell for a hardware key")
            }
            if list.delegate?.collectionView?(list, canPerformPrimaryActionForItemAt: path) == true {
                list.delegate?.collectionView?(list, performPrimaryActionForItemAt: path)
            }
        case (.tap(let count), _) where element.parent?.type == .itemsView && count > 1:
            throw DriverCannot(
                "\(act) on an item of ItemsView",
                because: "UIKit performs an item's primary action on every tap: a touch's tap starts its own run")
        case (.pressKeys(let shortcut), _):
            // The key command the element's window offers for the shortcut, performed as UIKit performs it - else a
            // menu bar's entry's, which UIKit sends up the responder chain to the root after text takes a key typed.
            guard let root = Self.windowRoot(of: element) else { return }
            if let command = root.keyCommands?.first(where: { UIKitShortcuts.shortcut(of: $0) == shortcut }),
               let action = command.action {
                _ = root.perform(action, with: command)
            } else if let command = Self.keyCommands(in: runtime?.menuBar ?? []).first(where: {
                          UIKitShortcuts.shortcut(of: $0) == shortcut
                      }),
                      !command.attributes.contains(.disabled),
                      !KeyboardShortcuts.givesWay(shortcut, to: UIKitFocus.typing) {
                root.chooseMenuEntry(command)
            }
        case (.tap(let count), let map as UIKitMapView):
            // A tap on a map is the map's, and the view's where it hears taps too.
            try touch(element) { listening, view in Self.tap(listening, on: view, count: count) }
            map.tapped(at: CGPoint(x: map.bounds.midX, y: map.bounds.midY))
        case (.activate, _) where element.parent?.type == .itemsView, (.tap, _) where element.parent?.type == .itemsView:
            guard let items = (element.parent?.native as? UIKitElement)?.view as? UIKitItemsView,
                  case .named(let identity) = element.id
            else { throw DriverCannot(act, on: element) }
            items.tapForTesting(identity)
        case (.choose(let place), let items as UIKitItemsView): items.chooseForTesting(place)
        case (.scroll(let target), let items as UIKitItemsView):
            items.scrollViewWillBeginDragging(items.collection)
            items.scrollForTesting(to: target)
        // UIKit lets a touch reach no control that is not enabled.
        case (.activate, let button as UIKitButtonView): if button.isEnabled { button.sendActions(for: .primaryActionTriggered) }
        // A selection made as a finger makes it: the range set, which UIKit tells the view's delegate.
        case (.selectText(let selection), let editor as UIKitTextEditorView):
            editor.select(start: selection.start, length: selection.count)
            editor.delegate?.textViewDidChangeSelection?(editor)
        case (.selectText(let selection), let field as UITextField & UIKitTextInputView):
            field.select(start: selection.start, length: selection.count)
            field.delegate?.textFieldDidChangeSelection?(field)
        case (.type(let words), let editor as UIKitTextEditorView):
            // As the keyboard types: the delegate asked first, then the editor holding the keyboard, its words selected
            // and typed over - UIKit taking an undo step and telling the change.
            let whole = NSRange(location: 0, length: editor.text.utf16.count)
            guard editor.isEditable,
                  editor.delegate?.textView?(editor, shouldChangeTextIn: whole, replacementText: words) ?? true
            else { return }
            Self.typeAsTheKeyboard(words, into: editor)
        // The bar's search is typed into and searched from as its search bar tells its delegate.
        case (.type(let words), let bar as UIKitBarSearchView):
            bar.text = words
            bar.delegate?.searchBar?(bar, textDidChange: words)
        case (.submit, let bar as UIKitBarSearchView): bar.delegate?.searchBarSearchButtonClicked?(bar)
        case (.type(let words), let field as UITextField & UIKitTextInputView):
            let whole = NSRange(location: 0, length: field.words.utf16.count)
            guard field.delegate?.textField?(field, shouldChangeCharactersIn: whole, replacementString: words) ?? true
            else { return }
            Self.typeAsTheKeyboard(words, into: field)
        case (.edit(let command), let editor as UIKitTextEditorView): try Self.edit(command, in: editor, element)
        case (.edit(let command), let field as UITextField & UIKitTextInputView): try Self.edit(command, in: field, element)
        case (.submit, let field as UITextField & UIKitTextInputView): _ = field.delegate?.textFieldShouldReturn?(field)
        case (.toggle, let toggle as UIKitSwitchView):
            toggle.control.setOn(!toggle.isOn, animated: false)
            toggle.control.sendActions(for: .valueChanged)
        case (.toggle, let check as UIKitCheckBoxView): check.sendActions(for: .primaryActionTriggered)
        case (.toggle, let button as UIKitToggleButtonView): button.turnAsTheUser()
        case (.slide(let value), let slider as UIKitSliderView):
            slider.sendActions(for: .touchDown)
            slider.value = Float(value)
            slider.sendActions(for: .valueChanged)
            slider.sendActions(for: .touchUpInside)
        case (.step(let up), let stepper as UIKitStepperView):
            // A button that would step past an end is off, and says nothing.
            let stepped = min(max(stepper.value + (up ? stepper.stepValue : -stepper.stepValue), stepper.minimumValue),
                              stepper.maximumValue)
            guard stepped != stepper.value else { return }
            stepper.value = stepped
            stepper.sendActions(for: .valueChanged)
        case (.enterWords, is UIKitStepperView):
            throw DriverCannot("type words into a Stepper", because: "iOS's stepper is two buttons, with no field")
        case (.pullToRefresh, let pulled as any UIKitRefreshing):
            // A finger pulls past the top far enough: the control spins, and says it was pulled.
            guard let control = pulled.refresh.scroller?.refreshControl else { throw DriverCannot(act, on: element) }
            control.beginRefreshing()
            control.sendActions(for: .valueChanged)
        case (.scroll(let target), let scroll as UIKitScrollView):
            // A finger takes the scroller, moves it there, and lets go without a throw.
            scroll.scrollViewWillBeginDragging(scroll.scroller)
            scroll.scroller.contentOffset = scroll.native(of: target)
            scroll.scrollViewDidEndDragging(scroll.scroller, willDecelerate: false)
        case (.choose(let place), let picker as any UIKitChoosing): picker.userSelected(place)
        case (.endContent, let web as WebKitView):
            // As WebKit tells it when the page's process dies.
            web.navigationDelegate?.webViewWebContentProcessDidTerminate?(web)
        case (.focus, let view?):
            // A finger in a field: it takes the keyboard.
            guard let focusable = Self.focusable(in: view) else { throw DriverCannot(act, on: element) }
            focusable.becomeFirstResponder()
            runtime?.focusMoved()
        case (.answer(let button, let words), _):
            guard runtime?.actToolkit.showing?.press(button, typing: words) == true else {
                throw DriverCannot("press \(button): no question shows it")
            }
        case (.dragAndDrop(let target, let across), _):
            try dragAndDrop(element, onto: target, across: across)
        case (.dropFiles(let names), _):
            guard let dragAndDrop = (element.native as? UIKitElement)?.dragAndDrop, dragAndDrop.offered.takesFiles else {
                throw DriverCannot(act, on: element)
            }
            let files = names.map { Self.files.appendingPathComponent($0) }
            for file in files { try Data(file.lastPathComponent.utf8).write(to: file) }
            dragAndDrop.hearForTesting(.filesDropped(files.map(ChosenFile.init)))
        case (.answerShare(let shared), _):
            guard let sheet = runtime?.actToolkit.sharing else { throw DriverCannot("answer a share sheet: none shows") }
            sheet.answerForTesting(shared: shared)
        case (.answerFiles(let names), _):
            guard let dialog = runtime?.fileToolkit.showing, dialog.picker != nil else {
                throw DriverCannot("answer a file dialog: none shows")
            }
            dialog.chooseForTesting(names.map { Self.files.appendingPathComponent($0) })
        case (.lockFiles(let names), _):
            for name in names {
                let path = Self.files.appendingPathComponent(name).path
                try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: path)
            }
        case (.openLink(let address), _):
            // The scene's delegate hands its URL contexts to the host's entry, which no driver can make.
            let window = element.type == .window ? element : element.enclosing(type: .window)
            guard let scene = runtime?.roster.windows.first(where: { $0.0 === window })?.1.window?.windowScene else {
                throw DriverCannot(act, on: element)
            }
            runtime?.openLinks([address], in: scene)
        case (.switchAway, _) where element.type == .window: runtime?.window(element, movedTo: .inactive)
        case (.switchBack, _) where element.type == .window: runtime?.window(element, movedTo: .active)
        case (.minimize, _) where element.type == .window:
            runtime?.window(element, movedTo: .inactive)
            runtime?.window(element, movedTo: .background)
        case (.restore, _) where element.type == .window:
            runtime?.window(element, movedTo: .inactive)
            runtime?.window(element, movedTo: .active)
        case (.bringToFront, _) where element.type == .window:
            // The window taken to the front is the active one; every other window's scene resigns.
            for (other, _) in runtime?.roster.windows ?? [] where other !== element {
                runtime?.window(other, movedTo: .inactive)
            }
            runtime?.window(element, movedTo: .active)
        case (.close, _) where element.type == .popover:
            // As a tap beside it: UIKit takes the popover away, then tells its delegate.
            guard let popover = (element.native as? UIKitElement)?.shownPopover,
                  let presentation = popover.controller.presentationController
            else { throw DriverCannot(act, on: element) }
            popover.controller.dismiss(animated: false) { popover.presentationControllerDidDismiss(presentation) }
        case (.close, _) where element.type == .page:
            // The close button on the bar over the page, as the user presses it.
            guard let controller = (element.native as? UIKitElement)?.controller,
                  let close = Self.closeAction(on: controller)
            else { throw DriverCannot(act, on: element) }
            UIButton().sendAction(close)
        case (.close, _) where element.type == .window:
            // As the user swipes a window's scene away: it leaves the front, goes behind, then closes.
            runtime?.window(element, movedTo: .inactive)
            runtime?.window(element, movedTo: .background)
            runtime?.runtime.userClosed(element)
        case (.goBack, _) where element.type == .window || NodeType.pageTypes.contains(element.type):
            try performOnPages(act, on: element)
        case (.choose, _) where NodeType.pageTypes.contains(element.type):
            try performOnPages(act, on: element)
        case (.toggle, _) where element.type == .sidebarView:
            try performOnPages(act, on: element)
        case (.activate, _) where [.toolbarButton, .toolbarToggle].contains(element.type): try performOnPages(act, on: element)
        case (.activate, _) where [.menuItem, .menuToggle].contains(element.type):
            // The item as the menu UIKit is handed shows it, taken where it can be: a key command up the responder
            // chain to the window's root, an action to its handler.
            if let command = menuCommand(of: element) {
                if !command.attributes.contains(.disabled) { Self.windowRoot(of: element)?.chooseMenuEntry(command) }
                return
            }
            guard let action = menuAction(of: element) else { throw DriverCannot(act, on: element) }
            if !action.attributes.contains(.disabled) { UIButton().sendAction(action) }
        case (.choose(let place), _) where element.type == .menuPicker:
            // The row as the menu UIKit is handed shows it, sent to its handler.
            let row = try menuRow(place, of: element)
            if !row.attributes.contains(.disabled) { UIButton().sendAction(row) }
        case (.tap(let count), _): try touch(element) { listening, view in Self.tap(listening, on: view, count: count) }
        case (.longPress, _): try touch(element) { listening, view in Self.longPress(listening, on: view) }
        case (.pan(let offset), _): try touch(element) { listening, view in Self.pan(listening, on: view, by: offset) }
        case (.sweep(let offset, let velocity), _):
            try touch(element) { listening, _ in
                listening?.hand(.began, moved: .zero)
                listening?.hand(.changed, moved: offset)
                listening?.hand(.ended, moved: .zero, velocity: velocity)
            }
        case (.notch(let notches), _):
            try touch(element) { listening, _ in listening?.notched(notches) }
        case (.pinch(let scale, let share), _):
            try touch(element) { listening, view in Self.pinch(listening, on: view, by: scale, at: share) }
        case (.rotate(let degrees, _), _):
            try touch(element) { listening, view in Self.rotate(listening, on: view, by: degrees) }
        // A private value: its drag and drop's way, told as the session tells it, step by step.
        case (.pressDown(let point), _) where (element.native as? UIKitElement)?.dragAndDrop?.carriesPart == true:
            heldPart = (element.mount, point)
            (element.native as? UIKitElement)?.dragAndDrop?.dragged(.began, x: 0, y: 0, from: point)
        case (.drag(let point), _) where heldPart?.mount == element.mount:
            let start = heldPart?.start ?? .zero
            (element.native as? UIKitElement)?.dragAndDrop?.dragged(.changed, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.lift(let point), _) where heldPart?.mount == element.mount:
            let start = heldPart?.start ?? .zero
            heldPart = nil
            (element.native as? UIKitElement)?.dragAndDrop?.dragged(.ended, x: point.x - start.x, y: point.y - start.y, from: start)
        case (.cancelPress, _) where heldPart?.mount == element.mount:
            let start = heldPart?.start ?? .zero
            heldPart = nil
            (element.native as? UIKitElement)?.dragAndDrop?.dragged(.cancelled, x: 0, y: 0, from: start)
        case (.pressDown(let point), _): try touch(element) { listening, view in pressDown(listening, on: view, at: point) }
        case (.drag(let point), _): try touch(element) { listening, _ in drag(listening, to: point) }
        case (.lift(let point), _): try touch(element) { listening, _ in lift(listening, at: point) }
        case (.cancelPress, _): try touch(element) { listening, _ in takeAway(listening) }
        case (.hover(let point), _): try touch(element) { listening, view in Self.hover(listening, on: view, at: point) }
        case (.leave, _): try touch(element) { listening, view in Self.leave(listening, on: view) }
        case (.pickDate(let day), let picker as UIKitDatePickerView):
            picker.setDay(day)
            picker.sendActions(for: .valueChanged)
        case (.pickTime(let time), let picker as UIKitTimePickerView):
            picker.setTime(time)
            picker.sendActions(for: .valueChanged)
        case (.pickColor(let color), let picker as UIKitColorPickerView):
            // What the system's picker does as the user chooses: the well takes the color, then says it changed.
            picker.selectedColor = UIColor(stateUI: color.memberValue)
            picker.sendActions(for: .valueChanged)
        case (.performAccessibilityAction(let name), let view?):
            // The action VoiceOver offers on what it meets of the view, run as VoiceOver runs it.
            if let action = Self.met(view).accessibilityCustomActions?.first(where: { $0.name == name }) {
                _ = action.actionHandler?(action)
            }
        case (.accessibilityPress, let view?):
            // VoiceOver's double tap on what it meets: its activation, else a tap where it activates.
            // A split button is met by its words first.
            let whole = Self.met(view), words = (whole as? UIKitButtonView)?.isSplit == true ? whole.accessibilityElements?.first : nil
            let met = words as? NSObject ?? whole
            guard met.isAccessibilityElement, !met.accessibilityActivate() else { break }
            try touch(element) { listening, view in Self.tap(listening, on: view, count: 1) }
        case (.adjust(let step), let view?):
            // VoiceOver's swipe up or down: the step of what it meets.
            let met = Self.met(view)
            if step == .increment { met.accessibilityIncrement() } else { met.accessibilityDecrement() }
        default: throw DriverCannot(act, on: element)
        }
    }

    /// What a web view shows, by the address WebKit gives back: a document with no address of its own from the
    /// `data:` address holding it.
    private static func shown(by web: WebKitView) -> WebViewSource? {
        guard let address = web.url?.absoluteString else { return nil }
        return WebDocumentAddress.document(at: address).map { .html($0, baseAddress: nil) } ?? .address(address)
    }

    /// Where the element's view stands in its window once UIKit has laid it out, as the display's next pass shows it.
    func place(of element: MountedElement) throws -> Rect {
        runtime?.layOut()
        guard let view = (element.native as? UIKitElement)?.view else {
            throw DriverCannot("read where \(element.type.name) stands")
        }
        guard Self.window(showing: view) != nil else { throw NotPlaced(element) }
        let frame = view.convert(view.bounds, to: nil)
        return Rect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
    }

    /// The window `view` shows in: none in a cell UIKit made ahead of a list's sight, which stands hidden until it shows.
    private static func window(showing view: UIView) -> UIWindow? {
        let isAhead = sequence(first: view, next: \.superview).contains { $0 is UICollectionReusableView && $0.isHidden }
        return isAhead ? nil : view.window
    }

    func drawnRect(of element: MountedElement) throws -> Rect {
        runtime?.layOut()
        guard let view = (element.native as? UIKitElement)?.view else {
            throw DriverCannot("read where \(element.type.name) is drawn")
        }
        guard let window = Self.window(showing: view) else { throw NotPlaced(element) }
        let drawn = view.convert(view.bounds, to: window)
        return Rect(x: drawn.minX, y: drawn.minY, width: drawn.width, height: drawn.height)
    }

    /// Types `words` as the keyboard does: the field holding it, its words selected whole and typed over through the
    /// text input UIKit hands a keyboard - the field asking its delegate, taking an undo step and telling the change.
    private static func typeAsTheKeyboard(_ words: String, into field: UIView & UITextInput) {
        // A field refusing the keyboard - one read only - takes no keys.
        guard field.isFirstResponder || field.becomeFirstResponder() else { return }
        field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
        field.insertText(words)
    }

    /// An Edit menu's undo or redo, as ⌘Z and ⇧⌘Z do it: on the undo of the field holding the keyboard. Its other
    /// entries touch the clipboard, which a run leaves be.
    private static func edit(_ command: EditCommand, in field: UIResponder, _ element: MountedElement) throws {
        guard command == .undo || command == .redo, field.isFirstResponder || field.becomeFirstResponder(),
              let undo = field.undoManager
        else { throw DriverCannot(.edit(command), on: element) }
        if command == .undo { undo.undo() } else { undo.redo() }
    }

    /// What `field`'s return key says.
    static func submitLabel(of field: UITextField) -> MemberValue? {
        let key: SubmitLabel? = switch field.returnKeyType {
        case .go: .go
        case .search: .search
        case .send: .send
        case .next: .next
        case .done: .done
        case .default: .automatic
        default: nil
        }
        return key?.memberValue
    }

    /// The first element within `element` that carries a local value.
    private static func valueCarrier(in element: MountedElement) -> MountedElement? {
        if element.carriesLocalValue { return element }
        return element.children.lazy.compactMap { valueCarrier(in: $0) }.first
    }

    /// Which bar shows the search `search`, read from what the toolkit holds: its field in a bar, or its magnifier.
    func bar(showing search: MountedElement) throws -> BarPlace? {
        guard let bar = (search.native as? UIKitElement)?.view as? UIKitBarSearchView else { return nil }
        let controller = (search.enclosing(type: .page)?.native as? UIKitElement)?.controller
        let isHeld = { (items: [UIBarButtonItem]?) in
            items?.contains { $0.customView is UIKitBarSearchHolder && $0.customView === bar.superview } == true
        }
        if let toolbar = search.enclosing(type: .toolbar) {
            return isHeld(((toolbar.native as? UIKitElement)?.view as? UIToolbar)?.items) ? .content : nil
        }
        if isHeld(controller?.toolbarItems) { return .foot }
        guard let item = controller?.navigationItem, item.searchController?.searchBar === bar else { return nil }
        // The system stands a phone's among its toolbar's items.
        return controller?.toolbarItems?.contains { $0 === item.searchBarPlacementBarButtonItem } == true ? .foot : .top
    }

    /// How the bar's search `element` stands: always collapsed while its bar shows its magnifier, else as its field.
    private func searchCollapses(_ element: MountedElement) throws -> SearchCollapse {
        guard let search = (element.native as? UIKitElement)?.view as? UIKitBarSearchView else {
            throw DriverCannot(reading: ToolbarSearchFieldContract.collapses.token, of: element)
        }
        if element.enclosing(type: .toolbar) != nil { return search.holder?.standing == .folded ? .always : .automatic }
        let item = (element.enclosing(type: .page)?.native as? UIKitElement)?.controller?.navigationItem
        return item?.preferredSearchBarPlacement == .integratedButton ? .always : .automatic
    }

    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
        if property == ToolbarSearchFieldContract.collapses.token { return try searchCollapses(element).memberValue }
        if element.type == .window { return try windowHolds(property, element) }
        if property == ZStackContract.localDropRefused.token,
           let surface = (element.native as? UIKitElement)?.view as? UIKitZStackView {
            // What the surface answers the view of its own that carries the value, as UIKit asks it while it moves.
            let carrier = Self.valueCarrier(in: element).flatMap { ($0.native as? UIKitElement)?.view }
            return (surface.localDropTarget.operation(carrying: carrier) == .forbidden).memberValue
        }
        if element.type == .toolbar, property == BarElementContract.barButtonStyle.token {
            if element.value(property).flatMap(BarButtonStyle.init(memberValue:)) == .rounded {
                throw DriverCannot("draw a flat rounded toolbar button", because: "UIKit offers shared glass or a plain item.")
            }
            guard let bar = (element.native as? UIKitElement)?.view as? UIKitToolbarView,
                  let item = bar.items?.first(where: { $0.primaryAction != nil }) else {
                throw DriverCannot(reading: property, of: element)
            }
            return (item.hidesSharedBackground ? BarButtonStyle.plain : .glass).memberValue
        }
        if property == .language, let view = (element.native as? UIKitElement)?.view {
            // The language VoiceOver speaks the view's words in.
            let target = (view as? UIKitAccessibilityPresenting)?.presentedControl ?? view
            return target.accessibilityLanguage.map { LanguageTag($0).memberValue }
        }
        if element.type == .sheet, property == .background {
            // A sheet shows its page, which stands on the ground it paints - the window's, where it says none.
            let page = element.children.first.map { $0.visiblePage ?? $0 }
            guard let view = (page?.native as? UIKitElement)?.controller?.view else {
                throw DriverCannot(reading: property, of: element)
            }
            return view.backgroundColor.map { Material.color(Self.color($0)).memberValue }
        }
        if element.type == .popover, property == .isPresented {
            let controller = (element.native as? UIKitElement)?.shownPopover?.controller
            return (controller?.presentingViewController != nil && controller?.isBeingDismissed == false).memberValue
        }
        if element.type == .mapMarker { return try markerHolds(property, element) }
        if element.type == .textSpan { return try spanHolds(property, on: element) }
        if let map = (element.native as? UIKitElement)?.view as? UIKitMapView, let held = mapHolds(property, map) {
            return held
        }
        if property == .longPressDuration, let time = (element.native as? UIKitElement)?.listening?.longPressTime {
            return .number(time)
        }
        if let held = try pageHolds(property, element) { return held }
        let view = (element.native as? UIKitElement)?.view
        switch (property, view) {
        // The bar's search holds its words, what shows while there are none, its input and its key in its search bar.
        case (.text, let bar as UIKitBarSearchView): return (bar.text ?? "").memberValue
        case (.placeholder, let bar as UIKitBarSearchView): return bar.placeholder?.memberValue
        // A phone stands the search as a button in its toolbar, the bar out of sight until it is pressed.
        case (.isEnabled, let bar as UIKitBarSearchView):
            guard bar.window == nil, let item = bar.item else { return bar.searchTextField.isEnabled.memberValue }
            return item.searchBarPlacementBarButtonItem.isEnabled.memberValue
        case (.submitLabel, let bar as UIKitBarSearchView): return Self.submitLabel(of: bar.searchTextField)
        case (.selectedItems, let items as UIKitItemsView): return .strings(items.selectedForTesting)
        case (.selectionMode, let items as UIKitItemsView): return items.modeForTesting.memberValue
        case (.text, let label as UIKitTextView): return (label.text ?? "").memberValue
        case (.text, let label as UIKitSelectableTextView): return (label.text ?? "").memberValue
        // A label selects nothing; selectable words stand in a text view.
        case (.isSelectable, is UIKitTextView): return false.memberValue
        case (.isSelectable, let label as UIKitSelectableTextView): return label.isSelectable.memberValue
        case (.text, let field as any UIKitTextInputView): return field.words.memberValue
        // A field's outline as its layer draws it: its color, its width, and its corners - none for a rectangle.
        case (BorderElementContract.stroke.token, let field as any UIKitTextInputView):
            guard field.layer.borderWidth > 0 else { return nil }
            return field.layer.borderColor.map { Brush.solidColor(Self.color(UIColor(cgColor: $0))).memberValue }
        case (BorderElementContract.lineWidth.token, let field as any UIKitTextInputView): return Double(field.layer.borderWidth).memberValue
        case (.shape, let field as any UIKitTextInputView):
            let radius = Double(field.layer.cornerRadius)
            return (radius == 0 ? BoxShape.rectangle : .roundedRectangle(radius)).memberValue
        case (.selection, let field as any UIKitTextInputView):
            return TextSelection(start: field.selection.start, count: field.selection.length).memberValue
        case (.placeholder, let field as UITextField): return field.attributedPlaceholder?.string.memberValue
        case (.placeholderColor, let field as UITextField):
            guard let words = field.attributedPlaceholder, words.length > 0 else { return nil }
            return (words.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor).map { Self.color($0).memberValue }
        case (.placeholder, let editor as UIKitTextEditorView): return editor.placeholder.memberValue
        case (.isSpellCheckEnabled, let field as UITextField): return (field.spellCheckingType != .no).memberValue
        case (.isSpellCheckEnabled, let editor as UITextView): return (editor.spellCheckingType != .no).memberValue
        case (.isTextPredictionEnabled, let field as UITextField): return (field.autocorrectionType != .no).memberValue
        case (.isTextPredictionEnabled, let editor as UITextView): return (editor.autocorrectionType != .no).memberValue
        case (.isReadOnly, let editor as UIKitTextEditorView): return (!editor.isEditable && editor.isSelectable).memberValue
        case (.isReadOnly, let field as any UIKitTextInputView): return field.typing.isReadOnly.memberValue
        case (.maximumLength, let field as any UIKitTextInputView): return field.typing.maximumLength.map(\.memberValue)
        case (.isPassword, let field as UITextField): return field.isSecureTextEntry.memberValue
        case (.text, let button as UIKitButtonView): return (button.configuration?.title ?? "").memberValue
        case (.shows, let toggle as UIKitSwitchView): return TextAndIconReading.said(text: !toggle.caption.isHidden, icon: false)
        case (.shows, let check as UIKitCheckBoxView):
            return TextAndIconReading.said(text: check.configuration?.title != nil, icon: false)
        case (.isOn, let toggle as UIKitSwitchView): return toggle.isOn.memberValue
        case (.isOn, let check as UIKitCheckBoxView): return check.isOn.memberValue
        case (.isOn, let button as UIKitToggleButtonView): return button.isOn.memberValue
        case (.shows, let button as UIKitToggleButtonView):
            return TextAndIconReading.said(
                text: button.configuration?.title != nil, icon: button.configuration?.image != nil)
        // A toggle's button shows the picture of the state it stands in: its off picture only while off.
        case (.icon, let button as UIKitToggleButtonView):
            return button.configuration?.image?.accessibilityIdentifier.map { .string($0) }
        case (.offIcon, let button as UIKitToggleButtonView):
            if button.isOn { throw DriverCannot("read the off picture while it stands on") }
            return button.configuration?.image?.accessibilityIdentifier.map { .string($0) }
        case (ToggleContract.kind.token, is UIKitSwitchView): return ToggleForm.switch.kind.memberValue
        case (ToggleContract.kind.token, is UIKitCheckBoxView): return ToggleForm.checkbox.kind.memberValue
        case (ToggleContract.kind.token, is UIKitToggleButtonView): return ToggleForm.button.kind.memberValue
        // What the control is: a link is the button VoiceOver meets as a link.
        case (ButtonContract.kind.token, let button as UIKitButtonView):
            return (button.accessibilityTraits.contains(.link) ? ButtonKind.link : .button).memberValue
        case (.text, let button as UIKitToggleButtonView): return (button.configuration?.title ?? "").memberValue
        case (.text, let check as UIKitCheckBoxView): return (check.configuration?.title ?? "").memberValue
        case (.text, let toggle as UIKitSwitchView): return (toggle.caption.text ?? "").memberValue
        case (.value, let slider as UIKitSliderView): return Double(slider.value).memberValue
        case (RangeElementContract.minimum.token, let slider as UIKitSliderView): return Double(slider.minimumValue).memberValue
        case (RangeElementContract.maximum.token, let slider as UIKitSliderView): return Double(slider.maximumValue).memberValue
        case (.value, let stepper as UIKitStepperView): return stepper.value.memberValue
        case (RangeElementContract.minimum.token, let stepper as UIKitStepperView): return stepper.minimumValue.memberValue
        case (RangeElementContract.maximum.token, let stepper as UIKitStepperView): return stepper.maximumValue.memberValue
        case (.step, let stepper as UIKitStepperView): return stepper.stepValue.memberValue
        case (.progress, let bar as UIKitProgressBarView): return Double(bar.bar.progress).memberValue
        case (SpinnerContract.isAnimating.token, let spinner as UIKitSpinnerView): return spinner.indicator.isAnimating.memberValue
        case (.tint, let bar as UIKitProgressBarView): return bar.bar.progressTintColor.map { Self.color($0).memberValue }
        case (.tint, let spinner as UIKitSpinnerView): return spinner.indicator.color.map { Self.color($0).memberValue }
        case (.tint, let slider as UIKitSliderView): return slider.minimumTrackTintColor.map { Self.color($0).memberValue }
        case (.tint, let toggle as UIKitSwitchView): return toggle.control.onTintColor.map { Self.color($0).memberValue }
        case (.tint, let box as UIKitCheckBoxView): return Self.color(box.tintColor).memberValue
        case (.tint, let button as UIKitToggleButtonView): return Self.color(button.tintColor).memberValue
        case (.horizontalTextAlignment, let picker as UIKitPickerView):
            let alignments: [(UIControl.ContentHorizontalAlignment, TextAlignment)] = [
                (.leading, .start), (.center, .center), (.trailing, .end),
            ]
            return alignments.first { $0.0 == picker.contentHorizontalAlignment }?.1.memberValue
        case (.tint, let picker as UIKitPickerView):
            return picker.configuration?.indicatorColorTransformer.map { Self.color($0(.label)).memberValue }
        case (.selectedIndex, let picker as any UIKitChoosing): return (picker.selectedIndex ?? -1).memberValue
        case (.options, let picker as any UIKitChoosing): return picker.options.map(\.words).memberValue
        case (.icons, let picker as any UIKitChoosing):
            return Self.pictures(Self.faces(of: picker).map(\.picture))
        case (.iconSides, let picker as any UIKitChoosing): return Self.faces(of: picker).map(\.side).memberValue
        case (.shows, let picker as any UIKitChoosing):
            let faces = Self.faces(of: picker)
            return TextAndIconReading.said(
                text: faces.contains { !$0.words.isEmpty }, icon: faces.contains { $0.picture != nil })
        case (.placeholder, let picker as UIKitPickerView): return picker.title.memberValue
        case (.date, let picker as UIKitDatePickerView): return picker.day.memberValue
        case (.time, let picker as UIKitTimePickerView): return picker.time.memberValue
        case (.color, let picker as UIKitColorPickerView): return picker.selectedColor.map { Self.color($0).memberValue }
        case (.choosesOpacity, let picker as UIKitColorPickerView): return picker.supportsAlpha.memberValue
        case (DatePickerContract.minimum.token, let picker as UIKitDatePickerView): return picker.minimumDate.map(UIDatePicker.day(of:))?.memberValue
        case (DatePickerContract.maximum.token, let picker as UIKitDatePickerView): return picker.maximumDate.map(UIDatePicker.day(of:))?.memberValue
        case (.isRefreshEnabled, let pulled as any UIKitRefreshing):
            return (pulled.refresh.scroller?.refreshControl != nil).memberValue
        case (.isRefreshing, let pulled as any UIKitRefreshing):
            return (pulled.refresh.scroller?.refreshControl?.isRefreshing ?? false).memberValue
        case (.scrollOffset, let scroll as UIKitScrollView):
            return scroll.toolkitStanding.memberValue
        case (.orientations, let scroll as UIKitScrollView): return scroll.orientations.memberValue
        case (ImageContract.source.token, let image as UIKitImageView): return image.image?.accessibilityIdentifier.map { .string($0) }
        case (ImageContract.isAnimating.token, let image as UIKitImageView): return image.isAnimating.memberValue
        case (.userAgent, let web as WebKitView): return web.customUserAgent.memberValue
        case (WebViewContract.source.token, let web as WebKitView): return Self.shown(by: web)?.memberValue
        // Shown: in a window, and neither it nor any view it stands in hidden.
        case (.isVisible, let view?):
            return (view.window != nil && sequence(first: view, next: \.superview).allSatisfy { !$0.isHidden }).memberValue
        case (.opacity, let view?): return Double(view.alpha).memberValue
        case (.isEnabled, let control as UIControl): return control.isEnabled.memberValue
        // A switch stands beside its words: the switch itself takes the input.
        case (.isEnabled, let toggle as UIKitSwitchView): return toggle.control.isEnabled.memberValue
        case (.submitLabel, let field as UITextField): return Self.submitLabel(of: field)
        case (.showsClearButton, let field as UITextField): return (field.clearButtonMode != .never).memberValue
        // Ignoring input: UIKit passes over the view and all in it as it finds what a touch lands on.
        case (.ignoresInput, let view?): return (!view.isUserInteractionEnabled).memberValue
        case (.layoutDirection, let view?):
            return (view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? LayoutDirection.rightToLeft : .leftToRight)
                .memberValue
        case (.isEnabled, let label as UILabel): return label.isEnabled.memberValue
        case (.isEnabled, let editor as UITextView): return (editor.isEditable || editor.isSelectable).memberValue
        // A view that is no control holds whether it answers as VoiceOver meets it.
        case (.isEnabled, let view?): return (!Self.met(view).accessibilityTraits.contains(.notEnabled)).memberValue
        case (.padding, let button as UIButton):
            guard let insets = button.configuration?.contentInsets else { return nil }
            return Insets(start: insets.leading, top: insets.top, end: insets.trailing, bottom: insets.bottom).memberValue
        case (.padding, let label as UIKitTextView):
            let padding = label.padding
            let rightToLeft = label.effectiveUserInterfaceLayoutDirection == .rightToLeft
            return Insets(
                start: rightToLeft ? padding.right : padding.left, top: padding.top,
                end: rightToLeft ? padding.left : padding.right, bottom: padding.bottom).memberValue
        case (_, let view?):
            if let held = try Self.viewHolds(property, view, element.native as? UIKitElement) { return held }
            throw DriverCannot(reading: property, of: element)
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// The root of the window `element` stands in, which offers the window's key commands.
    static func windowRoot(of element: MountedElement) -> UIKitRootViewController? {
        var each: MountedElement? = element
        while let current = each, (current.native as? UIKitElement)?.view?.window == nil { each = current.parent }
        return (each?.native as? UIKitElement)?.view?.window?.rootViewController as? UIKitRootViewController
    }
}

/// The host's log, line by line, as the driver hears it.
final class UIKitLogLines: @unchecked Sendable {
    private(set) var lines: [String] = []

    /// Listens to the host's log from now on.
    @MainActor func listen() {
        lines = []
        UIKitRuntime.log = HostLog(host: "UIKit") { [self] line in
            lines.append(line)
            UIKitTestRunner.say(line.hasSuffix("\n") ? String(line.dropLast()) : line)
        }
    }
}
