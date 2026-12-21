import StateUI

/// Notices laid over the window: one the window declares, standing over every page, one this page declares, going
/// with it - both under a sheet - and one a sheet declares, over that sheet.
struct WindowOverlaySample: SampleContent, ExampleContent {
    // listing: WindowOverlaySample
    /// Where the gallery is: the window's notice is its state.
    let nav: Navigation

    /// Whether this page's own notice stands over the window.
    @State private var onThisPage = false

    /// Whether the sheet laying a notice of its own shows.
    @State private var sheetShown = false
    // listing: end

    static let id = "windowOverlay"
    static let title = "Window overlay"
    static let summary = "Lay a notice over the window, then open another page or a sheet."

    static var code: String { Listings.joined("MainPage.overlays", "WindowOverlaySample") }

    var notes: (any View)? { nil }

    // listing: WindowOverlaySample
    var body: some View {
        VStack {
            switchRow(nav.$windowNotice, "Over every page", id: "window.overlay")
            switchRow($onThisPage, "Over this page", id: "window.overlay.page")
            Button("Open a sheet") { sheetShown = true }
                .accessibilityIdentifier("window.overlay.sheet")
        }
        .spacing(10)
        .overlays {
            if onThisPage {
                WindowNotice(words: "Over this page", shown: $onThisPage)
                    .alignment(vertical: .bottom)
            }
        }
        .sheet(isPresented: $sheetShown) {
            NoticedSheet(shown: $sheetShown)
        }
    }

    /// A switch and what it says, told apart for scripts by `id`.
    private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
        Toggle(words, isOn: value).kind(.switch)
            .accessibilityIdentifier(id)
    }
    // listing: end
}

// listing: WindowOverlaySample
/// A sheet laying a notice of its own over itself, over the window's notices.
struct NoticedSheet: View {
    /// Whether the sheet shows: its Close button closes it, on a touch screen with no key to.
    @Binding var shown: Bool

    @State private var noticed = true

    var body: some View {
        VStack {
            Toggle("Over this sheet", isOn: $noticed).kind(.switch)
                .accessibilityIdentifier("window.overlay.sheet.notice")
            Button("Close") { shown = false }
                .accessibilityIdentifier("window.overlay.sheet.close")
        }
        .spacing(16)
        .alignment(horizontal: .center, vertical: .center)
        .overlays {
            if noticed {
                WindowNotice(words: "Over this sheet", shown: $noticed)
            }
        }
    }
}

/// A notice laid over the window or a sheet: a line with its own way out, at the top unless it says otherwise.
struct WindowNotice: View {
    let words: String

    /// Whether it stands; its button takes it away.
    @Binding var shown: Bool

    var body: some View {
        HStack {
            Text(words)
                .textColor(.white)
                .alignment(vertical: .center)
            Button("Dismiss") { shown = false }
                .accessibilityIdentifier("window.overlay.dismiss")
        }
        .spacing(12)
        .padding(horizontal: 16, vertical: 8)
        .background(Palette.accent)
        .shape(.roundedRectangle(10))
        .margin(12)
        .alignment(horizontal: .center, vertical: .top)
    }
}
// listing: end
