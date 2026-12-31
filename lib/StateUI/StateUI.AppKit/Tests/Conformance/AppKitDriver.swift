// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance

/// The AppKit host as the conformance suite drives it: each user's act through the action, the accessibility action
/// or the field editor AppKit's own input takes into the host, and each read from the control itself.
/// Design: docs/design/host/conformance.md#the-driver
@MainActor
final class AppKitDriver: HostDriver {
    let host = "AppKit"
    let cannot = [
        "read contentMode of Button": "AppKit's button has no covering scale, as the register records: a fill shows fitted",
        "hear an undo of TextField": AppKitDriver.undoUnheard,
        "hear an undo of TextEditor": AppKitDriver.undoUnheard,
    ]

    /// Why a run hears no undo: AppKit's undo changes the words and tells no change in a test process, whose window
    /// never becomes key. The live platform tells it, as ⌘Z walked shows.
    private static let undoUnheard =
        "in a test process AppKit's undo changes the words and tells no change; ⌘Z walked live tells it the state"
    let platformHasNone = AppKitDriver.none()

    /// What AppKit holds none of: what StateUI draws in a view's `draw(_:)`, where StateUI's layout places the
    /// children, what StateUI measures and what the host cuts - each proven by its effect in another case.
    private static func none() -> [String: String] {
        var none = [
            "read growsWithText of TextEditor":
                "an editor's growing is StateUI's measuring, which no property of AppKit's holds; its frames prove it",
            "read shape of a box shorter than its radius":
                "AppKit's layer holds the radius it draws, at most half the box's shorter side; the box's drawing proves its shape",
            "stand the window under a keyboard": "a Mac shows no keyboard on its screen",
        ]
        for field in ["TextField", "SearchField", "TextEditor"] {
            none["read maximumLength of \(field)"] =
                "AppKit's field keeps no bound: the host cuts what is typed, and typing proves it"
        }
        for field in ["TextField", "SearchField"] {
            none["read submitLabel of \(field)"] = "a Mac has no keyboard on the screen whose return key says anything"
        }
        let shapePaint = [
            "contentMode", "geometryTransform", "stroke", "lineWidth", "dashPhase", "dash",
            "lineCap", "lineJoin", "miterLimit",
        ]
        for shape in ["Capsule", "Ellipse", "Line", "Path", "Polygon", "Polyline", "Rectangle"] {
            for member in shapePaint {
                none["read \(member) of \(shape)"] =
                    "StateUI draws a shape in its view's draw(_:), which holds none of its \(member); its drawing proves it"
            }
        }
        for box in ["Surface", "Grid", "Stack", "Spacer", "ZStack"] {
            for member in ["stroke", "lineWidth", "shape"] {
                none["read \(member) of \(box)"] =
                    "StateUI draws a box in its view's draw(_:), which holds none of its \(member); its drawing proves it"
            }
        }
        for layout in ["Grid", "Stack", "ZStack", "ScrollView"] {
            none["read padding of \(layout)"] =
                "AppKit's view places its children where StateUI's layout says; their frames prove it"
        }
        none["read spacing of Stack"] = "AppKit's view places its children where StateUI's layout says; their frames prove it"
        return none
    }

    /// What the families ask of a driver that AppKit's has no path for yet says so, and stands as a dot (`·`) in
    /// AppKit's column with why, rather than failing.
    func reason(cannot ability: String) -> String? {
        cannot[ability] ?? "AppKit's driver has no path for it yet"
    }

    /// The host the driver started last.
    private(set) var runtime: AppKitRuntime?

    var register: HostRegister { AppKitRealization.register }

    /// The preferences the driver's hosts keep their values in, apart from the machine's own.
    let store = UserDefaults(suiteName: "StateUI.AppKitConformance")!

    /// What the hosts wrote to their log since the last one started.
    let written = AppKitLogLines()

    /// What the system restores at the next launch: the windows open when the last host ended, each as its delegate
    /// encoded it.
    private var restorable: [ArchivedWindow] = []
    /// A pan the case holds: the view it began on and where.
    var heldPan: (mount: UInt64, start: Point)?

    /// The press the driver holds on a view that carries a value.
    var valuePress = ValuePress()

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        forgetWhatIsKept()
        let application = OneWindowApplication(page: page)
        return run(clock: clock, reducesMotion: reducesMotion) { application }
    }

    func start(clock: DriverClock?, application: @escaping @MainActor () -> any Application) throws -> MountedTree {
        run(clock: clock, reducesMotion: false, application)
    }

    /// Ends the running host without the system keeping its windows, and empties the preferences.
    func forgetWhatIsKept() {
        close()
        store.removePersistentDomain(forName: "StateUI.AppKitConformance")
        restorable = []
    }

    /// Runs `application` on a new host as a launch does: the windows the last host left open restored by the
    /// system's road before the application finishes launching, then its first window in front as AppKit brings it;
    /// the tree it mounted.
    /// Design: docs/design/platforms/appkit/conformance.md#windows
    private func run(
        clock: DriverClock?, reducesMotion: Bool, _ application: @escaping @MainActor () -> any Application
    ) -> MountedTree {
        restorable = runtime.map { Self.encoded($0.windowsForTesting) } ?? []
        close()
        Renderer.shared.setApplication(application())
        written.listen()
        let runtime = testRuntime(
            resourceDirectory: Self.pictures, preferences: store, clock: clock.map { clock in { clock.now } },
            reducesMotion: { reducesMotion })
        self.runtime = runtime
        Self.emptyFiles()
        runtime.fileToolkit.holdsLaunchesForTesting = true
        runtime.actToolkit.announcedForTesting = []
        // A pasteboard of the driver's own name: a run never writes over the user's clipboard.
        runtime.actToolkit.pasteboard = NSPasteboard(name: NSPasteboard.Name("org.stateui.conformance"))
        AppKitRestorationBroker.shared.host = runtime
        for window in restorable { Self.restore(window) }
        runtime.startForTesting()
        comeToTheFront(runtime.windowsForTesting.first?.window)
        return runtime.runtime.tree
    }

    /// Each window's restorable state as the system keeps it: what its delegate encodes, and its frame.
    private static func encoded(_ controllers: [AppKitWindowController]) -> [ArchivedWindow] {
        controllers.compactMap { controller in
            guard let window = controller.window, let identifier = window.identifier?.rawValue else { return nil }
            let archiver = NSKeyedArchiver(requiringSecureCoding: true)
            controller.window(window, willEncodeRestorableState: archiver)
            archiver.finishEncoding()
            return ArchivedWindow(identifier: identifier, state: archiver.encodedData, frame: window.frame)
        }
    }

    /// Restores a window as the system does at launch: its restoration class hears its identifier and its state,
    /// and the window it gives back stands where it stood.
    private static func restore(_ window: ArchivedWindow) {
        guard let state = try? NSKeyedUnarchiver(forReadingFrom: window.state) else { return }
        AppKitWindowRestorer.restoreWindow(
            withIdentifier: NSUserInterfaceItemIdentifier(window.identifier), state: state) { restored, _ in
                restored?.setFrame(window.frame, display: false)
            }
    }

    /// What the system keeps of a window between launches.
    struct ArchivedWindow {
        let identifier: String
        let state: Data
        let frame: NSRect
    }

    /// One pass of the main loop, what AppKit autoreleases in it let go as it ends.
    func step() {
        autoreleasepool {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            _ = HostBoundary.runJobs()
            guard let runtime else { return }
            runtime.runtime.pump.turn()
            if runtime.frameClock.held { runtime.displayFrameForTesting() }
            layOutWindows()
        }
    }

    func close() {
        runtime?.finish()
        runtime = nil
    }

    /// Lays each window out as the display cycle does: the windows stand off the screen, where none runs. A user
    /// sees a window laid out, and acts on it laid out.
    /// Design: docs/design/platforms/appkit/conformance.md#windows
    func layOutWindows() {
        for controller in runtime?.windowsForTesting ?? [] { controller.window?.layoutIfNeeded() }
    }

    func turn() {
        runtime?.runtime.pump.turn()
    }

    /// Every text field under `view`.
    static func fields(in view: NSView) -> [NSTextField] {
        view.subviews.flatMap { subview -> [NSTextField] in
            if let field = subview as? NSTextField { return [field] }
            return fields(in: subview)
        }
    }

    func frame() {
        runtime?.displayFrameForTesting()
        layOutWindows()
    }

    /// Where the element's view is drawn in its window, measured down from the window's top: AppKit's own conversion
    /// carries no layer transform, so its layer's bounds are carried through every layer above it.
    func drawnRect(of element: MountedElement) throws -> Rect {
        layOutWindows()
        guard let view = (element.native as? AppKitElement)?.view, let layer = view.layer else {
            throw DriverCannot("read where \(element.type.name) is drawn")
        }
        guard let window = view.window, let content = window.contentView else { throw NotPlaced(element) }
        // The layers take the views' frames as Core Animation commits: committed first, then read through them up
        // to the highest view that has one, then as AppKit converts that view to its window.
        window.displayIfNeeded()
        CATransaction.flush()
        var highest = view
        while let above = highest.superview, above.layer != nil { highest = above }
        guard let root = highest.layer else { throw NotPlaced(element) }
        // A layer counts up from its bottom where the view it backs counts down from its top.
        var inHighest = layer.convert(layer.bounds, to: root)
        if highest.isFlipped { inHighest.origin.y = highest.bounds.height - inHighest.maxY }
        let drawn = highest.convert(inHighest, to: nil)
        return Rect(x: drawn.minX, y: content.bounds.height - drawn.maxY, width: drawn.width, height: drawn.height)
    }

    /// Where the element's view stands in its window, as AppKit placed it - measured down from the window's top.
    func place(of element: MountedElement) throws -> Rect {
        layOutWindows()
        guard let view = (element.native as? AppKitElement)?.view else {
            throw DriverCannot("read where \(element.type.name) stands")
        }
        guard let content = view.window?.contentView else { throw NotPlaced(element) }
        let frame = view.convert(view.bounds, to: nil)
        return Rect(
            x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
    }

    /// The drag source of the first view within `element` that carries a part.
    private static func partCarrier(in element: MountedElement) -> AppKitDragSource? {
        if let source = (element.native as? AppKitElement)?.dragSource, source.carriesPart { return source }
        return element.children.lazy.compactMap { partCarrier(in: $0) }.first
    }

    /// Which bar shows the search `search`, read from what the toolkit holds: its field in a bar, or its magnifier.
    func bar(showing search: MountedElement) throws -> BarPlace? {
        guard let field = (search.native as? AppKitElement)?.view as? AppKitSearchFieldView else { return nil }
        // On a strip the field stands over it, hidden while its magnifier shows.
        if let strip = strip(holding: search), field.superview === strip {
            return search.enclosing(type: .toolbar) != nil ? .content : .foot
        }
        let items = runtime?.windowsForTesting.flatMap(\.toolbarForTesting.toolbar.items) ?? []
        let shown = items.contains { item in
            (item as? NSSearchToolbarItem)?.searchField === field || item.itemIdentifier == AppKitWindowToolbar.searchButton
        }
        return shown ? .top : nil
    }

    /// How the bar's search `element` stands: always collapsed while its bar shows its magnifier, else as its field.
    private func searchCollapses(_ element: MountedElement) throws -> SearchCollapse {
        guard let field = (element.native as? AppKitElement)?.view as? AppKitSearchFieldView else {
            throw DriverCannot(reading: ToolbarSearchFieldContract.collapses.token, of: element)
        }
        if let search = strip(holding: element)?.search, search.field === field {
            return search.standing == .folded ? .always : .automatic
        }
        let folded = runtime?.windowsForTesting.contains {
            $0.toolbarForTesting.toolbar.items.contains { $0.itemIdentifier == AppKitWindowToolbar.searchButton }
        }
        return folded == true ? .always : .automatic
    }

    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
        if property == ToolbarSearchFieldContract.collapses.token { return try searchCollapses(element).memberValue }
        layOutWindows()
        if element.type == .window { return try windowHolds(property, element) }
        if element.type == .sheet, property == .background { return try sheetGround(element) }
        if element.type == .popover, property == .isPresented {
            return ((element.native as? AppKitElement)?.shownPopover?.isShown ?? false).memberValue
        }
        if [.menuItem, .menuToggle, .menu, .menuHeading, .toolbarButton, .toolbarToggle, .toolbarLabel].contains(element.type) {
            return try itemHolds(property, element)
        }
        if element.type == .menuPicker { return try rowsHold(property, element) }
        if element.type == .mapMarker { return try markerHolds(property, element) }
        if property == ZStackContract.localDropRefused.token,
           let surface = (element.native as? AppKitElement)?.view as? AppKitZStackView {
            // What the surface answers the part its own view carries, as AppKit asks it while the drag moves.
            return surface.dropAnswer(for: Self.partCarrier(in: element)).isEmpty.memberValue
        }
        if element.type == .textSpan { return try spanHolds(property, on: element) }
        if property == .fill, let shape = (element.native as? AppKitElement)?.view as? AppKitShapeView {
            // A figure made of a blur or glass shows AppKit's own view of it; a painted one, what it draws.
            if let surface = shape.surface { return Self.material(surface)?.memberValue }
            let middle = Point(x: Double(shape.bounds.midX), y: Double(shape.bounds.midY))
            return try color(of: element, at: middle).map { Material.color($0).memberValue }
        }
        if property == PageElementContract.title.token, let tabs = element.parent, tabs.type == .tabView { return try tabTitle(of: element, in: tabs) }
        if let map = (element.native as? AppKitElement)?.view as? AppKitMapView, let held = mapHolds(property, map) {
            return held
        }
        if let web = (element.native as? AppKitElement)?.view as? WebKitView, let held = webHolds(property, web) {
            return held
        }
        if property == .longPressDuration, let hold = (element.native as? AppKitElement)?.longPressRecognizer {
            return .number(hold.minimumPressDuration * 1000)
        }
        if property == .language, let words = (element.native as? AppKitElement)?.view as? AppKitTextView {
            // The language a text says over its words for VoiceOver - none to say it over where it holds none.
            return words.language.map { LanguageTag($0).memberValue }
        }
        // A toolbar standing in content wears its ground itself: what its strip is painted with.
        if element.type == .toolbar, property == BarElementContract.barItemLook.token,
           let strip = (element.native as? AppKitElement)?.view as? AppKitBottomToolbar {
            strip.layoutSubtreeIfNeeded()
            if strip.subviews.contains(where: { $0 is NSGlassEffectView }) { return BarItemLook.glass.memberValue }
            if strip.subviews.contains(where: { $0 is NSBox }) { return BarItemLook.rounded.memberValue }
            return BarItemLook.plain.memberValue
        }
        if element.type == .toolbar, property == .barBackground,
           let strip = (element.native as? AppKitElement)?.view as? AppKitBottomToolbar {
            return StandIns.material(painted: strip.groundForTesting.brush)?.memberValue
        }
        if property == .barBackground { return try barHolds(element) }
        if property == .barForegroundColor { return try barWordsColor(element) }
        if property == .icon, let button = (element.native as? AppKitElement)?.view as? AppKitButtonView {
            return pictureName(button.image)
        }
        if property == .icon, let button = (element.native as? AppKitElement)?.view as? AppKitToggleButtonView {
            return pictureName(button.image)
        }
        // Whether a page shows its title: the window draws its name, which it keeps for the system either way.
        if property == .showsTitle, element.type == .page {
            return (try controller(of: element).window?.titleVisibility == .visible).memberValue
        }
        // Where the window stands a page's title, as drawn: its words' middle well before the window's is its start.
        if property == .titlePosition, element.type == .page {
            guard let window = try controller(of: element).window, let frame = window.contentView?.superview,
                  let words = Self.fields(in: frame).first(where: {
                      $0.stringValue == window.title && !$0.isHiddenOrHasHiddenAncestor
                  })
            else { return nil }
            let middle = words.convert(words.bounds, to: frame).midX
            return (middle < frame.bounds.midX - 24 ? TitlePosition.start : .automatic).memberValue
        }
        // Whether a page offers the way back: the window's toolbar holds its back item while the page shows.
        if property == .showsBackButton, element.type == .page {
            return (try controller(of: element).toolbarForTesting.itemForTesting(AppKitWindowToolbar.back) != nil).memberValue
        }
        // Whether a page offers the close button: the toolbar of the sheet its stack stands in holds it.
        if property == .showsCloseButton, element.type == .page {
            return (try sheet(of: element).toolbarForTesting.itemForTesting(AppKitWindowToolbar.close) != nil).memberValue
        }
        // What the host puts on the element's view is read there; what it puts on its control, on the control.
        let elementView = (element.native as? AppKitElement)?.view
        let view = elementView?.standingControl
        switch (property, view) {
        case (.layoutDirection, let view?):
            return (view.userInterfaceLayoutDirection == .rightToLeft ? LayoutDirection.rightToLeft : .leftToRight).memberValue
        case (.selectedItems, let items as AppKitItemsView): return .strings(items.selectedForTesting)
        case (.selectionMode, let items as AppKitItemsView): return items.modeForTesting.memberValue
        case (.isOn, let toggle as AppKitSwitchView): return (toggle.state == .on).memberValue
        case (.isOn, let check as AppKitCheckBoxView): return (check.state == .on).memberValue
        case (.isOn, let button as AppKitToggleButtonView): return (button.state == .on).memberValue
        case (ToggleContract.kind.token, is AppKitSwitchView): return ToggleForm.switch.kind.memberValue
        case (ToggleContract.kind.token, is AppKitCheckBoxView): return ToggleForm.checkbox.kind.memberValue
        case (ToggleContract.kind.token, is AppKitToggleButtonView): return ToggleForm.button.kind.memberValue
        // What the control is: a link is the button with no bezel that VoiceOver meets as a link.
        case (ButtonContract.kind.token, let button as AppKitButtonView):
            let link = !button.isBordered && button.cell?.accessibilityRole() == .link
            return (link ? ButtonKind.link : .button).memberValue
        case (.value, let slider as AppKitSliderView): return slider.doubleValue.memberValue
        case (RangeElementContract.minimum.token, let slider as AppKitSliderView): return slider.minValue.memberValue
        case (RangeElementContract.maximum.token, let slider as AppKitSliderView): return slider.maxValue.memberValue
        case (.value, let stepper as AppKitStepperView): return stepper.doubleValue.memberValue
        case (RangeElementContract.minimum.token, let stepper as AppKitStepperView): return stepper.minValue.memberValue
        case (RangeElementContract.maximum.token, let stepper as AppKitStepperView): return stepper.maxValue.memberValue
        case (.step, let stepper as AppKitStepperView): return stepper.increment.memberValue
        case (.progress, let bar as AppKitProgressBarView): return bar.doubleValue.memberValue
        case (SpinnerContract.isAnimating.token, let spinner as AppKitSpinnerView): return spinner.isSpinning.memberValue
        case (.text, let label as AppKitTextView): return label.stringValue.memberValue
        case (.text, let field as AppKitTextFieldView): return field.textField.stringValue.memberValue
        case (.text, let search as AppKitSearchFieldView): return search.stringValue.memberValue
        case (.text, let editor as AppKitTextEditorView): return editor.textView.string.memberValue
        case (.text, let button as AppKitButtonView): return button.title.memberValue
        case (.text, let check as AppKitCheckBoxView): return check.title.memberValue
        case (.text, let toggle as AppKitSwitchView): return toggle.caption.stringValue.memberValue
        case (.text, let button as AppKitToggleButtonView): return button.title.memberValue
        case (.selectedIndex, let picker as any AppKitChoosing):
            return picker.indexOfSelectedItem >= 0 ? picker.indexOfSelectedItem.memberValue : nil
        case (.options, let picker as any AppKitChoosing): return picker.itemTitles.memberValue
        case (.icons, let picker as any AppKitChoosing):
            return pictures(Self.faces(of: picker).map(\.picture))
        case (.iconSides, let picker as any AppKitChoosing):
            let asked = element.value(.iconSides).flatMap([IconSide].init(memberValue:)) ?? []
            if picker is AppKitPickerView, asked.contains(where: { !IconSide.standing($0).isBeside }) {
                throw DriverCannot("stand a picture over or under a field's words", because: "a pop-up button is one line tall")
            }
            return Self.faces(of: picker).map(\.side).memberValue
        case (.shows, let picker as any AppKitChoosing):
            let faces = Self.faces(of: picker)
            return TextAndIconReading.said(
                text: faces.contains { !$0.words.isEmpty }, icon: faces.contains { $0.picture != nil })
        case (.placeholder, let picker as AppKitPickerView): return picker.title.memberValue
        case (.tint, let picker as AppKitPickerView): return picker.contentTintForTesting.map { Self.color($0).memberValue }
        case (.tint, let check as AppKitCheckBoxView): return check.contentTintColor.map { Self.color($0).memberValue }
        case (.tint, let button as AppKitToggleButtonView): return button.tint.map { Self.color($0).memberValue }
        case (.tint, let slider as AppKitSliderView): return slider.trackFillColor.map { Self.color($0).memberValue }
        case (.date, let picker as AppKitDatePickerView): return picker.date.memberValue
        case (DatePickerContract.minimum.token, let picker as AppKitDatePickerView): return picker.earliestForTesting?.memberValue
        case (DatePickerContract.maximum.token, let picker as AppKitDatePickerView): return picker.latestForTesting?.memberValue
        case (.time, let picker as AppKitTimePickerView): return picker.time.memberValue
        case (.color, let picker as AppKitColorPickerView): return Self.color(picker.color).memberValue
        case (.choosesOpacity, let picker as AppKitColorPickerView): return picker.supportsAlpha.memberValue
        case (.selectedTab, let tabs as AppKitTabView): return tabs.selectedIndexForTesting.memberValue
        case (.showsSidebar, let split as AppKitSidebarView): return split.isEffectivelyPresentedForTesting.memberValue
        case (.showsSidebarToggle, let split as AppKitSidebarView):
            return (split.window?.toolbar?.items.contains { $0.itemIdentifier == .toggleSidebar } == true).memberValue
        case (.sidebarBackground, let split as AppKitSidebarView): return Self.ground(of: split)
        case (.sidebarOverlays, let split as AppKitSidebarView): return split.sidebarOverlaysForTesting.memberValue
        // Shown: in a window, and neither it nor any view it stands in hidden.
        case (.isVisible, _?):
            let view = elementView!
            return (view.window != nil && !view.isHiddenOrHasHiddenAncestor).memberValue
        case (.opacity, _?): return Double(elementView!.alphaValue).memberValue
        case (.isEnabled, let field as AppKitTextFieldView): return field.textField.isEnabled.memberValue
        case (.isReadOnly, let field as AppKitTextFieldView): return (!field.textField.isEditable).memberValue
        case (.isReadOnly, let search as AppKitSearchFieldView): return (!search.isEditable).memberValue
        case (.showsClearButton, let search as AppKitSearchFieldView):
            return ((search.cell as? NSSearchFieldCell)?.cancelButtonCell != nil).memberValue
        // A text view takes input while the user can edit or select it, and is read only while they can only select.
        case (.isEnabled, let editor as AppKitTextEditorView):
            return (editor.textView.isEditable || editor.textView.isSelectable).memberValue
        case (.isReadOnly, let editor as AppKitTextEditorView):
            return (!editor.textView.isEditable && editor.textView.isSelectable).memberValue
        // A switch stands beside its words: the switch itself takes the input.
        case (.isEnabled, let toggle as AppKitSwitchView): return toggle.control.isEnabled.memberValue
        case (.isEnabled, let control as NSControl): return control.isEnabled.memberValue
        case (.isEnabled, let picker as AppKitPickerView): return picker.isEnabled.memberValue
        // A view that is no control holds whether it answers as assistive technology meets it.
        case (.isEnabled, let view?): return view.isAccessibilityEnabled().memberValue
        case (_, _?):
            if let held = try Self.viewHolds(property, elementView!, element.native as? AppKitElement) { return held }
            throw DriverCannot(reading: property, of: element)
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// Tests/Resources/Images: the pictures the cases name.
    static let pictures = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()    // Conformance
        .deletingLastPathComponent()    // Tests
        .appendingPathComponent("Resources/Images")

    /// The folder the files a test opens and saves stand in, the process's own.
    static let files = FileManager.default.temporaryDirectory
        .appendingPathComponent("stateui-conformance-files-\(ProcessInfo.processInfo.processIdentifier)")

    /// Leaves the files folder empty, so no case reads a file another saved.
    private static func emptyFiles() {
        try? FileManager.default.removeItem(at: files)
        try? FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
    }
}
#endif
