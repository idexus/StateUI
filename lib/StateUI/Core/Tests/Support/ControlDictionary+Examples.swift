// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The example opening each contract's page, under its description: one per element and per tier.
    /// Design: docs/design/contracts/dictionary.md#examples
    static let examples: [(contract: any Contract.Type, code: String)] = [
        // MARK: - Elements

        (SpinnerContract.self, #"""
            @State var loading = true

            Spinner(loading)
                .tint(.firebrick)
            """#),

        (AnchorContract.self, #"""
            @State var name = ""
            @State var editing = false

            ViewScope {
                if name.isEmpty {
                    Button("Add name") { editing = true }
                } else {
                    Button("Edit \(name)") { editing = true }
                }
            }
            .sheet(isPresented: $editing) {
                VStack {
                    TextField($name)
                    Button("Done") { editing = false }
                }
            }
            """#),

        (ApplicationContract.self, #"""
            struct NotesApp: Application {
                var body: some Scene { WindowGroup { NotesPage() } }
            }

            struct NotesPage: View {
                @Environment(\.window) private var window

                var body: some View {
                    Button("About", policy: .ignoreWhileRunning) { try await window.alert("Notes", message: "Version 1.0") }
                }
            }
            """#),

        (ButtonContract.self, #"""
            @State var count = 0

            Button("Pressed \(count) times") { count += 1 }
            """#),

        (CanvasContract.self, #"""
            @State var dot = Point(x: 40, y: 40)

            Canvas {
                Draw.fillColor(.cornflowerBlue)
                Draw.fillEllipse(x: dot.x - 8, y: dot.y - 8, width: 16, height: 16)
            }
            .height(120)
            .onPointerPressed { point in dot = point }
            """#),

        (ToggleContract.self, #"""
            @State var wifi = true
            @State var agreed = false

            Toggle("Wi-Fi", isOn: $wifi)
            Toggle("I agree to the terms", isOn: $agreed)
                .kind(.checkbox)
            """#),


        (ButtonMenuContract.self, #"""
            @State var sent = ""

            Menu("Share") {
                Button("Mail") { sent = "mail" }
                Button("Message") { sent = "message" }
            }
            """#),

        (PopoverContract.self, #"""
            @State var filtering = false

            Button("Filters") { filtering = true }
                .popover(isPresented: $filtering) {
                    Text("Unread only").padding(12)
                }
            """#),

        (ContextMenuContract.self, #"""
            @State var title = "Groceries"

            Text(title)
                .contextMenu {
                    Button("Rename") { title = "Shopping" }
                    Button("Clear") { title = "" }
                        .role(.destructive)
                }
            """#),

        (DatePickerContract.self, #"""
            @State var birthday = LocalDate(year: 1990, month: 6, day: 1)

            DatePicker($birthday)
                .minimum(LocalDate(year: 1900, month: 1, day: 1))
                .maximum(LocalDate(year: 2026, month: 12, day: 31))
            """#),

        (EllipseContract.self, #"""
            Ellipse()
                .fill(.tomato)
                .width(48)
                .height(48)
            """#),

        (CapsuleContract.self, #"""
            Capsule()
                .fill(.teal)
                .width(120)
                .height(32)
            """#),

        (GridContract.self, #"""
            @State var name = ""
            @State var saved = ""

            Grid {
                Text("Name")
                TextField($name)
                    .gridColumn(1)
                Button("Save") { saved = name }
                    .gridRow(1)
                    .gridColumnSpan(2)
            }
            .rows(.automatic, .automatic)
            .columns(.automatic, .fill)
            .columnSpacing(12)
            """#),

        (SplitViewContract.self, #"""
            SplitView(.horizontal) {
                Text("Source").splitLength(.proportional(2))
                Text("Preview")
            }
            .dividerThickness(8)
            """#),

        (SplitDividerContract.self, #"""
            SplitView(.vertical) {
                Text("Preview")
                Text("Output")
            }
            .dividerThickness(8)
            .divider { divider in
                let resting: Color = divider.isHovered ? .lightGray : .gray
                Capsule()
                    .fill(divider.isResizing ? Color(hex: 0x90EE90) : resting)
                    .width(24).height(3)
            }
            """#),

        (StackContract.self, #"""
            @State var vertical = false
            @State var name = ""
            @State var savedName = ""

            // VStack is short for Stack(.vertical).
            VStack {
                Toggle("Label above field", isOn: $vertical)

                Stack(vertical ? .vertical : .horizontal) {
                    Text("Name")
                    TextField($name).placeholder("Full name")
                }
                .spacing(8)

                // HStack is short for Stack(.horizontal).
                HStack {
                    Button("Save") { savedName = name }
                    Button("Revert") { name = savedName }
                }
                .spacing(8)
            }
            .spacing(12)
            """#),

        (ImageContract.self, #"""
            Image("avatar.png")
                .contentMode(.fill)
                .width(64)
                .height(64)
            """#),

        (ItemsViewContract.self, #"""
            @State var selected: String? = nil

            ItemsView(["Apple", "Banana", "Cherry"]) { fruit in
                Text(fruit).padding(horizontal: 14, vertical: 10)
            }
            .selection($selected)
            .onItemActivated { fruit in selected = fruit }
            """#),

        (TextContract.self, #"""
            Text("A description long enough to wrap onto a second line, and stop there.")
                .maximumLines(2)
                .lineBreak(.wordWrap)
                .textAlignment(vertical: .center)
                .height(80)
            """#),

        (LineContract.self, #"""
            Line(from: Point(x: 0, y: 0), to: Point(x: 240, y: 0))
                .stroke(.lightGray)
                .lineWidth(1)
            """#),

        (MapContract.self, #"""
            @State var tapped = "nowhere yet"

            Map(region: MapRegion(center: MapLocation(latitude: 52.2297, longitude: 21.0122), radiusMeters: 3000))
                .imagery(.hybrid)
                .onLocationClicked { place in tapped = "\(place.latitude), \(place.longitude)" }
            """#),

        (MenuContract.self, #"""
            @State var order = "Name"

            Text("Sorted by \(order)")
                .menuBar {
                    Menu("View") {
                        Menu("Sort by") {
                            Button("Name") { order = "Name" }
                            Button("Date") { order = "Date" }
                        }
                    }
                }
            """#),

        (MenuBarContract.self, #"""
            @State var saved = false

            Text(saved ? "Saved" : "Not saved")
                .menuBar {
                    Menu("File") {
                        Button("Save") { saved = true }
                    }
                    .joins(.file)
                }
            """#),

        (MenuItemContract.self, #"""
            @State var archived = false

            Text("Report.pdf")
                .contextMenu {
                    Button {
                        archived.toggle()
                    } label: {
                        Label(archived ? "Unarchive" : "Archive", icon: "archive.png")
                    }
                }
            """#),

        (ToolbarToggleContract.self, #"""
            @State var showsInspector = false

            Text("Draft")
                .toolbar {
                    Toggle(isOn: $showsInspector) {
                        Label("Inspector", icon: showsInspector ? "sidebar_filled.png" : "sidebar.png")
                    }
                }
            """#),

        (ToolbarSearchFieldContract.self, #"""
            @State var query = ""

            Text("Results for \(query)")
                .toolbar {
                    SearchField($query).placeholder("Search notes")
                }
            """#),

        (ToolbarLabelContract.self, #"""
            @State var unread = 3

            Text("Inbox")
                .toolbar(.bottom) {
                    Label("\(unread) unread", icon: "envelope.png")
                }
            """#),

        (MenuHeadingContract.self, #"""
            @State var size = "M"
            @State var count = 1

            Text("Shirts: \(count), size \(size)")
                .contextMenu {
                    Button("One more") { count += 1 }
                    Text("Size")
                    Picker(["S", "M", "L"], selection: $size)
                }
            """#),

        (MenuPickerContract.self, #"""
            @State var size = "M"

            Text("Draft")
                .contextMenu {
                    Picker(["S", "M", "L"], selection: $size)
                }
            """#),

        (MenuToggleContract.self, #"""
            @State var showsRuler = false

            Text("Draft")
                .contextMenu {
                    Toggle("Show Ruler", isOn: $showsRuler)
                        .keyboardShortcut("r")
                }
            """#),

        (SeparatorContract.self, #"""
            VStack {
                Text("Inbox")
                Separator()
                Text("Archive")
            }
            """#),

        (ToolbarSpacerContract.self, #"""
            @State var page = 1

            Text("Page \(page)")
                .toolbar(.bottom) {
                    Button("Back") { page -= 1 }
                    Spacer()
                    Button("Next") { page += 1 }
                }
            """#),

        (MenuSeparatorContract.self, #"""
            @State var chosen = ""

            Text("Report.pdf")
                .contextMenu {
                    Button("Open") { chosen = "open" }
                    Button("Rename") { chosen = "rename" }
                    Separator()
                    Button("Delete") { chosen = "delete" }.role(.destructive)
                }
            """#),

        (SheetContract.self, #"""
            @State var editing = false

            Button("Edit") { editing = true }
                .sheet(isPresented: $editing) {
                    Button("Done") { editing = false }
                }
            """#),

        (NavigationStackContract.self, #"""
            struct MainPage: View {
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        Button("Open note 1") { path.append(1) }
                    } destination: { note in
                        Text("Note \(note)")
                    }
                }
            }
            """#),

        (OverlayContract.self, #"""
            @State var offline = true

            Toggle($offline)
                .overlays {
                    if offline {
                        Text("Working offline")
                            .alignment(horizontal: .center, vertical: .top)
                    }
                }
            """#),

        (PageContract.self, #"""
            struct NotePage: View {
                var body: some View {
                    Text("Nothing written yet.")
                        .pageTitle("Note")
                        .showsBackButton(true)
                }
            }
            """#),

        (PathContract.self, #"""
            let triangle = PathGeometry(from: Point(x: 0, y: 40)) { path in
                path.line(to: Point(x: 20, y: 0))
                path.line(to: Point(x: 40, y: 40))
                path.close()
            }
            Path(triangle)
                .fill(.gold)
                .contentMode(.fit)
            """#),

        (PickerContract.self, #"""
            @State var size: String? = "Medium"

            Picker(["Small", "Medium", "Large"], selection: $size)
                .placeholder("Size")
                .kind(.segmented)
            """#),

        (MapMarkerContract.self, #"""
            @State var selected = ""

            Map(region: MapRegion(center: MapLocation(latitude: 52.2479, longitude: 21.0155), radiusMeters: 1500))
                .markers {
                    MapMarker("Royal Castle", at: MapLocation(latitude: 52.2479, longitude: 21.0155))
                        .subtitle("Plac Zamkowy 4")
                        .onSelected { selected = "castle" }
                }
            """#),

        (PolygonContract.self, #"""
            Polygon([Point(x: 20, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40)])
                .fill(.steelBlue)
            """#),

        (PolylineContract.self, #"""
            Polyline([Point(x: 0, y: 30), Point(x: 20, y: 5), Point(x: 40, y: 25), Point(x: 60, y: 0)])
                .stroke(.cornflowerBlue)
                .lineWidth(2)
            """#),

        (ProgressBarContract.self, #"""
            @State var progress = 0.4

            VStack {
                ProgressBar($progress)
                    .tint(.firebrick)
                Button("Finish") { progress = 1 }
            }
            """#),

        (RectangleContract.self, #"""
            Rectangle()
                .fill(.cornflowerBlue)
                .cornerRadius(8)
                .height(60)
            """#),

        (SceneContract.self, #"""
            extension WindowKind where Value == Void {
                static let inspector = WindowKind("notes.inspector")
            }

            struct NotePage: View {
                let title: String
                var body: some View { Text(title) }
            }

            struct NotesScene: Scene {
                var body: some Scene {
                    WindowGroup { NotePage(title: "Notes") }
                    Window(.inspector) { NotePage(title: "Inspector") }
                }
            }
            """#),

        (ScrollViewContract.self, #"""
            @State var offset = Point.zero

            ScrollView {
                VStack {
                    ForEach(1...100) { row in
                        Text("Row \(row)")
                    }
                }
            }
            .scrollOffset($offset)
            """#),

        (SearchFieldContract.self, #"""
            @State var query = ""
            @State var submitted = "Press Return to search"

            VStack {
                SearchField($query)
                    .placeholder("Search notes")
                    .onSubmitted {
                        submitted = query.isEmpty ? "All notes" : "Searching for \(query)"
                    }
                Text($submitted)
            }
            """#),

        (SpacerContract.self, #"""
            @State var sent = false

            HStack {
                Text("Draft")
                Spacer()
                Button("Send") { sent = true }
            }
            """#),

        (SurfaceContract.self, #"""
            ZStack {
                Surface(.blur(.regular))
                    .shape(.roundedRectangle(16))

                Text("Over the blur")
            }
            .height(120)
            """#),

        (SliderContract.self, #"""
            @State var volume = 50.0

            Slider($volume)
                .minimum(0)
                .maximum(100)
            """#),

        (TextSpanContract.self, #"""
            Text {
                    TextSpan("Sold out")
                        .textColor(.firebrick)
                        .background(.yellow)
                    TextSpan(" until Monday")
                }
            """#),

        (TextSpansContract.self, #"""
            Text {
                    TextSpan("let ").textColor(.purple)
                    TextSpan("count").font(.weight(.bold))
                    TextSpan(" = 0")
                }
            """#),

        (SidebarViewContract.self, #"""
            struct MainPage: View {
                @State private var showsFolders = true

                var body: some View {
                    SidebarView {
                        Text("Folders")
                    } detail: {
                        Text("Notes")
                    }
                    .showsSidebar($showsFolders)
                }
            }
            """#),

        (StepperContract.self, #"""
            @State var servings = 4.0

            Stepper($servings)
                .minimum(1)
                .maximum(12)
                .step(1)
            """#),


        (TabViewContract.self, #"""
            struct Tab: View {
                let name: String

                var body: some View {
                    Text("Nothing in \(name)").pageTitle(name)
                }
            }

            @State var shown = "Today"

            TabView(["Today", "Archive"]) { name in Tab(name: name) }.selection($shown)
            """#),

        (TextEditorContract.self, #"""
            @State var notes = ""

            TextEditor($notes)
                .placeholder("Anything worth remembering")
                .growsWithText(true)
            """#),

        (TextFieldContract.self, #"""
            @State var name = ""
            @State var greeting = ""

            TextField($name)
                .placeholder("Your name")
                .showsClearButton(true)
                .onSubmitted { greeting = "Hello, \(name)" }
            """#),

        (TimePickerContract.self, #"""
            @State var alarm = LocalTime(hour: 7, minute: 0)

            TimePicker($alarm)
                .format(.short)
            """#),

        (SafeAreaInsetContract.self, #"""
            @State var draft = ""

            Grid { ScrollView { Text("Messages") } }
                .ignoresSafeArea(.vertical)
                .safeAreaInset(edge: .bottom) {
                    TextEditor($draft).growsWithText(true)
                }
            """#),

        (ScrollEdgeContract.self, #"""
            Grid { ScrollView { Text("Messages") } }
                .ignoresSafeArea(.vertical)
                .scrollEdge(.hard, at: .top)
            """#),

        (ControlContentContract.self, #"""
            @State var opened = 0

            Button("My account") {
                opened += 1
            } content: {
                HStack {
                    Text("My account")
                    Spacer()
                    Image(.forward)
                }
            }
            """#),

        (ToolbarContract.self, #"""
            @State var notes = ""

            VStack {
                Toolbar {
                    Button("Clear") { notes = "" }.placement(at: .start)
                    Button("Stamp") { notes += " Seen." }
                }
                TextEditor($notes)
            }
            """#),

        (ToolbarButtonContract.self, #"""
            @State var count = 0

            Text("\(count) items")
                .toolbar {
                    Button {
                        count += 1
                    } label: {
                        Label("Add", icon: "add.png")
                    }
                    .shows(.textAndIcon)
                    Button("Clear") { count = 0 }
                        .placement(at: .overflow)
                        .role(.destructive)
                }
            """#),

        (ToolbarGroupContract.self, #"""
            @State var notes = ""
            @State var edited = false

            TextEditor($notes)
                .onTextChanged { _ in edited = true }
                .toolbar {
                    Button("New") { notes = "" }.placement(at: .start)
                    ToolbarGroup {
                        Button("Save") { edited = false }
                            .isEnabled(edited)
                        Button("Revert") { edited = false }
                            .isEnabled(edited)
                    }
                    .placement(order: 1)
                }
            """#),

        (WebViewContract.self, #"""
            @State var browser = Control<WebView>()
            @State var canGoBack = false

            Grid {
                Button("Back", policy: .ignoreWhileRunning) { try await browser.goBack() }
                    .isEnabled(canGoBack)
                WebView("https://example.com")
                    .canGoBack(into: $canGoBack)
                    .control(browser)
                    .gridRow(1)
            }
            .rows(.automatic, .fill)
            """#),

        (WindowContract.self, #"""
            struct NotesApp: Application {
                var body: some Scene { WindowGroup { MainPage() } }
            }

            struct MainPage: View {
                @Environment(\.window) private var window

                var body: some View {
                    Text("Hello")
                        .onCreated {
                            window.title = "Notes"
                            window.minimumWidth = 480
                        }
                }
            }
            """#),

        (LayoutContract.self, #"""
            @State var turn = 0.0

            Layout(["Mural", "Nebula", "Ridge"], parameters: $turn) { name in
                Text(name)
            } placements: { context, phase in
                (0..<3).map { index in
                    Placement(Rect(x: (Double(index) - phase) * 120 + context.bounds.width / 2 - 50, y: 0, width: 100, height: context.bounds.height))
                }
            }
            .interaction(
                .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...2).snaps(.every(1))
                    .release(.projected(.eased(.milliseconds(400)))))
            .height(160)
            """#),

        (ZStackContract.self, #"""
            ZStack {
                Rectangle()
                    .fill(.cornflowerBlue)
                Text("Bottom right")
                    .alignment(horizontal: .end, vertical: .bottom)
            }
            .height(160)
            """#),

        // MARK: - Tiers

        (AutomationElementContract.self, #"""
            @State var saved = false

            Button("Save") { saved = true }
                .accessibilityIdentifier("editor.save")
            """#),

        (VisualElementContract.self, #"""
            @State var busy = false

            Button("Send") { busy = true }
                .isEnabled(!busy)
                .opacity(busy ? 0.5 : 1)
                .width(120)
                .accessibilityHint("Sends the message")
            """#),

        (ViewContract.self, #"""
            @State var taps = 0

            Text("Tapped \(taps) times")
                .margin(horizontal: 16, vertical: 8)
                .alignment(horizontal: .center)
                .onTapped { taps += 1 }
            """#),

        (LayoutElementContract.self, #"""
            VStack {
                Text("Edge to edge")
            }
            .background(.steelBlue)
            .ignoresSafeArea(.all)
            .clipsContent(true)
            """#),

        (StackElementContract.self, #"""
            @State var answer = ""

            Stack(.horizontal) {
                Button("Cancel") { answer = "cancel" }
                Button("Save") { answer = "save" }
            }
            .spacing(8)
            """#),

        (TextInputContract.self, #"""
            @State var email = ""
            @State var selected = 0

            TextField($email)
                .placeholder("name@example.com")
                .inputPurpose(.email)
                .maximumLength(80)
                .onSelectionChanged { selected = $0.count }
            """#),

        (ShapeContract.self, #"""
            Line(from: Point(x: 0, y: 0), to: Point(x: 120, y: 0))
                .stroke(.black)
                .lineWidth(2)
                .dash([4, 2])
                .lineCap(.round)
            """#),

        (FilledShapeContract.self, #"""
            Ellipse()
                .fill(.gold)
                .stroke(.black)
                .width(40)
                .height(40)
            """#),

        (CorneredShapeContract.self, #"""
            Polygon([Point(x: 0, y: 40), Point(x: 20, y: 0), Point(x: 40, y: 40)])
                .stroke(.black)
                .lineWidth(6)
                .lineJoin(.round)
            """#),

        (TextualElementContract.self, #"""
            @State var step = 1

            Button("Continue") { step += 1 }
                .textCase(.uppercase)
            """#),

        (TextColorElementContract.self, #"""
            Text("Overdue")
                .textColor(.firebrick)
            """#),

        (LetterSpacingElementContract.self, #"""
            @State var step = 1

            Button("Continue") { step += 1 }
                .letterSpacing(1.5)
            """#),

        (FontElementContract.self, #"""
            Text("Total")
                .font(.size(20).weight(.bold))
            """#),

        (TextAlignmentElementContract.self, #"""
            @State var amount = ""

            TextField($amount)
                .textAlignment(horizontal: .end)
            """#),

        (LineHeightElementContract.self, #"""
            Text("A paragraph long enough to wrap onto several lines, read more easily with room between them.")
                .lineHeight(1.4)
            """#),

        (TextDecorationsElementContract.self, #"""
            Text("Was 20, now 15")
                .textDecorations(.strikethrough)
            """#),

        (PaddingElementContract.self, #"""
            @State var saved = false

            Button("Save") { saved = true }
                .padding(horizontal: 18, vertical: 10)
            """#),

        (BorderElementContract.self, #"""
            VStack {
                Text("Cheese")
                Text("Aged twelve months")
            }
            .padding(14)
            .shape(.roundedRectangle(8))
            .stroke(.lightGray)
            .lineWidth(1)
            """#),

        (SafeAreaElementContract.self, #"""
            ScrollView {
                VStack { ForEach(1..<41) { Text("Line \($0)") } }
            }
            .ignoresSafeArea(.all)
            """#),

        (DividedElementContract.self, #"""
            SplitView(.horizontal) {
                Text("Source")
                Text("Preview")
            }
            .dividerThickness(10)
            """#),

        (ContentModeElementContract.self, #"""
            @State var deleted = false

            Button {
                deleted = true
            } label: {
                Label("Delete", icon: "trash.png")
            }
            .shows(.iconOnly)
            .contentMode(.fit)
            """#),

        (LanguageElementContract.self, #"""
            enum Language: LanguageTag, CaseIterable {
                case english = "en"
                case polish = "pl"
            }

            enum Catalog: LanguageCatalog {
                static let defaultLanguage = Language.english
            }

            struct LetterPage: View {
                @State private var localization = Localization(Catalog.self, language: .polish)

                var body: some View {
                    Text("Dzień dobry")
                        .environment(localization)
                }
            }
            """#),

        (TintElementContract.self, #"""
            @State var on = true

            Toggle($on)
                .tint(.green)
            """#),

        (ToggleElementContract.self, #"""
            @State var wifi = true

            Toggle("Wi-Fi", isOn: $wifi)
                .onToggled { on in print("Wi-Fi \(on)") }
            """#),

        (ChoiceElementContract.self, #"""
            @State var size = "M"

            Picker(["S", "M", "L"], selection: $size) { Label($0, icon: .home) }
                .onSelectionChanged { print("Size \(size)") }
            """#),

        (PopupElementContract.self, #"""
            @State var due = LocalDate(year: 2026, month: 11, day: 7)
            @State var choosing = false

            DatePicker($due)
                .isOpen($choosing)
                .onDateChanged { day in print("due \(day)") }
                .onClosed { print("closed") }
            """#),

        (PresentedElementContract.self, #"""
            @State var editing = false

            Button("Edit") { editing = true }
                .sheet(isPresented: $editing) {
                    Text("Editing").padding(16)
                }
            """#),

        (HoverElementContract.self, #"""
            @State var over = false

            Rectangle()
                .fill(over ? .steelBlue : .lightGray)
                .onPointerEntered { over = true }
                .onPointerExited { over = false }
            """#),

        (SessionElementContract.self, #"""
            struct StatusPage: View {
                @Environment(\.window) private var window

                var body: some View {
                    Text(window.phase == .active ? "In front" : "Behind")
                }
            }
            """#),

        (SubmitElementContract.self, #"""
            @State var city = ""
            @State var saved = "No city saved"

            VStack {
                TextField($city)
                    .submitLabel(.done)
                    .onSubmitted { saved = "Saved: \(city)" }
                Text($saved)
            }
            """#),

        (TextFieldElementContract.self, #"""
            @State var password = ""
            @State var hidden = true

            TextField($password)
                .isPassword($hidden)
                .showsClearButton(false)
            """#),

        (RangeElementContract.self, #"""
            @State var volume = 5.0

            Slider($volume)
                .minimum(0)
                .maximum(11)
                .onValueChanged { print($0) }
            """#),

        (ClickElementContract.self, #"""
            @State var saved = false

            Button(saved ? "Saved" : "Save") { saved = true }
            """#),

        (TextElementContract.self, #"""
            @State var count = 0

            Button("Clicked \(count) times") { count += 1 }
            """#),

        (PlaceholderElementContract.self, #"""
            @State var city = ""

            TextField($city)
                .placeholder("City")
            """#),

        (LineBreakElementContract.self, #"""
            Text("Words enough to take several lines of a narrow label")
                .lineBreak(.tailTruncation)
                .width(120)
            """#),

        (PointsShapeContract.self, #"""
            Polygon([Point(x: 20, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 15), Point(x: 40, y: 15), Point(x: 0, y: 40)])
                .fillRule(.evenOdd)
                .fill(.gold)
            """#),

        (ShortcutElementContract.self, #"""
            Button("Save") { print("saved") }
                .keyboardShortcut("s")
            """#),

        (EnabledElementContract.self, #"""
            @State var name = ""

            Button("Send") { name = "" }
                .isEnabled(!name.isEmpty)
            """#),

        (BackgroundElementContract.self, #"""
            Text("On a colored ground")
                .padding(12)
                .background(.cornflowerBlue)
            """#),

        (IconElementContract.self, #"""
            @State var shared = false

            Button {
                shared = true
            } label: {
                Label("Share", icon: .share)
            }
            """#),

        (FocusElementContract.self, #"""
            @State var editing = false

            TextField("Name")
                .isFocused(into: $editing)
            """#),

        (RefreshElementContract.self, #"""
            @State var refreshing = false
            @State var rows = ["First"]
            @State var fetched = 0

            ItemsView(rows) { Text($0) }
                .isRefreshing($refreshing)
                .onRefreshRequested {
                    fetched += 1
                    rows.insert("Fresh \(fetched)", at: 0)
                    refreshing = false
                }
            """#),

        (KeyboardElementContract.self, #"""
            @State var query = ""
            @State var lastKey = "Press an arrow key"

            VStack {
                TextField($query)
                    .onKeyPressed([.upArrow, .downArrow]) { press in
                        lastKey = press.key == .upArrow ? "Up" : "Down"
                    }
                Text($lastKey)
            }
            """#),

        (BarElementContract.self, #"""
            struct MainPage: View {
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        Text("Inbox")
                    } destination: { message in
                        Text("Message \(message)")
                    }
                    .barBackground(.cornflowerBlue)
                    .barForegroundColor(.white)
                }
            }
            """#),

        (BottomBarElementContract.self, #"""
            struct Files: View {
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        Text("Files")
                            .toolbar(.bottom) { Button("Open file 1") { path.append(1) } }
                    } destination: { file in
                        Text("File \(file)")
                    }
                    .barItemLook(.plain)
                    .barItemLook(.glass, at: .bottom)
                }
            }
            """#),

        (StyledElementContract.self, #"""
            @State var saved = false

            Button("Save") { saved = true }
                .style(.platform)
            """#),

        (PressElementContract.self, #"""
            @State var status = "Ready"
            @State var count = 0

            VStack {
                Button("Count") { count += 1 }
                    .onPressed { status = "Pressed" }
                    .onReleased { status = "Released" }
                Text($status)
                Text("Clicks: \(count)")
            }
            """#),

        (ActionElementContract.self, #"""
            @State var deleted = false

            Text(deleted ? "Deleted" : "Report.pdf")
                .contextMenu {
                    Button("Delete") { deleted = true }
                        .role(.destructive)
                }
            """#),

        (ColorPickerContract.self, #"""
            @State var tint = Color.steelBlue

            ColorPicker($tint)
            """#),

        (ControlContentElementContract.self, #"""
            @State var opened = 0

            Button("My account") {
                opened += 1
            } content: {
                HStack {
                    Text("My account")
                    Image(.forward)
                        .controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
                }
            }
            """#),

        (ButtonMenuElementContract.self, #"""
            @State var sorted = "By name"

            Text(sorted)
                .toolbar {
                    Button {
                        sorted = sorted == "By name" ? "By date" : "By name"
                    } label: {
                        Label("Sort", icon: "sort.png")
                    }
                        .menu {
                            Button("By name") { sorted = "By name" }
                            Button("By date") { sorted = "By date" }
                        }
                }
            """#),

        (TextAndIconElementContract.self, #"""
            @State var shown = TextAndIconShown.iconOnly
            @State var deleted = false

            Button {
                deleted = true
            } label: {
                Label("Delete", icon: "trash.png")
            }
            .shows($shown)
            """#),

        (IconPlacementElementContract.self, #"""
            @State var surprised = false

            Button {
                surprised = true
            } label: {
                Label("Surprise me", icon: "nav_surprise.png").iconSide(.top).iconSpacing(6).iconSize(24)
            }
            """#),

        (PageElementContract.self, #"""
            @State var path: [String] = []

            NavigationStack($path) {
                Text("General")
            } destination: { section in
                Text(section)
            }
            .pageTitle("Settings")
            .pageIcon("settings.png")
            """#),

        (OpenedLinkElementContract.self, #"""
            @State var opened = ""

            SidebarView {
                Text("Notes")
            } detail: {
                Text(opened)
            }
            .onLinkOpened { address in opened = address }
            """#),

        (WindowCloseElementContract.self, #"""
            @State var draft = ""

            TextEditor($draft)
                .onWindowCloseRequested { draft.isEmpty }
            """#),
    ]

    /// What an application registers with a host that does not realize a provider's element, shown under the
    /// element's example: the words saying when, and where the hosts' pages show the Gallery's registration, cut from
    /// its heads.
    /// Design: docs/design/contracts/dictionary.md#examples
    static let registrations: [(contract: any ElementContract.Type, words: String)] = [
        (MapContract.self,
         "A host with no map of its own shows the one the application registers with it - its control, the provider "
            + "and the key it needs - and draws the markers as the map's children, as the Gallery's "
            + "[Android](../hosts/android.md#children-a-control-draws) and "
            + "[Web](../hosts/web.md#children-a-control-draws) heads register Google's."),
    ]

    /// The example opening `contract`'s page.
    static func example(of contract: any Contract.Type) -> String? {
        examples.first { ObjectIdentifier($0.contract) == ObjectIdentifier(contract) }?.code
    }
}
