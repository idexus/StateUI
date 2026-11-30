// The menu that slides in from the side.

import StateUI

// listing: MenuPage
/// The gallery's sidebar - and it is an ordinary page.
///
/// That is the whole point of it. Some rows and a line at the bottom. A row
/// is a view with a tap on it that writes state. There is no menu vocabulary
/// to learn: what can go in the pane is whatever can go on a page, and what a
/// row does is whatever a handler can do.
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
        ImageSource(light: "stateui_mark_violet.png", dark: "stateui_mark_violet_dark.png")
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
        // The rows run under the bars, the first and the last stopping clear
        // of them.
        Grid {
            ScrollView {
                rows
            }
        }
        .ignoresSafeArea(.all)
        .pageTitle("StateUI")
        .pageIcon(Self.mark)
        // The line about what this is stands at the menu's foot, and the rows
        // scroll under it.
        .bottomView {
            ZStack {
                footer
                WindowPhaseLog(log: log)
            }
        }
    }

    /// Home, one row per group, the row that is not always listed, and the one
    /// row that goes nowhere fixed: it opens a sample chosen at random.
    private var rows: some View {
        VStack {
            MenuRow("Home") { nav.open(.home) }
                .icon(ImageSource(light: "nav_home.png", dark: "nav_home_dark.png"))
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
                    .icon(ImageSource(light: "nav_hidden.png", dark: "nav_hidden_dark.png"))
                    .current(nav.showing(.hidden))
            }

            // A row with no fixed place to go: it pushes a sample chosen at
            // random. It needs no type of its own: the same view, with a
            // different handler.
            MenuRow("Surprise me") { nav.surprise(from: catalog, on: device) }
                .icon(ImageSource(light: "nav_surprise.png", dark: "nav_surprise_dark.png"))
        }
        // Clear of the pane's edges, so the current row's fill stands inside it.
        .padding(horizontal: 10, vertical: 8)
    }

    /// What is underneath: the platform and form factor the host answered before the first render, the
    /// architecture compiled in, and the StateUI release it is built on.
    private var footer: some View {
        Text(
            "native: \(device.info.platform) (\(device.info.architecture)) · \(device.info.formFactor)"
                + "\nStateUI \(application.info.libraryVersion)")
            .fontSize(11)
            .textColor(Palette.subtle)
            .horizontalTextAlignment(.center)
            #if UIKIT
            // Above the home indicator's strip, which stands under it: none
            // of its own beneath.
            .padding(start: 12, top: 8, end: 12, bottom: 0)   // listing: keep
            #else
            .padding(horizontal: 12, vertical: 8)   // listing: keep
            #endif
    }
}
// listing: end
