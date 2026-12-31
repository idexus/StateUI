// The menu that slides in from the side.

import StateUI

// listing: MenuPage
/// The gallery's sidebar - and it is an ordinary page.
///
/// Each row writes the navigation state when tapped. The version and
/// device details share a bottom toolbar.
///
/// Its title and picture name the gallery where the platform's chrome names
/// an application over the sidebar.
struct MenuPage: View {
    /// The gallery's mark beside its name: none on Windows, where a mark on the
    /// title bar reads as a button; the violet one on Android's sidebar bar,
    /// which stands on the theme's light or dark ground.
    private static var mark: ImageSource {
        #if WINUI
        ""
        #elseif ANDROID
        "stateui_mark_violet.png"
        #else
        "stateui_mark.png"
        #endif
    }


    /// Everything the gallery shows - the rows are one per group.
    let catalog: Catalog

    /// Where the gallery is, so a row can move it and know whether it is the
    /// row the user is on.
    let nav: Navigation

    /// What the window has said about its life - written by the
    /// `WindowPhaseLog` this page holds, as the window's phase moves.
    let log: WindowLog

    /// Whether the row that is hidden by default is listed - the Sidebar view sample
    /// writes it, and here it is an `if` around the row.
    let listsHiddenRow: Bool

    /// The device's facts: which samples Surprise me draws from, and the line
    /// at the bottom.
    @Environment(\.device) private var device

    /// The StateUI release the line at the bottom names.
    @Environment(\.application) private var application

    var body: some View {
        ScrollView {
            ZStack {
                rows
                WindowPhaseLog(log: log)
            }
        }
        .ignoresSafeArea(.all)
        // Both columns use the platform's bottom bar and its safe area.
        .toolbar(.bottom) {
            Text("StateUI \(application.info.libraryVersion)")
                .placement(at: .start)
                .hidesWithSidebar(true)
            Text("\(device.info.platform) \(device.info.architecture) · \(device.info.formFactor)")
                .hidesWithSidebar(true)
        }
        .pageTitle("StateUI")
        .pageIcon(Self.mark)
    }

    /// Home, one row per group, the row that is not always listed, and the one
    /// row that goes nowhere fixed: it opens a sample chosen at random.
    private var rows: some View {
        VStack {
            MenuRow("Home") { nav.open(.home) }
                .icon("nav_home.png")
                .current(nav.showing(.home))

            // One row per group, built from the catalog - so a new group is a
            // line there rather than a change here.
            ForEach(catalog.groups, id: \.route) { group in
                MenuRow(group.title) { nav.openGroup(group.route) }
                    .icon(group.icon)
                    .current(nav.showingGroup(group.route))
            }

            // A row the menu lists only when it is told to. The page behind it
            // is reachable either way - `.hidden` is a value, and a value nobody
            // drew a row for is still a value. The list being a view, the answer
            // is an `if`.
            if listsHiddenRow {
                MenuRow("Not in the list") { nav.open(.hidden) }
                    .icon("nav_hidden.png")
                    .current(nav.showing(.hidden))
            }

            // A row with no fixed place to go: it pushes a sample chosen at
            // random. It needs no type of its own: the same view, with a
            // different handler.
            MenuRow("Surprise me") { nav.surprise(from: catalog, on: device) }
                .icon("nav_surprise.png")
        }
        // Clear of the pane's edges, so the current row's fill stands inside it.
        .padding(horizontal: 10, vertical: 8)
    }
}
// listing: end
