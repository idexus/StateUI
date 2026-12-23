import StateUI

/// A page's own menus: File joined by its identity with the platform's where it has one, an entry that comes and
/// goes with the state, a choice standing in the menu, and a menu of its own.
struct MenuBarSample: SampleContent, ExampleContent {
    // listing: MenuBarSample
    @State private var saved = 0
    @State private var exported = 0

    /// Whether this page saves: its File menu then holds Save.
    @State private var pageSaves = false

    /// Whether this page adds a menu of its own.
    @State private var ownMenu = false

    /// Where new documents are kept, chosen in File.
    @State private var place = "Home"

    /// Whether documents stay at home: a choice of another place is taken back.
    @State private var pinned = false

    /// Words to edit through the Edit menu's own entries.
    @State private var note = "Edit me"
    // listing: end

    static let id = "menuBar"
    static let title = "Menu bar"
    static let summary = "A page's own menus, joined with the platform's by identity."

    /// An iPhone has no menu bar.
    static func shows(_ device: Device) -> Bool { !(device.info.platform == "iOS" && device.info.formFactor == .phone) }

    // listing: MenuBarSample
    var body: some View {
        VStack {
            // The counts are read here, so every entry that acts builds
            // this closure.
            DebugInfoLabel()

            Text("Saved \(saved) time(s), exported \(exported), kept in \(place)")
                .font(.size(17))

            Text("Open the File menu - on Android, in the bar's overflow; on GNOME, in its main menu.")
                .font(.size(12))
                .textColor(Palette.subtle)

            switchRow($pageSaves, "This page saves", id: "menubar.pageSaves")
            switchRow($ownMenu, "A menu of its own", id: "menubar.ownMenu")
            switchRow($pinned, "Keep documents at home", id: "menubar.pinned")

            Text("Select words here, then Cut, Copy, Paste or Undo from Edit.")
                .font(.size(12))
                .textColor(Palette.subtle)

            TextField($note)
                .accessibilityIdentifier("menubar.note")
                .accessibilityLabel("Words to edit")
        }
        .spacing(12)
        // File, joined by its identity with the platform's own where it has
        // one: this page's entries are a section of their own.
        .menuBar {
            Menu("File") {
                if pageSaves {
                    Button {
                        saved += 1
                    } label: {
                        Label("Save", icon: .save)
                    }
                    .id("save")
                }

                Button("Export…") { exported += 1 }
                    .id("export")

                // A choice standing in the menu under the words heading its
                // section: its options checked as one.
                Text("Keep documents in")
                Picker(["Home", "Work", "Travel"], selection: $place)
                    .onSelectionChanged { if pinned { place = "Home" } }
                    .id("place")
            }
            .joins(.file)

            // Edit holds the platform's own entries, acting on the field the
            // user typed into; Clear stands after them, this page's own.
            Menu("Edit") {
                Button("Clear") { note = "" }
                    .id("clear")
            }
            .joins(.edit)

            // A link: the command opening its address in the browser.
            Menu("Help") {
                Link("StateUI on the Web", address: "https://stateui.dev")
                    .id("web")
            }
            .joins(.help)

            if ownMenu {
                Menu("Sample") {
                    Button("Save twice") { saved += 2 }
                }
                .id("sample")
            }
        }
    }

    /// A switch and what it says, told apart for scripts by `id`.
    private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
        Toggle(words, isOn: value).kind(.switch)
            .accessibilityIdentifier(id)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("This page declares File: Save while it saves, Export…, and where documents are kept - "
                + "a Picker, its options standing in the menu under a Text heading their section, the chosen "
                + "one checked - with Keep documents at home on, a choice of another is taken back and the check "
                + "stays on Home. On the Mac it joins the system's own File menu, its entries a section after a "
                + "line. Going to another page takes them away.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A menu of its own stands after File, before the platform's Window and "
                + "Help. File is joined by `.joins(.file)`, never by its caption. Android "
                + "puts the menus behind the bar's overflow, GNOME in the bar's main menu; an "
                + "iPhone shows none.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Edit, joined by `.joins(.edit)`, holds the platform's own Undo, Redo, Cut, "
                + "Copy, Paste, Delete and Select All before this page's Clear - on the Mac and the iPad "
                + "the system's own, on Windows, GNOME and the Web the same entries StateUI keeps. They "
                + "act on the field you typed into, though opening the menu took the focus.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Help, joined by `.joins(.help)`, holds a `Link`: choosing it opens its address in the "
                + "browser, as a link on a page does.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
