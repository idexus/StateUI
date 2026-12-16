import StateUI

/// A sidebar page shown beside or over the detail of the window.
struct SidebarViewSample: SampleContent, ExampleContent {
    // listing: SidebarViewSample
    /// Where the gallery is: this sample opens and closes the menu, and sends
    /// the user to the section the menu does not always list.
    let nav: Navigation
    // listing: end

    static let id = "sidebarview"
    static let title = "SidebarView"
    static let summary = "The menu you are looking at is a page, and every row in it is a view."

    static var code: String { Listings.joined("MainPage.split", "MenuPage", "SidebarViewSample") }

    // listing: SidebarViewSample
    var body: some View {
        VStack {
            Text("Open the menu - every row in it a view - and narrow the window to lay it over the page.")
                .font(.size(14))

            SwitchRow("Menu open", nav.$menuOpen)
                .alignment(horizontal: .center)

            SwitchRow("Menu button", nav.$showsMenuButton)
                .alignment(horizontal: .center)

            // Where the platform places the menu for the room, as the split
            // view writes it.
            Text(nav.menuOverlays ? "The menu lies over the page" : "The menu stands beside the page")
                .font(.size(14))
                .alignment(horizontal: .center)

            HStack {
                Toggle(nav.$listsHiddenRow).kind(.switch)
                    .accessibilityIdentifier("sidebarview.hiddenRow")
                    .accessibilityLabel("Show the row that is not in the list")

                Text(nav.listsHiddenRow
                    ? "The menu lists \"Not in the list\""
                    : "The menu does not list it")
                    .font(.size(14))
                    .alignment(vertical: .center)
            }
            .spacing(10)

            Button("Go there anyway") { nav.open(.hidden) }
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The pane is an ordinary page. Every row is a view whose action writes "
                + "where the gallery goes - closing the menu where it lies over the page, "
                + "which `.sidebarOverlays(into: $menuOverlays)` says - and a row the app does not "
                + "want is an `if` around it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`.showsSidebar($menuOpen)` is two-way. The native host adapts the pane; "
                + "when it keeps both sides visible, the binding settles on `true`.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`.showsSidebarToggle` takes the menu's button off the bar - a value from "
                + "the path, `path.isEmpty`, keeps it to the root. Without it, where no swipe "
                + "opens the menu, the switch above is the way in.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("What the pane stands on beside the page, and while it slides over it, "
                + "is the sidebar view's: `.sidebarBackground` and `.sidebarOverlayBackground`, "
                + "which the Appearance sample chooses.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
