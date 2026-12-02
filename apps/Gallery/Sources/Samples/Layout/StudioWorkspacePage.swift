import StateUI

/// The Studio's whole workspace on a page of its own, pushed from its sample: its own layout over the notes the
/// gallery shares, the notes a link names, Keep and Restore layout, and Done.
struct StudioWorkspacePage: View {
    // listing: StudioWorkspacePage
    @State private var documents = StudioDomainSample.StudioDocuments.shared
    @Environment(\.window) private var window
    @State private var layout = StudioDomainSample.studioLayout()
    @State private var shownLink: SplitBookmark<String>?
    @State private var kept: SplitLayoutArchive<StudioDomainSample.StudioItem>?

    var body: some View {
        Grid {
            // On a phone the buttons go on onto a second line.
            HStack {
                Button("Keep layout").onClicked { kept = layout.archive() }
                Button("Restore layout").isEnabled(kept != nil).onClicked {
                    if let kept { try layout.unarchive(kept) }
                }
                // An editor's Return starts a new line and nothing here scrolls: on a phone the keyboard goes down
                // by this.
                Button("Done").onClicked(policy: .ignoreWhileRunning) { _ = try await window.hideOnScreenKeyboard() }
            }
            .spacing(12)
            .wraps(true)
            .lineSpacing(8)
            StudioDomainSample.workspace($layout, documents: documents, window: window)
                .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(8)
        .padding(16)
        .galleryPage("Workspace")
        // A link the window could not open beside this one: its notes show here - one that came before this page
        // stood, as it is made, and one that comes while it stands. Each arrangement keeps its own selection, so the
        // first turn - a tall room measured after the page was made - shows the linked notes in the other one too.
        .onCreated { takeLinked() }
        .onChanged(documents.linked) { takeLinked() }
        .onChanged(layout.variant) {
            if let shownLink { show(shownLink) }
            shownLink = nil
        }
    }

    private func takeLinked() {
        guard let linked = documents.linked else { return }
        shownLink = linked
        show(linked)
        documents.linked = nil
    }

    /// Shows a link's notes in their order, then the one its panel showed.
    private func show(_ link: SplitBookmark<String>) {
        let notes = $layout
        StudioDomainSample.show(link.resources.compactMap(StudioDomainSample.StudioLink.item), in: notes)
        StudioDomainSample.show(link.selectedResources.compactMap(StudioDomainSample.StudioLink.item), in: notes)
    }
    // listing: end
}
