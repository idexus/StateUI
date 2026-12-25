// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
import Glibc
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// The GTK host as the conformance suite drives it: each user's act through the signal or the call GTK's own input
/// takes, and each read from the widget itself.
/// Design: docs/design/host/conformance.md#the-driver
@MainActor
final class GTKDriver: HostDriver {
    let host = "GTK 4"
    let cannot: [String: String] = [:]
    let platformHasNone = GTKDriver.none()

    /// Whether a case waits, once its window is shown, until the desktop makes it active - at most
    /// `GTKDriver.activityBound` seconds: a family whose cases write the selection or the clipboard.
    /// Design: docs/design/platforms/gtk/conformance.md#a-cases-window-comes-active-late
    let awaitsActivity: Bool

    /// The longest a case waits for its window to come active.
    static let activityBound = 3.0

    init(awaitsActivity: Bool = false) {
        self.awaitsActivity = awaitsActivity
    }

    /// What GTK holds none of: what StateUI draws on GTK's snapshot, where StateUI's layout places the children,
    /// what StateUI measures, what the host cuts - each proven by its effect in another case - and a clock's format.
    private static func none() -> [String: String] {
        var none = [
            "stand a page under what stands over it":
                "a GNOME window keeps no area of its content clear: its header bar stands above the content, over none of it",
            "stand the window under a keyboard": "GNOME docks no keyboard over a desktop window",
            "read an accent of the application's":
                "this desktop lets the user choose the accent - GNOME 47 on - and the user's stands",
            "read submitLabel of TextField": "GTK gives an entry no word for the return key of a keyboard on the screen",
            "read submitLabel of SearchField": "GTK gives an entry no word for the return key of a keyboard on the screen",
            "read growsWithText of TextEditor":
                "an editor's growing is StateUI's measuring, which no property of GTK's holds; its frames prove it",
            "read maximumLength of TextEditor":
                "GTK's text view keeps no bound: the host cuts what is typed, and typing proves it",
            "read maximumLength of TextField":
                "GTK bounds code points, not characters, so the host cuts what is typed; typing proves it",
            "read maximumLength of SearchField":
                "GTK bounds code points, not characters, so the host cuts what is typed; typing proves it",
            "read format of TimePicker": "GTK's clock holds no format: it writes hours and minutes in the user's own clock",
        ]
        for field in ["TextField", "SearchField", "TextEditor"] {
            none["read what the platform fills in of \(field)"] =
                "GNOME keeps no saved names, passwords or codes to fill a field in from"
        }
        let shapes = ["Capsule", "Ellipse", "Line", "Path", "Polygon", "Polyline", "Rectangle"]
        let shapePaint = [
            "contentMode", "geometryTransform", "stroke", "lineWidth", "dashPhase", "dash",
            "lineCap", "lineJoin", "miterLimit",
        ]
        for shape in shapes {
            for member in shapePaint {
                none["read \(member) of \(shape)"] =
                    "StateUI draws a shape on GTK's snapshot, which holds none of its \(member); its drawing proves it"
            }
        }
        none["read background of Page"] =
            "StateUI draws a page's box on GTK's snapshot, which holds none of its background; its drawing proves it"
        none["read background of ItemsView"] =
            "StateUI draws a list's box on GTK's snapshot, which holds none of its background; its drawing proves it"
        for layout in ["Grid", "Stack", "ZStack", "ScrollView"] {
            for member in ["background", "stroke", "lineWidth", "shape"] {
                none["read \(member) of \(layout)"] =
                    "StateUI draws a layout's box on GTK's snapshot, which holds none of its \(member); its drawing proves it"
            }
        }
        for layout in ["Grid", "SplitView", "Stack", "ZStack", "ScrollView"] {
            none["read padding of \(layout)"] =
                "GTK's panel places its children where StateUI's layout says; their frames prove it"
        }
        for member in ["background", "stroke", "lineWidth", "shape"] {
            for region in ["Surface", "Spacer"] {
                none["read \(member) of \(region)"] =
                    "StateUI draws a \(region.lowercased())'s box on GTK's snapshot, which holds none of its \(member); its drawing proves it"
            }
        }
        none["read spacing of Stack"] = "GTK's panel places its children where StateUI's layout says; their frames prove it"
        return none
    }

    /// What the families ask of a driver that GTK's has no path for yet says so, and stands as a dot (`·`) in GTK's
    /// column with why, rather than failing.
    func reason(cannot ability: String) -> String? {
        cannot[ability] ?? "GTK's driver has no path for it yet"
    }

    /// What the driver reaches past GTK, through the host's own entry or record - ✓.
    func byHost(_ ability: String) -> String? {
        if Ability(ability).act == "pressKeys" { return "the shortcut controller's action run, no key event" }
        if Ability(ability).act == "tap", Ability(ability).element == "an item of ItemsView" {
            return "the list's gestures and the row's selection told as GTK's row runs them, no pointer"
        }
        if Ability(ability).element == "a private drag source", ["pressDown", "drag", "lift", "cancelPress"].contains(Ability(ability).act) {
            return "the drag source's and the drop target's signals told by the driver, no drag GTK began"
        }
        if Ability(ability).act == "sweep" { return "the hand handed to the host's entry with its speed, no event" }
        if Ability(ability).act == "notch" { return "a wheel's notches handed to the host's entry, no event" }
        if Ability(ability).readsATransform { return "the host's own transform: GTK reads back no part of one" }
        if ability.hasPrefix("read fill of ") { return "the brush the host draws the figure with: GTK reads back no drawing" }
        // A span's look is its run's Pango attributes, which GTK reads back.
        if !ability.hasSuffix(" of TextSpan"), let member = Self.recordedMembers.first(where: { ability.hasPrefix("read \($0) of ") }) {
            return "the class of the host's style sheet the widget wears: GTK reads back no \(member)"
        }
        return Self.byHostReasons[ability] ?? Self.byHostReasons[Ability(ability).act]
            ?? Self.backends.values.lazy.compactMap { $0.byHost[ability] }.first
    }

    /// The members read from the classes of the host's style sheet a widget wears.
    private static let recordedMembers = ["padding", "background", "stroke", "lineWidth", "shape", "placeholderColor"]

    /// How a bar's background is read: GTK reads back none, and a translucent one's pixels mix with what is under it.
    private static let headerClass = "the class of the host's style sheet the header wears: GTK reads back no background"

    private static let byHostReasons = [
        "read the edge under an inset": "the ground the host's layer draws: GTK's snapshot holds none of it",
        "read keyboardShortcut of ToolbarButton": "the host's own record: a header bar's button shows no shortcut",
        "close on Popover": "the popover popped down as a click beside it pops it down, no click sent",
        "read the ground of Sheet": "the class of the host's style sheet the dialog wears: GTK reads back no background",
        "read barBackground of NavigationStack": headerClass,
        "read barBackground of SidebarView": headerClass,
        "read barBackground of TabView": headerClass,
        "read barBackground of Toolbar":
            "the class of the host's style sheet the toolbar wears: GTK reads back no background",
        "read sidebarBackground of SidebarView":
            "the class of the host's style sheet the sidebar wears: GTK reads back no background",
        "read sidebarOverlayBackground of SidebarView":
            "the color the split keeps for its sidebar over the detail, which a wide window never shows",
        "read source of Image": "the file the host's own panel draws: GTK's snapshot holds no picture's name",
        "read icon of Button": "the file the host's own panel draws: GTK's snapshot holds no picture's name",
        "read contentMode of Image": "how the host's own panel fills its room: GTK's snapshot holds no aspect",
        "read contentMode of Button": "how the host's own panel fills its room: GTK's snapshot holds no aspect",
        "read tint of ProgressBar": "the tint the host gave the done part's node: GTK's style sheet tells no one",
        "read tint of Toggle(switch)": "the tint the host gave the track's node: GTK's style sheet tells no one",
        "read tint of Toggle(checkbox)": "the tint the host gave the box's node: GTK's style sheet tells no one",
        "read tint of Toggle(button)": "the tint the host gave the button's node: GTK's style sheet tells no one",
        "read tint of Slider": "the tint the host gave the track's node: GTK's style sheet tells no one",
        "read what the screen reader said": "the host's own list of what it asked GTK to announce",
        "read a file dialog": "the dialog the host holds, which a test never shows",
        "read what was launched": "the host's own record of what it handed the desktop, which a test holds back",
        "answerFiles": "the host's answer handed the driver's files, no dialog shown",
        "dragAndDrop": "the drag source's and the drop targets' signals told by the driver, no drag GTK began",
        "dropFiles": "the drop target's signal told the driver's files, no drag GTK began",
        "openLink": "the host's entry the application's open signal reaches, no file opened",
        "switchAway": "the notice GTK's window would give, told by the driver: a desktop moves no window a test shows",
        "switchBack": "the notice GTK's window would give, told by the driver: a desktop moves no window a test shows",
        "bringToFront": "the notice GTK's window would give, told by the driver: a desktop moves no window a test shows",
        "minimize": "the notice GTK's window would give, told by the driver: a desktop moves no window a test shows",
        "restore": "the notice GTK's window would give, told by the driver: a desktop moves no window a test shows",
        "read windowKind of Window": "the scenes the host keeps for the next start",
        "read windowValue of Window": "the scenes the host keeps for the next start",
        "pinch": "the fingers' place handed to the host's recognizer as GTK's zoom would: GTK takes no touch a driver puts down",
        "rotate": "the fingers' turn handed to the host's recognizer as GTK's rotate would: GTK takes no touch a driver puts down",
        "pickTime": "the clock set at once through the host's own, its minute's wheel telling it; a user moves each",
        "read minimum of DatePicker": "the range the host holds the day in: GtkCalendar holds none",
        "read maximum of DatePicker": "the range the host holds the day in: GtkCalendar holds none",
        "openMenu": "the view's popover popped up as its secondary click pops it up, no click sent",
    ]

    var runtime: GTKRuntime?

    /// The pointer's press the driver holds down.
    let pressed = GTKPress()

    /// The press the driver holds on a view that carries a value.
    var valuePress = ValuePress()

    /// The context menu the driver opened last, while its view holds it.
    weak var openedMenu: GTKContextMenu?

    /// The host's log, as the driver listens to it.
    let written = GTKLogLines()

    var register: HostRegister { GTKRealization.register.and(backendRecords) }

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        written.listen()
        GTKActToolkit.announcedForTesting = []
        beginCase()
        let runtime = GTKRuntime.running(clock: clock, reducesMotion: reducesMotion, page)
        self.runtime = runtime
        Self.holdFiles(of: runtime)
        awaitActivity()
        return runtime.runtime.tree
    }

    func step() {
        if let runtime { runtime.step() }
        else {
            GTKTestHost.pump(0.002)
            _ = HostBoundary.runJobs()
        }
        noteActivity()
    }

    func close() {
        sayActivity()
        runtime?.finish()
        runtime = nil
    }

    /// When the case's window was shown, and when the desktop first made it active: the shell activates a window
    /// on its own time, and a selection or a clipboard write made before then is lost.
    /// Design: docs/design/platforms/gtk/conformance.md#a-cases-window-comes-active-late
    private var shownAt: gint64 = 0
    private var activeAt: gint64?

    /// Says how the case before stood, and starts the clock of the next: a case ends where the next begins.
    func beginCase() {
        sayActivity()
        shownAt = g_get_monotonic_time()
        activeAt = nil
    }

    private func sayActivity() {
        guard runtime != nil, awaitsActivity else { return }
        noteActivity()
        HostLog(host: host).note(activityLine)
    }

    /// Notes the window's activity now, and - where the family asks for it - turns GLib's loop until the window is
    /// active, at most `activityBound` seconds.
    func awaitActivity() {
        noteActivity()
        guard awaitsActivity, activeAt == nil else { return }
        _ = GTKTestHost.pump(until: { noteActivity(); return activeAt != nil }, within: Self.activityBound)
    }

    private func noteActivity() {
        guard activeAt == nil, runtime?.windows.first?.window.isActive == true else { return }
        activeAt = g_get_monotonic_time()
    }

    private var activityLine: String {
        let now = g_get_monotonic_time()
        return activeAt.map { "driver: the case's window came active \(($0 - shownAt) / 1000) ms after it was shown" }
            ?? "driver: the case's window was not active in its \((now - shownAt) / 1000) ms"
    }

    func turn() {
        runtime?.runtime.pump.turn()
    }

    func frame() {
        runtime?.frame()
    }

    func perform(_ act: DriverAction, on element: MountedElement) throws {
        // A bar's item and a menu's entry take keys only as a shortcut; a toggle its own shortcut - any other key
        // is its view's, heard below.
        if case .pressKeys(let shortcut) = act,
           [.toolbarButton, .toolbarToggle, .menuItem, .menuToggle].contains(element.type)
               || (element.type == .toggle && element.keyboardShortcut == shortcut) {
            // The keys as the window hears them: its capturing controller, then its shortcuts' own.
            guard let window = runtime?.windows.first(where: { window in
                window.element.map { owner in element.enclosing(type: .window) === owner } == true
            }) else { throw DriverCannot(act, on: element) }
            if !window.keys.pressForTesting(shortcut) { _ = window.shortcuts.runForTesting(shortcut) }
            return
        }
        if case .pressKeys(let shortcut) = act,
           let window = runtime?.windows.first(where: { window in
               window.element.map { owner in element === owner || element.enclosing(type: .window) === owner } == true
           }),
           window.keys.pressForTesting(shortcut) {
            // A key a view takes, as the window's capturing controller hears it before any widget.
            return
        }
        if case .pressKeys(let shortcut) = act, let items = (element.native as? GTKElement)?.view as? GTKItemsView {
            // A key no view took goes on to the row holding the keyboard, which the list's controller hears first.
            _ = items.takes(shortcut)
            return
        }
        if case .pressKeys(let shortcut) = act {
            // The shortcut's own action, run as its controller runs it for the key; a key nothing takes goes on to
            // the widget, which the driver does not follow.
            guard let button = (element.native as? GTKElement)?.view as? GTKButtonView,
                  let held = button.shortcutForTesting,
                  GTKShortcuts.shortcut(keyval: held.keyval, modifiers: held.modifiers) == shortcut
            else { return }
            return button.runShortcutForTesting()
        }
        if case .dragAndDrop(let target, let across) = act { return try dragAndDrop(element, onto: target, across: across) }
        if case .dropFiles(let names) = act {
            guard let drop = (element.native as? GTKElement)?.view?.dragAndDrop, drop.offered.takesFiles else {
                throw DriverCannot(act, on: element)
            }
            for name in names { g_file_set_contents(Self.files + "/" + name, name, -1, nil) }
            return drop.heard?(.filesDropped(names.map { ChosenFile(address: Self.files + "/" + $0, name: $0) })) ?? ()
        }
        if case .answerFiles(let names) = act {
            guard let files = runtime?.fileToolkit, files.held != nil else { throw DriverCannot(act, on: element) }
            return files.chooseForTesting(names.map { Self.files + "/" + $0 })
        }
        if case .lockFiles(let names) = act {
            for name in names where chmod(Self.files + "/" + name, 0o444) != 0 { throw DriverCannot(act, on: element) }
            return
        }
        if act == .openMenu {
            guard let menu = (element.native as? GTKElement)?.view?.contextMenu else { throw DriverCannot(act, on: element) }
            gtk_popover_popup(menu.popover.of(GtkPopover.self))
            openedMenu = menu
            return
        }
        if act == .activate, [.toolbarButton, .toolbarToggle].contains(element.type) { return try chooseAction(element) }
        if act == .activate, [.menuItem, .menuToggle].contains(element.type) { return try chooseMenuItem(element) }
        if element.type == .menuPicker, case .choose(let place) = act { return try heldRow(place, of: element).choose() }
        if act == .close, element.type == .window { return try close(element) }
        if act == .close, element.type == .page {
            // The close button of the dialog the page's sheet is, as a click presses it: libadwaita closes the
            // dialog as its close button does, which tells the closing.
            let page = element.enclosing(type: .sheet)?.children.first
            guard (try? bars(of: element)).map({ adw_header_bar_get_show_end_title_buttons($0.header.opaque) }) == 1,
                  let shown = runtime?.windows.lazy.flatMap(\.sheets).first(where: { $0.element === page })
            else { throw DriverCannot(act, on: element) }
            _ = adw_dialog_close(shown.sheet.dialog)
            return
        }
        if act == .close, let popover = (element.native as? GTKElement)?.view as? GTKPopoverView {
            // As a click beside it: the popover popped down while it is wanted, which tells its closing.
            guard let shown = popover.popover else { throw DriverCannot(act, on: element) }
            return gtk_popover_popdown(shown.of(GtkPopover.self))
        }
        if case .openLink(let address) = act { return runtime?.openLinks([address]) ?? () }
        if case .answer = act, try windowAct(act, on: element) { return }
        if element.type == .window, try windowAct(act, on: element) { return }
        if try backendPerforms(act, on: element) { return }
        if act == .goBack {
            guard runtime?.goBack() == true else { throw DriverCannot(act, on: element) }
            return
        }
        let view = (element.native as? GTKElement)?.view
        if let picker = view as? GTKPopoverPickerView, perform(act, on: picker) { return }
        if let view, input(act, on: view, of: element) { return }
        if act == .activate, let items = element.enclosing(type: .itemsView), try activateItem(element, in: items) { return }
        if case .tap(let count) = act, let items = element.enclosing(type: .itemsView),
           try clickItem(element, in: items, count: count) { return }
        switch (act, view) {
        // GTK lets a click reach no button that cannot be chosen.
        case (.activate, let button as GTKButtonView): if gtk_widget_is_sensitive(button.widget) != 0 { button.click() }
        // What the dialog does as the user chooses: the button takes the color.
        case (.pickColor(let color), let picker as GTKColorPickerView):
            let held = color.memberValue.fractions ?? (0, 0, 0, 1)
            var native = GdkRGBA(red: Float(held.red), green: Float(held.green), blue: Float(held.blue), alpha: Float(held.alpha))
            gtk_color_dialog_button_set_rgba(picker.widget.opaque, &native)
        case (.toggle, let toggle as GTKSwitchView): toggle.toggle()
        case (.toggle, let check as GTKCheckBoxView): gtk_widget_activate(check.widget)
        case (.toggle, let button as GTKToggleButtonView): gtk_widget_activate(button.widget)
        case (.slide(let value), let slider as GTKSliderView): gtk_range_set_value(slider.widget.of(GtkRange.self), value)
        case (.step(let up), let stepper as GTKStepperView):
            gtk_spin_button_spin(stepper.widget.opaque, up ? GTK_SPIN_STEP_FORWARD : GTK_SPIN_STEP_BACKWARD, 0)
        case (.enterWords(let words), let stepper as GTKStepperView):
            gtk_editable_set_text(stepper.widget.opaque, words)
            gtk_spin_button_update(stepper.widget.opaque)
        case (.type(let words), let field as GTKTextFieldView):
            type(words, into: field, keys: gtk_editable_get_delegate(field.widget.opaque))
        case (.type(let words), let editor as GTKTextEditorView):
            type(words, into: editor, keys: OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque)))
        case (.edit(let command), let field as GTKTextFieldView):
            try edit(command, on: gtk_editable_get_delegate(field.widget.opaque), element)
        case (.edit(let command), let editor as GTKTextEditorView):
            try edit(command, on: OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque)), element)
        // A selection made as the keyboard and the pointer make it: the range put, which GTK tells of.
        case (.selectText(let selection), let field as GTKTextFieldView):
            field.select(start: selection.start, length: selection.count)
        case (.selectText(let selection), let editor as GTKTextEditorView):
            editor.select(start: selection.start, length: selection.count)
        case (.submit, let field as GTKTextFieldView): GTKTestHost.emit(field.widget.opaque, "activate")
        // The list's rows hold the keyboard: GTK's list puts it on the row it keeps the focus on.
        case (.focus, let items as GTKItemsView):
            guard let list = items.list else { throw DriverCannot(act, on: element) }
            gtk_widget_grab_focus(list)
        case (.focus, let view?): gtk_widget_grab_focus(view.widget)
        // Orca's press: the action a panel offers assistive technology.
        case (.accessibilityPress, let view?): gtk_widget_activate_action_variant(view.widget, GTKPanel.pressAction, nil)
        case (.choose(let place), let tabs as GTKTabView): try tabs.choose(place, on: element)
        case (.toggle, let split as GTKSidebarView): split.toggleAsUser()
        case (.choose(let place), let picker as any GTKChoosing): picker.choose(place)
        case (.scroll(let offset), let items as GTKItemsView):
            items.holders.userScrolled()
            try scroll(items, to: offset, on: element, act)
        case (.scroll(let offset), let scrollView as GTKScrollView): try scroll(scrollView, to: offset, on: element, act)
        case (.choose(let place), let items as GTKItemsView): try choose(place, in: items, on: element)
        default: throw DriverCannot(act, on: element)
        }
    }

    /// Which bar shows the search `search`, read from what the toolkit holds: the very bar its field stands in - a toolbar
    /// in content, a page's foot -, or its magnifier's.
    func bar(showing search: MountedElement) throws -> BarPlace? {
        guard let field = (search.native as? GTKElement)?.view?.widget else { return nil }
        let stands = { (bar: GTKBottomToolbar) in gtk_widget_is_ancestor(field, bar.widget) != 0 }
        if (runtime?.views(GTKToolbarView.self) ?? []).map(\.bar).contains(where: stands) { return .content }
        if pageBars().compactMap(\.bottomToolbar).contains(where: stands) { return .foot }
        return gtk_widget_get_ancestor(field, gtk_search_bar_get_type()) != nil ? .top : nil
    }

    /// How the bar's search `element` stands: always collapsed while its bar shows its magnifier - on a header bar the
    /// toggle its search bar is hidden behind - else as its field.
    private func searchCollapses(_ element: MountedElement) throws -> SearchCollapse {
        let field = (element.native as? GTKElement)?.view
        if let search = bottomToolbars().compactMap(\.search).first(where: { $0.field === field }) {
            return search.standing == .folded ? .always : .automatic
        }
        guard let bars = pageBars().first(where: { $0.chrome.search === field && field != nil }),
              let searching = bars.searchingForTesting
        else { throw DriverCannot(reading: ToolbarSearchFieldContract.collapses.token, of: element) }
        return gtk_search_bar_get_search_mode(searching.bar.opaque) == 0 ? .always : .automatic
    }

    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
        if property == ToolbarSearchFieldContract.collapses.token { return try searchCollapses(element).memberValue }
        if property == ZStackContract.localDropRefused.token, let surface = (element.native as? GTKElement)?.view {
            // What the surface answers a part of its own carried over it, as GTK asks it while the drag moves.
            return (surface.localDropAction(carrying: true) == GdkDragAction(rawValue: 0)).memberValue
        }
        if element.type == .toolbarLabel, let held = labelHolds(property, element) { return held }
        if [.toolbarButton, .toolbarToggle, .toolbarLabel].contains(element.type) { return try actionHolds(property, element) }
        if element.type == .toolbarGroup, property.memberName == "standsAlone" {
            // A lone item's own stands bare on the bar; a group its author declared, joined.
            guard let first = element.children.first, let button = try actionButton(of: first),
                  let box = gtk_widget_get_parent(button.widget)
            else { throw DriverCannot(reading: property, of: element) }
            return (gtk_widget_has_css_class(box, "linked") == 0).memberValue
        }
        if element.type == .window { return try windowHolds(property, element) }
        if element.type == .sheet, property == .background {
            let page = element.children.first
            guard let sheet = runtime?.windows.lazy.flatMap(\.sheets).first(where: { $0.element === page })
            else { throw DriverCannot(reading: property, of: element) }
            return Self.sheetGround(of: sheet.sheet.dialog.of(GtkWidget.self)).map { StandIns.material(painted: $0).memberValue }
        }
        if [.menuItem, .menuToggle].contains(element.type) { return try menuItemHolds(property, element) }
        if element.type == .menuPicker { return try rowsHold(property, element) }
        if element.type == .menuHeading { return try headingHolds(property, element) }
        if [.barBackground, .barForegroundColor].contains(property) {
            return try barHolds(property, element)
        }
        if let value = backendHolds(property, on: element) { return value }
        let view = (element.native as? GTKElement)?.view
        if let picker = view as? GTKPopoverPickerView, let value = held(property, on: picker) { return value }
        if property == .longPressDuration, let time = view?.listening?.longPressTime { return .number(time) }
        if let value = try recorded(property, on: element, view: view) { return value }
        if let value = reads(property, on: element, view: view) { return value }
        switch (property, view) {
        case (.fill, let shape as GTKShapeView):
            // The brush the figure is drawn with - GTK blurs nothing, so a blur's stand-in is that brush.
            return shape.fillForTesting.firstColor.map { rgba in
                let channel = { (value: Double) in Int((value * 255).rounded()) }
                let drawn = Color(
                    red: channel(Double(rgba.red)), green: channel(Double(rgba.green)), blue: channel(Double(rgba.blue)),
                    opacity: Double(rgba.alpha))
                return StandIns.material(painted: drawn).memberValue
            }
        case (.isOn, let toggle as GTKToggleView): return toggle.isOn.memberValue
        case (.shows, let toggle as GTKSwitchView):
            return TextAndIconReading.said(text: gtk_widget_get_visible(toggle.caption) != 0, icon: false)
        case (.shows, let check as GTKCheckBoxView): return TextAndIconReading.said(text: !check.text.isEmpty, icon: false)
        case (ToggleContract.kind.token, is GTKSwitchView): return ToggleForm.switch.kind.memberValue
        case (ToggleContract.kind.token, is GTKCheckBoxView): return ToggleForm.checkbox.kind.memberValue
        case (ToggleContract.kind.token, is GTKToggleButtonView): return ToggleForm.button.kind.memberValue
        // What the control is: GTK's link button, or any other button.
        case (ButtonContract.kind.token, let button as GTKButtonView):
            let link = ([button.widget] + GTKTestHost.descendants(of: button.widget))
                .contains { GTKTestHost.holds($0, gtk_link_button_get_type()) }
            return (link ? ButtonKind.link : .button).memberValue
        case (.shows, let button as GTKToggleButtonView):
            let shown = [button.widget] + GTKTestHost.descendants(of: button.widget)
            return TextAndIconReading.said(
                text: !button.text.isEmpty, icon: shown.contains { GTKTestHost.holds($0, gtk_image_get_type()) })
        // A toggle's button shows the picture of the state it stands in: its off picture only while off.
        case (.icon, let button as GTKToggleButtonView), (.offIcon, let button as GTKToggleButtonView):
            if property == .offIcon, button.isOn { throw DriverCannot("read the off picture while it stands on") }
            // The file its image shows, standing for the name the tree gave where it is one of that name's files.
            guard let shown = Self.shownFile(under: button.widget) else { return nil }
            let names = [element.value(.icon), element.value(.offIcon)].compactMap { $0?.string }
            return .string(names.first { PictureArithmetic.files(for: $0).contains(shown) } ?? shown)
        case (.color, let picker as GTKColorPickerView):
            let held = picker.rgba
            return Color(fractions: (Double(held.red), Double(held.green), Double(held.blue), Double(held.alpha))).memberValue
        case (.choosesOpacity, let picker as GTKColorPickerView): return picker.choosesOpacity.memberValue
        case (.isPresented, let popover as GTKPopoverView): return popover.popoverShows.memberValue
        case (.value, let slider as GTKSliderView): return slider.value.memberValue
        case (RangeElementContract.minimum.token, let slider as GTKSliderView):
            return gtk_adjustment_get_lower(gtk_range_get_adjustment(slider.widget.of(GtkRange.self))).memberValue
        case (RangeElementContract.maximum.token, let slider as GTKSliderView):
            return gtk_adjustment_get_upper(gtk_range_get_adjustment(slider.widget.of(GtkRange.self))).memberValue
        case (.value, let stepper as GTKStepperView): return stepper.value.memberValue
        case (.progress, let bar as GTKProgressBarView): return bar.progress.memberValue
        case (SpinnerContract.isAnimating.token, let spinner as GTKSpinnerView): return spinner.isAnimating.memberValue
        case (.text, let label as GTKTextualView): return label.text.memberValue
        case (.text, let field as GTKTextFieldView): return field.text.memberValue
        case (.text, let editor as GTKTextEditorView): return editor.text.memberValue
        case (.text, let button as GTKButtonView): return button.text.memberValue
        case (.showsMenuArrow, let button as GTKButtonView): return button.showsArrow.memberValue
        case (.shows, let button as GTKButtonView):
            // Its picture is a panel StateUI draws: shown where GTK holds it in the button, visible.
            let pictured = button.picture.map {
                gtk_widget_is_ancestor($0.widget, button.widget) != 0 && gtk_widget_get_visible($0.widget) != 0
            } ?? false
            return TextAndIconReading.said(text: button.captionLabel != nil, icon: pictured)
        case (.icon, let button as GTKButtonView), (ImageContract.source.token, let button as GTKButtonView):
            return button.picture.flatMap { $0.found ? $0.picture?.value : nil }
        case (.iconSide, let button as GTKButtonView): return Self.side(in: button)?.memberValue
        case (.iconSpacing, let button as GTKButtonView):
            return button.pictureAndCaption.map { Double(gtk_box_get_spacing($0.of(GtkBox.self))).memberValue }
        case (.iconSize, let button as GTKButtonView):
            // The picture as GTK lays it out: its side, the larger.
            return button.picture.map {
                Double(max(gtk_widget_get_width($0.widget), gtk_widget_get_height($0.widget))).memberValue
            }
        // A toggle's button's picture as GTK holds it: beside its words in a box of their own, or alone.
        case (.iconSide, let button as GTKToggleButtonView):
            guard let box = button.pictureAndWords, let picture = button.pictureWidget else { return nil }
            let first = gtk_widget_get_first_child(box) == picture
            return (gtk_orientable_get_orientation(box.opaque) == GTK_ORIENTATION_HORIZONTAL
                ? (first ? IconSide.start : .end) : (first ? .top : .bottom)).memberValue
        case (.iconSpacing, let button as GTKToggleButtonView):
            return button.pictureAndWords.map { Double(gtk_box_get_spacing($0.of(GtkBox.self))).memberValue }
        case (.iconSize, let button as GTKToggleButtonView):
            return button.pictureWidget.map { Double(max(gtk_widget_get_width($0), gtk_widget_get_height($0))).memberValue }
        case (.lineBreak, let button as GTKButtonView): return button.captionLabel.map { Self.lineBreak(of: $0).memberValue }
        case (.contentMode, let button as GTKButtonView): return button.picture?.aspect.memberValue
        case (.tint, let spinner as GTKSpinnerView): return Self.color(of: spinner.widget).memberValue
        case (.tint, let view?): return view.tint.map { Self.color($0).memberValue }
        case (ImageContract.source.token, let image as GTKImageView): return image.found ? image.picture?.value : nil
        case (.contentMode, let image as GTKImageView): return image.aspect.memberValue
        case (.text, let check as GTKCheckBoxView): return check.text.memberValue
        case (.text, let button as GTKToggleButtonView): return button.text.memberValue
        case (.text, let toggle as GTKSwitchView): return toggle.text.memberValue
        case (.showsSidebar, let split as GTKSidebarView): return split.showsSidebar.memberValue
        // The toggle at the start of the bar over a detail standing in no stack of its own.
        case (.showsSidebarToggle, let split as GTKSidebarView): return (split.detailBars?.sidebarToggle != nil).memberValue
        case (.sidebarOverlays, let split as GTKSidebarView): return split.isCollapsed.memberValue
        case (.sidebarBackground, let split as GTKSidebarView), (.sidebarOverlayBackground, let split as GTKSidebarView):
            // The sidebar's class in the place it stands; the other place's color as the split keeps it.
            guard split.isCollapsed == (property == .sidebarOverlayBackground) else {
                return (property == .sidebarOverlayBackground ? split.grounds.over : split.grounds.beside)
                    .map { Material.color(Self.color($0)).memberValue }
            }
            return split.sidebarWidgetForTesting.flatMap(Self.fill).map { Material.color($0).memberValue }
        case (.selectedIndex, let picker as any GTKChoosing): return picker.selectedIndex.map(\.memberValue)
        case (.options, let picker as any GTKChoosing): return picker.options.memberValue
        case (.icons, let picker as any GTKChoosing):
            return ShownPictures.named(Self.faces(of: picker).map(\.picture), as: element.value(property))
        case (.iconSides, let picker as any GTKChoosing): return Self.faces(of: picker).map(\.side).memberValue
        case (.shows, let picker as any GTKChoosing):
            let faces = Self.faces(of: picker)
            return TextAndIconReading.said(
                text: faces.contains { !$0.words.isEmpty }, icon: faces.contains { $0.picture != nil })
        case (.selectionMode, let items as GTKItemsView): return items.selectionMode.map { $0.memberValue }
        case (.selectedItems, let items as GTKItemsView): return items.selectedIdentities.memberValue
        // Shown in its window: GTK maps a widget only while it and everything around it show there.
        case (.isVisible, let view?): return (gtk_widget_get_mapped(view.widget) != 0).memberValue
        case (.opacity, let view?): return gtk_widget_get_opacity(view.widget).memberValue
        case (.isEnabled, let view?): return (gtk_widget_get_sensitive(view.widget) != 0).memberValue
        case (.layoutDirection, let view?):
            return (gtk_widget_get_direction(view.widget) == GTK_TEXT_DIR_RTL ? LayoutDirection.rightToLeft : .leftToRight).memberValue
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// The color GTK draws `widget`'s words and marks in.
    static func color(of widget: GTKWidget) -> Color {
        var color = GdkRGBA()
        gtk_widget_get_color(widget, &color)
        return Self.color(color)
    }

    /// `rgba` as the tree writes a color.
    static func color(_ rgba: GdkRGBA) -> Color {
        let channel = { (value: Float) in Int((value * 255).rounded()) }
        return Color(red: channel(rgba.red), green: channel(rgba.green), blue: channel(rgba.blue), opacity: Double(channel(rgba.alpha)) / 255)
    }

    /// Where a button's picture stands by its words: across or down the box, first or last.
    private static func side(in button: GTKButtonView) -> IconSide? {
        guard let box = button.pictureAndCaption, let picture = button.picture else { return nil }
        let first = gtk_widget_get_first_child(box) == picture.widget
        return gtk_orientable_get_orientation(box.opaque) == GTK_ORIENTATION_HORIZONTAL
            ? (first ? .start : .end) : (first ? .top : .bottom)
    }

    /// How a text's words break, as it wraps them or cuts them.
    static func lineBreak(of label: OpaquePointer) -> LineBreak {
        if gtk_label_get_wrap(label) != 0 {
            return gtk_label_get_wrap_mode(label) == PANGO_WRAP_CHAR ? .characterWrap : .wordWrap
        }
        return switch gtk_label_get_ellipsize(label) {
        case PANGO_ELLIPSIZE_START: .headTruncation
        case PANGO_ELLIPSIZE_MIDDLE: .middleTruncation
        case PANGO_ELLIPSIZE_END: .tailTruncation
        default: .noWrap
        }
    }

    /// Whether a press at `point` reaches `element`: what GTK picks there in the window - through everything laid
    /// over it - is its view or stands in it.
    func reaches(_ element: MountedElement, at point: Point) throws -> Bool {
        guard let native = element.native as? GTKElement, let view = native.view else {
            throw DriverCannot("read what reaches \(element.type.name)")
        }
        // A widget standing in no window reaches nothing.
        guard let root = gtk_widget_get_root(view.widget) else { return false }
        runtime?.layOut()
        let window = UnsafeMutableRawPointer(root).assumingMemoryBound(to: GtkWidget.self)
        // The point is of the element's laid-out rectangle, no transform in it.
        guard let corner = native.windowCorner,
              let picked = gtk_widget_pick(window, corner.x + point.x, corner.y + point.y, GTK_PICK_DEFAULT)
        else { return false }
        return picked == view.widget || gtk_widget_is_ancestor(picked, view.widget) != 0
    }

    /// The ground the inset's layer draws under its children.
    func showsEdge(under view: MountedElement) throws -> Bool {
        guard let layer = (view.parent?.native as? GTKElement)?.view as? GTKZStackView else {
            throw DriverCannot("read the edge under an inset")
        }
        return layer.insetGround != nil
    }

    /// The layout's children by where each one's widget stands among its widget's children - GTK snapshots them in
    /// that order - the last drawn last.
    func drawingOrder(of layout: MountedElement) throws -> [MountedElement] {
        let cannot = DriverCannot("read the drawing order of \(layout.type.name)")
        guard let view = (layout.native as? GTKElement)?.view else { throw cannot }
        let parent = ((view as? GTKSplitView)?.panes ?? view).widget
        var drawn: [UnsafeMutablePointer<GtkWidget>] = []
        var child = gtk_widget_get_first_child(parent)
        while let each = child {
            drawn.append(each)
            child = gtk_widget_get_next_sibling(each)
        }
        return try layout.presentedChildren.map { child in
            guard let widget = (child.native as? GTKElement)?.view?.widget,
                  let place = drawn.firstIndex(where: { $0 == widget || gtk_widget_is_ancestor(widget, $0) != 0 })
            else { throw cannot }
            return (child, place)
        }
        .sorted { $0.1 < $1.1 }.map(\.0)
    }

    /// Chooses the item at `place` as the user's click does, through the list's own `list.select-item`: alone where
    /// one may be selected, beside those selected - as a Ctrl click - where many may.
    private func choose(_ place: Int, in items: GTKItemsView, on element: MountedElement) throws {
        guard let list = items.list, let mode = items.selectionMode, mode != .none else {
            throw DriverCannot(.choose(place), on: element)
        }
        var parts = [g_variant_new_uint32(guint32(place)), g_variant_new_boolean(mode == .multiple ? 1 : 0),
                     g_variant_new_boolean(0)]
        _ = gtk_widget_activate_action_variant(list, "list.select-item", g_variant_new_tuple(&parts, 3))
    }

    /// Moves the scrolled window in `view` to `offset`, as a wheel does: through its adjustments, which hold it
    /// within what it shows - laid out first, as a frame lays out what the user sees before they scroll it.
    private func scroll(_ view: GTKView, to offset: Point, on element: MountedElement, _ act: DriverAction) throws {
        runtime?.layOut()
        var child = gtk_widget_get_first_child(view.widget)
        while let each = child, g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_scrolled_window_get_type()) == 0 {
            child = gtk_widget_get_first_child(each)
        }
        guard let scrolled = child?.opaque else { throw DriverCannot(act, on: element) }
        gtk_adjustment_set_value(gtk_scrolled_window_get_hadjustment(scrolled), offset.x)
        gtk_adjustment_set_value(gtk_scrolled_window_get_vadjustment(scrolled), offset.y)
    }

    /// Types `words` into `input` as the keyboard leaves them - what does not lead to them chosen and deleted, the
    /// rest typed after what does - through the key bindings' signals of `keys`, which a read-only field refuses.
    private func type(_ words: String, into input: any GTKTextInputView, keys: OpaquePointer) {
        let kept = words.hasPrefix(input.text) ? input.text : ""
        if kept.isEmpty && !input.text.isEmpty {
            input.select(start: 0, length: input.text.unicodeScalars.count)
            GTKTestHost.emit(keys, "delete-from-cursor", [Double(GTK_DELETE_CHARS.rawValue), 1])
        } else {
            input.select(start: kept.unicodeScalars.count, length: 0)
        }
        GTKTestHost.emit(keys, "insert-at-cursor", words: String(words.dropFirst(kept.count)))
    }

    /// An Edit menu's undo or redo on the text widget a field types into: the action the host's Edit menu takes
    /// (`GTKEditCommands`). Its other entries touch the clipboard, which a run leaves be.
    private func edit(_ command: EditCommand, on keys: OpaquePointer?, _ element: MountedElement) throws {
        guard command == .undo || command == .redo, let keys else { throw DriverCannot(.edit(command), on: element) }
        let widget = UnsafeMutablePointer<GtkWidget>(keys)
        _ = gtk_widget_activate_action_variant(widget, GTKEditCommands.action(command), nil)
    }
}

extension GTKItemsView {
    /// How many items GTK's selection model lets the user select, by its kind; nil before there is a list.
    var selectionMode: SelectionMode? {
        guard let selection else { return nil }
        let held = UnsafeMutablePointer<GTypeInstance>(selection)
        if g_type_check_instance_is_a(held, gtk_single_selection_get_type()) != 0 { return .single }
        if g_type_check_instance_is_a(held, gtk_multi_selection_get_type()) != 0 { return .multiple }
        return SelectionMode.none
    }

    /// The identities GTK's selection model holds selected, in the order the list shows them.
    var selectedIdentities: [String] {
        guard let selection else { return [] }
        let count = g_list_model_get_n_items(selection)
        return (0..<count).filter { gtk_selection_model_is_selected(selection, $0) != 0 }.map { identity(at: $0) }
    }
}

extension GTKDriver {

    /// `element` dragged onto the view of id `target` - across the one of id `across` first - as GTK's controllers
    /// tell it: the drag begins, comes over the view crossed and leaves it, comes over the target and drops there,
    /// and ends.
    func dragAndDrop(_ element: MountedElement, onto target: String, across: String?) throws {
        let act = DriverAction.dragAndDrop(onto: target, across: across)
        func taking(_ id: String) throws -> GTKDragAndDrop {
            let found = runtime?.runtime.tree.root?.first(id: .named(id))?.native as? GTKElement
            guard let drop = found?.view?.dragAndDrop, drop.offered.takesWords else { throw DriverCannot(act, on: element) }
            return drop
        }
        guard let source = (element.native as? GTKElement)?.view?.dragAndDrop, let words = source.offered.words else {
            throw DriverCannot(act, on: element)
        }
        source.heard?(.dragStarted)
        if let across {
            let crossed = try taking(across)
            crossed.heard?(.dragOver)
            crossed.heard?(.dragLeft)
        }
        let landing = try taking(target)
        landing.heard?(.dragOver)
        landing.heard?(.textDropped(words))
        source.heard?(.dragEnded)
    }
}
