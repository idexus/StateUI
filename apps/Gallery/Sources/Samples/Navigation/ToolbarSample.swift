import StateUI

/// Page-owned native toolbar and menu items.
struct ToolbarSample: SampleContent, ExampleContent {
    // listing: ToolbarSample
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

    /// Whether Save's menu opens on a long press of the button rather than from an
    /// arrow of its own.
    @State private var saveMenuOnLongPress = false

    /// Whether Sort shows the arrow saying its click opens a menu.
    @State private var sortArrow = true

    /// Whether Sort and the foot's Save each stand in a group of their own rather than alone.
    @State private var groupOfOne = false

    /// Whether the branch declaring the actions is disabled.
    @State private var locked = false

    /// Whether the page shows the bar at its foot.
    @State private var atFoot = true

    /// The words typed for the foot's bar, which shows them as they change.
    @State private var footWords = "Ready"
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
                    .fontSize(17)

                Text(recent.isEmpty ? "No recent files" : recent.joined(separator: ", "))
                    .fontSize(13)
                    .textColor(Palette.subtle)

                Text(favorite ? "A favorite" : "Not a favorite")
                    .fontSize(13)
                    .textColor(Palette.subtle)

                Text("Press Save, Add and the star; Sort and Save's arrow open menus; More holds two sections.")
                    .fontSize(12)
                    .textColor(Palette.subtle)

                SectionTitle("Where the actions stand")

                switchRow($afterGallery, "After the gallery's actions", id: "toolbar.afterGallery")
                switchRow($atStart, "At the start", id: "toolbar.atStart")
                switchRow($overSidebar, "Over the sidebar", id: "toolbar.overSidebar")
                switchRow($hidesWithSidebar, "Hidden with the sidebar", id: "toolbar.hidesWithSidebar")

                SectionTitle("A picture and its words")

                switchRow($addWords, "Add's words beside its picture", id: "toolbar.addWords")

                SectionTitle("A button's menu")

                switchRow($saveMenuOnLongPress, "Save's menu on a long press", id: "toolbar.saveHeld")
                switchRow($sortArrow, "Sort's arrow", id: "toolbar.sortArrow")

                SectionTitle("A group of one")

                switchRow($groupOfOne, "Sort and the foot's Save, each in a group", id: "toolbar.groupOfOne")

                SectionTitle("At the page's foot")

                switchRow($atFoot, "The bar at the foot", id: "toolbar.atFoot")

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
                    // own, or on a long press.
                    ToolbarButton("Save")
                        .id("save")
                        .onClicked { saved += 1 }
                        .menu(saveMenuOnLongPress ? .longPress : .split) {
                            MenuItem("Save a copy")
                                .id("saveCopy")
                                .onClicked {
                                    saved += 1
                                    added += 1
                                    recent.append("copy\(added).txt")
                                }
                        }

                    // A picture alone, unless it asks for its words beside it.
                    ToolbarButton("Add")
                        .id("add")
                        .icon(ImageSource(light: "menu_duplicate.png", dark: "menu_duplicate_dark.png"))
                        .showsText(addWords)
                        .onClicked {
                            added += 1
                            recent.append("file\(added).txt")
                        }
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
                ToolbarToggle("Favorite", isOn: $favorite)
                    .id("favorite")
                    .icon(
                        ImageSource(light: "menu_star.png", dark: "menu_star_dark.png"),
                        on: ImageSource(light: "menu_star_on.png", dark: "menu_star_on_dark.png"))

                // Behind More, each group a section of its menu: these two
                // together, Clear apart.
                ToolbarGroup {
                    ToolbarButton("Duplicate")
                        .id("duplicate")
                        .isEnabled(!recent.isEmpty)
                        .onClicked {
                            added += 1
                            recent.append("copy\(added).txt")
                        }

                    ToolbarButton("Forget last")
                        .id("forgetLast")
                        .isEnabled(!recent.isEmpty)
                        .onClicked { recent.removeLast() }
                }
                .placement(at: .overflow)

                ToolbarButton("Clear")
                    .id("clear")
                    .placement(at: .overflow)
                    .role(.destructive)
                    .isEnabled(saved > 0)
                    .onClicked { saved = 0 }

                // Words behind More: an entry nobody chooses.
                Text("Saved \(saved) time(s)")
                    .id("savedCount")
                    .placement(at: .overflow)
            }
            // The bar at the page's foot, by the same rules: words nobody
            // chooses at its start, an action at its end - alone or in a group
            // of its own, its click its own, its menu apart, a submenu in it -
            // and its overflow.
            .toolbar(.bottom) {
                if atFoot {
                    // Words nobody chooses: the count, built as `recent`
                    // changes, its picture before it, and the words typed
                    // above, which the bar reads from their state - typing
                    // builds nothing - semibold where the bar is drawn in the
                    // application's look.
                    Text(recent.isEmpty ? "No recent files" : "\(recent.count) recent file(s)")
                        .id("foot.files")
                        .icon(ImageSource(light: "menu_duplicate.png", dark: "menu_duplicate_dark.png"))
                        .placement(at: .start)

                    Text($footWords)
                        .fontWeight(.semibold)
                        .id("foot.words")
                        .placement(at: .start)

                    if groupOfOne {
                        ToolbarGroup { footSave }
                    } else {
                        footSave
                    }

                    // In the bar's overflow, its menu a submenu there.
                    ToolbarButton("Export")
                        .id("foot.export")
                        .placement(at: .overflow)
                        .menu {
                            MenuItem("As text")
                                .id("foot.export.text")
                                .onClicked {
                                    added += 1
                                    recent.append("export\(added).txt")
                                }

                            MenuItem("As PDF")
                                .id("foot.export.pdf")
                                .onClicked {
                                    added += 1
                                    recent.append("export\(added).pdf")
                                }
                        }
                }
            }
            // The desktop File menu, declared the same way: Save, a line, and
            // the recent files following the state.
            .menuBar {
                Menu("File") {
                    MenuItem("Save")
                        .id("save")
                        .onClicked { saved += 1 }

                    // The menu's own line, parting Save from what follows.
                    Separator()

                    // The bar's setting again, checked as the state is.
                    MenuToggle("Favorite", isOn: $favorite)
                        .id("favorite")

                    Menu("Recent") {
                        recent.map { file in
                            MenuItem(file)
                                .id(file)
                                .onClicked { recent.removeAll { $0 == file } }
                        }

                        // A line with an id: the files before it come and go.
                        Separator()
                            .id("recent.line")

                        MenuItem("Forget all")
                            .id("recent.forgetAll")
                            .onClicked { recent.removeAll() }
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
    private var sort: ToolbarButton {
        ToolbarButton("Sort")
            .id("sort")
            .showsMenuArrow(sortArrow)
            .menu {
                MenuItem("A to Z").id("sort.up").onClicked { recent.sort() }
                MenuItem("Z to A").id("sort.down").onClicked { recent.sort(by: >) }
            }
    }

    /// The foot's Save: its click its own, its menu apart, a submenu in it.
    private var footSave: ToolbarButton {
        ToolbarButton("Save")
            .id("foot.save")
            .onClicked { saved += 1 }
            .menu(.split) {
                MenuItem("Save a copy")
                    .id("foot.save.copy")
                    .onClicked { saved += 1 }

                Menu("Save as") {
                    MenuItem("Text")
                        .id("foot.save.text")
                        .onClicked { saved += 1 }

                    MenuItem("PDF")
                        .id("foot.save.pdf")
                        .onClicked { saved += 1 }
                }
            }
    }

    /// A switch and what it says, told apart for scripts by `id`.
    private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
        Switch(words, isOn: value)
            .accessibilityIdentifier(id)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Save and Add are on the page's bar. Clear is a destructive item in the "
                + "native overflow, enabled once something is saved; the count of saves stands there too, "
                + "a `Text` nobody chooses.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The gallery's own actions stand at the edge on every page; the sample's "
                + "group comes in from the title's side. `order: 1` moves it after them, "
                + "`.start` takes it to the other edge.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Over the sidebar, the group stands in the sidebar's part of the bar; "
                + "with the sidebar hidden it moves to the detail's start, or hides with it.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Add shows its picture alone, its words in its tip; `.showsText(true)` "
                + "puts them beside it where the platform's bar can.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Sort is a menu its click opens, an arrow saying so where the platform's bar "
                + "draws one. Save splits: its click saves, and Save a copy opens from its arrow "
                + "- or, with the switch on, on a long press of the button.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A group of one is a `ToolbarGroup` holding one item. Where the platform draws a group's "
                + "ground, Sort and the foot's Save stand on it with the switch on, and bare with it off.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The star is a `ToolbarToggle`: the platform's two-state button, its filled "
                + "picture while on. The File menu's `MenuToggle` holds the same state.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Recent files live in the desktop File menu, after Save and a `Separator`, the menu's "
                + "own line: Add puts one there, choosing one removes it, and the submenu is disabled "
                + "while it is empty. Its own line parts the files from Forget all, and has an id, as "
                + "the files before it come and go.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The bar at the foot is `.toolbar(.bottom)`: a phone's bottom toolbar, a desktop's thin "
                + "status bar. A `Text` there is words nobody chooses: one counts the recent files beside its "
                + "picture, the other shows what is typed in the field, read from its state without building "
                + "the page again, semibold where the bar is the application's own and in the platform's look "
                + "elsewhere. Its Save saves as the top one does: a click its own, its arrow a menu holding "
                + "Save as, a submenu. Export stands in the bar's overflow, its menu a submenu there.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Lock disables the view declaring the actions: its switches go out of reach, "
                + "and Save, Add, Sort, the star, Clear and the File menu's items with them. The gallery's own "
                + "actions, declared around it, stay.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
