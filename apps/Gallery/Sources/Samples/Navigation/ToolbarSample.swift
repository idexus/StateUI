import StateUI

/// Page-owned native toolbar and menu items.
struct ToolbarSample: SampleContent, ExampleContent {
    // listing: ToolbarSample
    /// Where the gallery is: this sample stands every sample page's title at
    /// the bar's start.
    let nav: Navigation

    @State private var saved = 0
    @State private var recent = ["notes.txt", "budget.csv"]

    /// How many files Add has made, so each gets a name of its own - a menu
    /// row is identified by the file it names, and two rows may not claim the
    /// same identity.
    @State private var added = 0

    /// Whether the sample's group stands after the gallery's, by its order.
    @State private var afterGallery = false

    /// Whether the sample's group stands at the bar's start.
    @State private var atStart = false

    /// Whether the sample's group stands in the sidebar's part of the bar.
    @State private var overSidebar = false

    /// Whether the sample's group hides with the sidebar rather than move to
    /// the detail's start.
    @State private var hidesWithSidebar = false

    /// Whether Add shows its words beside its picture on the bar.
    @State private var addWords = false

    /// Whether the page is a favorite: a setting on the bar and in the File
    /// menu, one state for both.
    @State private var favorite = false
    // The size the page is shown at, chosen on the bar.
    @State private var zoom = 100

    /// Whether Save's menu opens on a long press of the button rather than from an
    /// arrow of its own.
    @State private var saveMenuOnLongPress = false

    /// Whether Sort shows the arrow saying its click opens a menu.
    @State private var sortArrow = true

    /// Whether Sort stands in a group of its own rather than alone.
    @State private var groupOfOne = false

    /// Whether the branch declaring the actions is disabled.
    @State private var locked = false

    /// Whether Clear stands behind More.
    @State private var offersClear = true

    /// Whether the page shows the bar at its foot.
    @State private var atFoot = true

    /// The words typed for the foot's bar, which shows them as they change.
    @State private var footWords = "Ready"
    @State private var roomAtFoot = false
    // listing: end

    static let id = "toolbar"
    static let title = "Toolbar and menus"
    static let summary = "Buttons in the navigation bar, and the desktop menu bar above it."

    // listing: ToolbarSample
    var body: some View {
        VStack {
            VStack {
                // The counts are read here, so every toolbar item that acts
                // builds this closure.
                DebugInfoLabel()

                Text("Saved \(saved) time(s)")
                    .font(.size(17))

                Text(recent.isEmpty ? "No recent files" : recent.joined(separator: ", "))
                    .font(.size(13))
                    .textColor(Palette.subtle)

                Text(favorite ? "A favorite" : "Not a favorite")
                    .font(.size(13))
                    .textColor(Palette.subtle)

                Text("Press Save, Add and the star; Sort and Save's arrow open menus; More holds two sections.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                SectionTitle("Where the actions stand")

                switchRow($afterGallery, "After the gallery's actions", id: "toolbar.afterGallery")
                switchRow($atStart, "At the start", id: "toolbar.atStart")
                switchRow($overSidebar, "Over the sidebar", id: "toolbar.overSidebar")
                switchRow($hidesWithSidebar, "Hidden with the sidebar", id: "toolbar.hidesWithSidebar")

                SectionTitle("Where the title stands")

                switchRow(nav.$titleAtStart, "Title at the start", id: "toolbar.titleAtStart")

                SectionTitle("A picture and its words")

                switchRow($addWords, "Add's words beside its picture", id: "toolbar.addWords")

                SectionTitle("A button's menu")

                switchRow($saveMenuOnLongPress, "Save's menu on a long press", id: "toolbar.saveHeld")
                switchRow($sortArrow, "Sort's arrow", id: "toolbar.sortArrow")

                SectionTitle("A group of one")

                switchRow($groupOfOne, "Sort in a group of its own", id: "toolbar.groupOfOne")
                switchRow($offersClear, "Clear behind More", id: "toolbar.offersClear")

                SectionTitle("At the page's foot")

                switchRow($atFoot, "The bar at the foot", id: "toolbar.atFoot")
                switchRow($roomAtFoot, "Room at the foot", id: "toolbar.roomAtFoot")

                TextField($footWords)
                    .accessibilityIdentifier("toolbar.footWords")
                    .accessibilityLabel("Words on the foot's bar")
                    .placeholder("Words on the foot's bar")
            }
            .spacing(12)
            // The page's actions, declared where their state lives: they follow
            // it as the body builds - `saved` decides whether Clear can be pressed,
            // `recent` whether Duplicate and Forget last can, `addWords` Add's
            // words, the four switches where Save and Add's group stands,
            // `groupOfOne` whether Sort stands in a group of its own.
            .toolbar {
                ToolbarGroup {
                    // Its click its own, its menu apart: from an arrow of its
                    // own, or held - its context menu.
                    let save = Button("Save") { saved += 1 }.id("save")
                    let saveCopy = Button("Save a copy", action: saveACopy).id("saveCopy")
                    if saveMenuOnLongPress {
                        save.contextMenu { saveCopy }
                    } else {
                        save.menu { saveCopy }
                    }

                    // A picture alone, unless it asks for its words beside it.
                    Button("Add", action: add)
                        .id("add")
                    .icon("menu_duplicate.png")
                    .shows(addWords ? .textAndIcon : .automatic)
                }
                .placement(overSidebar ? .sidebar : nil, at: atStart ? .start : .end, order: afterGallery ? 1 : 0)
                .hidesWithSidebar(hidesWithSidebar)

                // Alone, or the one item of a group its author declared.
                if groupOfOne {
                    ToolbarGroup { sort }
                } else {
                    sort
                }

                // A setting: on and off, its filled star while on.
                Toggle("Favorite", isOn: $favorite)
                    .id("favorite")
                    .icon(
                        on: "menu_star_on.png",
                        off: "menu_star.png")

                // A choice: the bar's button says the size chosen, its menu
                // the sizes, the chosen one checked.
                Picker([50, 100, 200], selection: $zoom) { "\($0)%" }
                    .id("zoom")

                // Behind More, each group a section of its menu: these two
                // together, the link and Clear apart.
                ToolbarGroup {
                    Button("Duplicate", action: duplicate)
                        .id("duplicate")
                        .isEnabled(!recent.isEmpty)

                    Button("Forget last") { recent.removeLast() }
                        .id("forgetLast")
                        .isEnabled(!recent.isEmpty)
                }
                .placement(at: .overflow)

                // A link given its place: the command opening its address in
                // the browser.
                Link("StateUI on the Web", address: "https://stateui.dev")
                    .id("web")
                    .placement(at: .overflow)

                Button("Clear") { saved = 0 }
                    .id("clear")
                    .placement(at: .overflow)
                    .role(.destructive)
                    .isEnabled(saved > 0)
                    // Shown as the switch below says, the bar described
                    // again alone.
                    .isVisible($offersClear)

                // Words behind More: an entry nobody chooses.
                Text("Saved \(saved) time(s)")
                    .id("savedCount")
                    .placement(at: .overflow)
            }
            // The bar at the page's foot, by the same rules: words nobody
            // chooses at its start, an action at its end - its click its own,
            // its menu apart, a submenu in it - and its overflow; a desktop
            // stands its buttons bare there.
            .toolbar(.bottom) {
                if atFoot {
                    // Words nobody chooses, with their picture: the words
                    // typed above, which the bar reads from their state -
                    // typing builds nothing - semibold where the bar is drawn
                    // in the application's look. One, so a phone's bar keeps
                    // room for Save.
                    Label($footWords, icon: "menu_duplicate.png")
                        .font(.weight(.semibold))
                        .id("foot.words")
                        .placement(at: .start)

                    // Clear, then the bar's room, which stands Save at the
                    // far end - where the platform's bar keeps room among
                    // its items.
                    if roomAtFoot {
                        Button("Clear") { saved = 0 }
                            .id("foot.clear")

                        Spacer()
                    }

                    footSave

                    // In the bar's overflow, its menu a submenu there.
                    Menu("Export") {
                        Button("As text") { export(as: "txt") }
                            .id("foot.export.text")

                        Button("As PDF") { export(as: "pdf") }
                            .id("foot.export.pdf")
                    }
                    .id("foot.export")
                    .placement(at: .overflow)
                }
            }
            // The desktop File menu, declared the same way: Save, a line, and
            // the recent files following the state.
            .menuBar {
                Menu("File") {
                    Button("Save") { saved += 1 }
                        .id("save")

                    // The menu's own line, parting Save from what follows.
                    Separator()

                    // The bar's setting again, checked as the state is.
                    Toggle("Favorite", isOn: $favorite)
                        .id("favorite")
                        .icon(
                            on: "menu_star_on.png",
                            off: "menu_star.png")

                    Menu("Recent") {
                        recent.map { file in
                            Button(file) { recent.removeAll { $0 == file } }
                                .id(file)
                        }

                        // A line with an id: the files before it come and go.
                        Separator()
                            .id("recent.line")

                        Button("Forget all") { recent.removeAll() }
                            .id("recent.forgetAll")
                    }
                    .id("recent")
                    .isEnabled(!recent.isEmpty)
                }
                .joins(.file)
            }
            // Locked, the branch takes no input: its switches, and the
            // actions and menu items declared on it, dimmed with it.
            .isEnabled(!locked)

            SectionTitle("Out of reach")

            switchRow($locked, "Lock the switches and actions above", id: "toolbar.locked")
        }
        .spacing(12)
    }

    /// Sort: a menu its click opens, an arrow saying so.
    private var sort: Menu {
        Menu("Sort") {
            Button("A to Z") { recent.sort() }.id("sort.up")
            Button("Z to A") { recent.sort(by: >) }.id("sort.down")
        }
        .id("sort")
        .showsMenuArrow(sortArrow)
    }

    /// The foot's Save: its click its own, its menu apart, a submenu in it.
    private var footSave: Button {
        Button("Save") { saved += 1 }
            .id("foot.save")
            .menu {
                Button("Save a copy") { saved += 1 }
                    .id("foot.save.copy")

                Menu("Save as") {
                    Button("Text") { saved += 1 }
                        .id("foot.save.text")

                    Button("PDF") { saved += 1 }
                        .id("foot.save.pdf")
                }
            }
    }

    private func saveACopy() {
        saved += 1
        added += 1
        recent.append("copy\(added).txt")
    }

    private func add() {
        added += 1
        recent.append("file\(added).txt")
    }

    private func duplicate() {
        added += 1
        recent.append("copy\(added).txt")
    }

    private func export(as kind: String) {
        added += 1
        recent.append("export\(added).\(kind)")
    }

    /// A switch and what it says, told apart for scripts by `id`.
    private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
        Toggle(words, isOn: value).kind(.switch)
            .accessibilityIdentifier(id)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Save and Add are on the page's bar. Clear is a destructive item in the "
                + "native overflow, enabled once something is saved; the count of saves stands there too, "
                + "a `Text` nobody chooses, and a `Link` placed there opens its address in the browser.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The gallery's own actions stand at the edge on every page; the sample's "
                + "group comes in from the title's side. `order: 1` moves it after them, "
                + "`.start` takes it to the other edge.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Title at the start stands every sample page's title right after the way back, "
                + "`.pageTitlePosition(.start)` on the page - a change on iOS and on the Web, whose bars stand it "
                + "in their middle; a desktop's and Android's stand it there already. A pushed page in Navigation "
                + "says it of itself from a state.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("At the foot, a `Spacer` is the bar's room between Clear and Save, where the platform's bar keeps "
                + "room among its items.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Over the sidebar, the group stands in the sidebar's part of the bar; "
                + "with the sidebar hidden it moves to the detail's start, or hides with it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Add shows its picture alone, its words in its tip; `.shows(.textAndIcon)` "
                + "puts them beside it where the platform's bar can.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Sort is a menu its click opens, an arrow saying so where the platform's bar "
                + "draws one. Save splits: its click saves, and Save a copy opens from its arrow "
                + "- or, with the switch on, on a long press of the button.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A group of one is a `ToolbarGroup` holding one item. Where the platform draws a group's "
                + "ground, Sort stands on it with the switch on, and bare with it off. The bar at the foot draws "
                + "none on a desktop: its buttons stand bare, lit under the pointer.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The star is a `Toggle`: on the bar the platform's two-state button, its filled "
                + "picture while on; in the File menu an entry checked as the same state is, its pictures "
                + "beside it where the menu draws them.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Recent files live in the desktop File menu, after Save and a `Separator`, the menu's "
                + "own line: Add puts one there, choosing one removes it, and the submenu is disabled "
                + "while it is empty. Its own line parts the files from Forget all, and has an id, as "
                + "the files before it come and go.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The bar at the foot is `.toolbar(.bottom)`: a phone's bottom toolbar, a desktop's thin "
                + "status bar. Words there are nobody's to choose: a `Label` shows what is typed in the field "
                + "beside its picture, read from its state without building the page again, semibold where the "
                + "bar is the application's own and in the platform's look elsewhere - one, so a phone's bar "
                + "keeps room for Save. Its Save saves as the top one does: a click its own, its arrow a menu holding "
                + "Save as, a submenu. Export stands in the bar's overflow, its menu a submenu there.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Lock disables the view declaring the actions: its switches go out of reach, "
                + "and Save, Add, Sort, the star, Clear and the File menu's items with them. The gallery's own "
                + "actions, declared around it, stay.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
