import StateUI

/// Keyboard shortcuts on buttons, a button menu's entry, a menu bar's entry and a bar's item: Command or Control
/// with S, with Shift too, and a key alone.
struct ShortcutSample: SampleContent {
    static let id = "shortcut"
    static let title = "Keyboard shortcut"
    static let summary = "Keys that press a button, a menu's entry or a bar's item while its window is in front."

    var examples: [Example] {
        [Example(ShortcutKeys()), Example(PanelShortcut()), Example(SidebarShortcut())]
    }
}

/// Shortcuts on buttons, a menu's entry and a bar's item.
struct ShortcutKeys: ExampleContent {
    // listing: ShortcutKeys
    @State private var saved = 0
    @State private var last = "nothing yet"
    @State private var note = ""

    var body: some View {
        VStack {
            Text("Press Command or Control with S, with Shift and S, E or D, then 1 or 2 alone.")
                .font(.size(14))

            HStack {
                // Command on Apple's platforms, Control elsewhere.
                Button("Save") { pressed("Save") }
                    .keyboardShortcut("s")

                Button("Save As") { pressed("Save As") }
                    .keyboardShortcut("s", modifiers: [.primary, .shift])

                // A key alone is a shortcut too.
                Button("First") { pressed("First") }
                    .keyboardShortcut("1", modifiers: [])

                // A menu's entry takes its shortcut while the menu stays closed.
                Menu("More") {
                    Button("Duplicate") { pressed("Duplicate") }
                        .keyboardShortcut("d", modifiers: [.primary, .shift])
                }
            }
            .spacing(12)
            .wraps(true)

            // While this field is typed into, 1 and 2 write themselves.
            TextField($note)
                .placeholder("Type here")
                .accessibilityIdentifier("shortcut.note")

            Text("Pressed \(saved) time\(saved == 1 ? "" : "s"), last: \(last)")
                .font(.size(13))
                .textColor(Palette.accent)
                .accessibilityIdentifier("shortcut.last")
                // A context menu shows the shortcut; the menu bar's entry acts on it.
                .contextMenu {
                    Button("Export…") { pressed("Export from the context menu") }
                        .keyboardShortcut("e", modifiers: [.primary, .shift])
                }
        }
        .spacing(16)
        .menuBar {
            Menu("File") {
                Button("Export…") { pressed("Export") }
                    .keyboardShortcut("e", modifiers: [.primary, .shift])
            }
            .joins(.file)
        }
        .toolbar {
            Button("Mark") { pressed("Mark") }
                .keyboardShortcut("2", modifiers: [])
        }
    }

    private func pressed(_ name: String) {
        saved += 1
        last = name
    }
    // listing: end

    var notes: (any View)? {
        Text("A phone without a keyboard has no shortcuts; a button keeps its click. A context menu's entry only "
            + "shows its shortcut.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// One shortcut in two panels: the panel the keyboard is in takes it.
private struct PanelShortcut: ExampleContent {
    // listing: PanelShortcut
    @State private var left = ""
    @State private var right = ""
    @State private var last = "nothing yet"

    var body: some View {
        VStack {
            Text("Type in a panel, then press Command or Control with S.")
                .font(.size(14))

            Grid {
                panel("Left", $left)
                panel("Right", $right)
                    .gridColumn(1)
            }
            .columns(.fill, .fill)
            .columnSpacing(12)

            Text("Last saved: \(last)")
                .font(.size(13))
                .textColor(Palette.accent)
        }
        .spacing(12)
    }

    // Each panel states the same shortcut, knowing nothing of the other: the one holding the keyboard takes it.
    private func panel(_ name: String, _ words: Binding<String>) -> some View {
        VStack {
            TextField(words)
                .placeholder(name)
            Button("Save \(name)") { last = name }
                .keyboardShortcut("s")
        }
        .spacing(8)
    }
    // listing: end

    var notes: (any View)? { nil }
}

/// One key on a sidebar's button and on its detail's: the button in sight takes it.
private struct SidebarShortcut: ExampleContent {
    // listing: SidebarShortcut
    @State private var open = false
    @State private var showsSidebar = true
    @State private var last = "nothing yet"

    var body: some View {
        VStack {
            Text("Open the sidebar view, hide its sidebar and press 3.")
                .font(.size(14))

            Button("Open the sidebar view") { open = true }
                .accessibilityIdentifier("shortcut.split.open")

            Text("Last pressed: \(last)")
                .font(.size(13))
                .textColor(Palette.accent)
        }
        .spacing(12)
        .sheet(isPresented: $open) {
            SidebarView {
                VStack {
                    Button("The sidebar's 3") { last = "the sidebar's" }
                        .keyboardShortcut("3", modifiers: [])
                }
                .padding(16)
                .pageTitle("Sidebar")
            } detail: {
                VStack {
                    Button("The detail's 3") { last = "the detail's" }
                        .keyboardShortcut("3", modifiers: [])

                    Toggle("Sidebar", isOn: $showsSidebar).kind(.switch)
                        .accessibilityIdentifier("shortcut.split.sidebar")

                    Text("Last pressed: \(last)")

                    Button("Done") { open = false }
                        .accessibilityIdentifier("shortcut.split.done")
                }
                .spacing(12)
                .padding(16)
                .pageTitle("Detail")
            }
            .showsSidebar($showsSidebar)
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("A shortcut acts from the views in sight. With the sidebar hidden only the detail's 3 stands in "
            + "sight, and takes the key; shown beside it, the one nearer the keyboard takes it - with the "
            + "keyboard in neither, the first, and StateUI says the two stand as near.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
