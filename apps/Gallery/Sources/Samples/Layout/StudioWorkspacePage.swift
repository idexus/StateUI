import StateUI

// listing: StudioWorkspacePage
/// The Studio's whole workspace on a page of its own, pushed from its sample: its own layout over the notes the
/// gallery shares, the notes a link names, and Keep and Restore layout on the page's bar. A drag of an editor's words
/// takes a phone's keyboard down.
struct StudioWorkspacePage: View {
    @State private var documents = StudioDomainSample.StudioDocuments.shared
    @Environment(\.window) private var window
    @State private var layout = StudioDomainSample.studioLayout()
    @State private var shownLink: SplitBookmark<String>?
    @State private var kept: SplitLayoutArchive<StudioDomainSample.StudioItem>?

    var body: some View {
        // The workspace fills the page, its edge no farther from the page's than its dividers are wide; a page on
        // Windows names nothing above it.
        Grid { StudioDomainSample.workspace($layout, documents: documents, window: window) }
            .rows(.fill)
            .padding(4)
            #if APPKIT || UIKIT || ANDROID || GTK || WEB
            .galleryPage("Workspace")
            #endif
            .toolbar {
                ToolbarGroup {
                    ToolbarButton("Keep layout").onClicked { kept = layout.archive() }
                    ToolbarButton("Restore layout").isEnabled(kept != nil).onClicked {
                        if let kept { try layout.unarchive(kept) }
                    }
                }
            }
            // A link the window could not open beside this one: its notes show here - one that came before this page
            // stood, as it is made, and one that comes while it stands. Each arrangement keeps its own selection, so
            // the first turn - a tall room measured after the page was made - shows the linked notes in the other one.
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
}
// listing: end
