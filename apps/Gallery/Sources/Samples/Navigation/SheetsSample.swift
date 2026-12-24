import StateUI

/// Pages presented in a sheet: a stack whose pages put their actions on the sheet's bar - at its start and its end,
/// in a group, with a menu, a setting and the overflow - tabs, each a stack with actions of its own, and a page with no
/// stack, its actions at its foot.
struct SheetsSample: SampleContent {
    static let id = "sheets"
    static let title = "Sheets"
    static let summary = "A stack in a sheet with its bar's actions, tabs in a sheet, and a page with a bar at its foot."

    var examples: [Example] { [Example(StackInASheet()), Example(TabsInASheet()), Example(PageInASheet())] }
}

/// A stack presented in a sheet, its pages' actions on the sheet's bar.
private struct StackInASheet: ExampleContent {
    // listing: StackInASheet
    @State private var presented = false
    @State private var said = "Nothing done yet."

    var body: some View {
        VStack {
            Text("Present the sheet, press its actions and push a page.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Button("Present the stack") { presented = true }
                .accessibilityIdentifier("sheets.stack")
                .alignment(horizontal: .center)
                .sheet(isPresented: $presented) {
                    DraftSheet(said: $said)
                }

            Text(said)
                .font(.monospaced.size(13))
                .textColor(Palette.accent)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("A stack in a sheet brings its bar, and each page puts its actions there as it would in a window: "
            + "Undo at the start, Save and Add as one group at the end, the pin a setting, Delete in the "
            + "overflow, beside the sheet's close button. A pushed page brings its own; Help, the stack's own, "
            + "stands on every page.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

// listing: StackInASheet
/// A draft's stack in a sheet: the bar's actions are its pages', and Help is
/// the stack's own, on every page it shows.
private struct DraftSheet: View {
    @Binding var said: String
    @State private var path: [Int] = []
    @State private var pinned = false

    var body: some View {
        NavigationStack($path) {
            VStack {
                Text(said)
                Text(pinned ? "Pinned" : "Not pinned")
                    .textColor(Palette.subtle)
                Button("Push a page") { path.append(path.count + 1) }
                    .accessibilityIdentifier("sheets.push")
            }
            .spacing(16)
            .padding(24)
            .galleryPage("Draft")
            .toolbar {
                Button("Undo") { said = "Undone." }
                    .id("sheet.undo")
                    .placement(at: .start)

                ToolbarGroup {
                    Button("Save") { said = "Saved." }
                        .id("sheet.save")
                        .menu {
                            Button("Save a copy") { said = "Saved a copy." }
                                .id("sheet.saveCopy")
                        }

                    Button {
                        said = "Added."
                    } label: {
                        Label("Add", icon: "menu_duplicate.png")
                    }
                    .id("sheet.add")
                }

                Toggle(isOn: $pinned) { Label("Pin", icon: "menu_star_on.png") }
                    .offIcon("menu_star.png")
                    .id("sheet.pin")

                Button("Delete") { said = "Deleted." }
                    .id("sheet.delete")
                    .placement(at: .overflow)
                    .role(.destructive)
            }
        } destination: { number in
            Text("Page \(number)")
                .padding(24)
                .galleryPage("Page \(number)")
                .toolbar {
                    Button("Share") { said = "Shared page \(number)." }
                        .id("sheet.share")
                }
        }
        // The stack's own action, on the bar of every page it shows.
        .toolbar {
            Button("Help") { said = "Help for every page." }
                .id("sheet.help")
        }
    }
}
// listing: end

/// Tabs presented in a sheet, each tab a stack with its bar's actions.
private struct TabsInASheet: ExampleContent {
    // listing: TabsInASheet
    @State private var presented = false
    @State private var bound = true
    @State private var said = "Nothing done yet."

    var body: some View {
        VStack {
            Text("Present the tabs, change and swap them, press each tab's actions and close Drafts while it shows.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Toggle("Bind the selection", isOn: $bound)
                .accessibilityIdentifier("sheets.bound")

            Button("Present the tabs") { presented = true }
                .accessibilityIdentifier("sheets.tabs")
                .alignment(horizontal: .center)
                .sheet(isPresented: $presented) {
                    MailSheet(said: $said, bound: bound)
                }

            Text(said)
                .font(.monospaced.size(13))
                .textColor(Palette.accent)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Each tab is a stack of its own: its bar, its actions and its pushed pages stay with it as the tabs "
            + "change, and the sheet's close button stands on every tab's bar. A tab closed while it shows leaves "
            + "the other shown, and the selection follows it; swapped, the tab shown stays shown.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

// listing: TabsInASheet
/// A mailbox's tabs in a sheet, each a stack.
private struct MailSheet: View {
    enum Tab: Hashable, CaseIterable { case inbox, drafts }

    @Binding var said: String
    let bound: Bool
    @State private var tab: Tab = .inbox
    @State private var offered = Tab.allCases
    @State private var inbox: [Int] = []
    @State private var drafts: [Int] = []

    var body: some View {
        if bound {
            tabs.selection($tab)
                // Heard after the tab the user chose is written: never for one the code selects.
                .onSelectionChanged { said = "Opened the \(tab) tab." }
        } else {
            // Unbound, the tab view keeps the tab the user chose itself - swapped too.
            tabs.onSelectionChanged { said = "Opened another tab." }
        }
    }

    private var tabs: TabView<Tab> {
        TabView(offered) { tab in
            switch tab {
            case .inbox:
                NavigationStack($inbox) {
                    page("Inbox", path: $inbox)
                        .toolbar {
                            Button("Refresh") { said = "Refreshed the inbox." }
                                .id("tabs.refresh")
                        }
                } destination: { number in
                    Text("Message \(number)").padding(24).galleryPage("Message \(number)")
                }
                .pageTitle("Inbox")
                .pageIcon("tab_pages.png")

            case .drafts:
                NavigationStack($drafts) {
                    page("Drafts", path: $drafts)
                        .toolbar {
                            ToolbarGroup {
                                Button {
                                    said = "Started a draft."
                                } label: {
                                    Label("New", icon: "menu_duplicate.png")
                                }
                                    .id("tabs.new")
                                Button("Send all") { said = "Sent every draft." }
                                    .id("tabs.send")
                            }
                        }
                } destination: { number in
                    Text("Draft \(number)").padding(24).galleryPage("Draft \(number)")
                }
                .pageTitle("Drafts")
                .pageIcon("tab_code.png")
            }
        }
    }

    private func closeOrOpenDrafts() {
        if let index = offered.firstIndex(of: .drafts) { offered.remove(at: index) } else { offered.append(.drafts) }
    }

    /// A tab's first page: its name, a button pushing a page onto its stack and one closing or opening Drafts.
    private func page(_ name: String, path: Binding<[Int]>) -> some View {
        VStack {
            Text(said)
            if bound { Text("The selection holds \(tab).") }
            Button("Push a page") { path.wrappedValue.append(path.wrappedValue.count + 1) }
                .accessibilityIdentifier("tabs.push.\(name.lowercased())")
            // Closed while it shows, Drafts leaves Inbox shown and the selection follows: nobody chose a tab, so
            // `onSelectionChanged` stays silent.
            Button(offered.contains(.drafts) ? "Close Drafts" : "Open Drafts", action: closeOrOpenDrafts)
                .accessibilityIdentifier("tabs.drafts.\(name.lowercased())")
            // Moved, the tab shown stays shown at its new place.
            Button("Swap the tabs") { offered.reverse() }
                .accessibilityIdentifier("tabs.swap.\(name.lowercased())")
        }
        .spacing(16)
        .padding(24)
        .galleryPage(name)
    }
}
// listing: end

/// A page presented in a sheet with no stack: its actions on the bar at its foot.
private struct PageInASheet: ExampleContent {
    // listing: PageInASheet
    @State private var presented = false
    @State private var said = "Nothing done yet."

    var body: some View {
        VStack {
            Text("Present the page and answer at its foot.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Button("Present the page") { presented = true }
                .accessibilityIdentifier("sheets.page")
                .alignment(horizontal: .center)
                .sheet(isPresented: $presented) {
                    Text("Keep this draft?")
                        .padding(24)
                        .galleryPage("Draft")
                        .toolbar(.bottom) {
                            Button("Discard") { answer("Discarded.") }
                                .id("page.discard")
                                .placement(at: .start)
                            Button("Keep") { answer("Kept.") }
                                .id("page.keep")
                        }
                }

            Text(said)
                .font(.monospaced.size(13))
                .textColor(Palette.accent)
        }
        .spacing(12)
    }

    private func answer(_ words: String) {
        said = words
        presented = false
    }
    // listing: end

    var notes: (any View)? {
        Text("A page needs no stack for the bar at its foot. The bar at a sheet's top comes with a stack alone, "
            + "as in the examples above.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
