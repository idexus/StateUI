import StateUI

// listing: ToolbarLayerPage
/// A page the toolbar's layers push: its own actions on the bar while it is shown, and a way one page deeper.
///
/// Its actions stand nearer the title than the gallery's, which keep their place at the edge; going back takes them
/// away with the page, and the bar stands as it stood before the push.
struct ToolbarLayerPage: View {

    /// How deep it stands, from 1.
    let depth: Int

    /// The stack this page is on, which "Deeper" pushes onto.
    @Binding var path: [Route]

    /// How many times this page's Share was pressed.
    @State private var shared = 0

    var body: some View {
        VStack {
            Text("Layer \(depth)")
                .fontSize(28)
                .fontWeight(.bold)

            Text("Shared \(shared) time(s)")
                .fontSize(14)
                .textColor(Palette.subtle)

            Text("Go back and this page's actions leave with it.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
        .padding(24)
        .toolbar {
            ToolbarGroup {
                Button("Share") { shared += 1 }
                    .id("layer.share")
                    .accessibilityIdentifier("layer.share")

                Button("Deeper") { path.append(.layer(depth + 1)) }
                    .id("layer.deeper")
                    .accessibilityIdentifier("layer.deeper")
            }
        }
        .galleryPage("Layer \(depth)")
    }
}
// listing: end
