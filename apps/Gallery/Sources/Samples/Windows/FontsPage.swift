import StateUI

/// The families on offer, each set in itself: the page of the window the
/// galleries choose their font in, a window OF THEIR SCENE. It closes with
/// that scene, may step aside for another, and changes what every gallery
/// window shows. See `MultiWindowSample`.
struct FontsPage: View {
    /// The gallery's look - the one its scene offers every window of it.
    @Environment private var appearance: SessionAppearance

    /// The window this is the page of - what it is called, and how big.
    @Environment(\.window) private var window

    /// Families every desktop this gallery runs on has; empty is the
    /// platform's own.
    static let families = ["", "Georgia", "Courier New", "Trebuchet MS"]

    var body: some View {
        VStack {
            Text("The font this gallery's preview is set in.")
                .textColor(Palette.subtle)

            ForEach(FontsPage.families) { family in
                let name = family.isEmpty ? "The platform's own" : family

                return Button(appearance.font == family ? "✓  \(name)" : name) { appearance.font = family }
                    .font(.family(family.isEmpty ? .system : "\(family)"))
            }

            // The window closes itself, through its own session.
            Button("Done", policy: .ignoreWhileRunning) { try await window.close() }
                .alignment(horizontal: .end)
        }
        .spacing(10)
        .padding(16)
        .pageTitle("Fonts")
        .onCreated {
            window.title = "Fonts"
            window.width = 320
            window.height = 380
            window.minimumWidth = 260
            window.minimumHeight = 260
        }
    }
}
