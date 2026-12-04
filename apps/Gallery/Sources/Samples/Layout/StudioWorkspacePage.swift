import StateUI

// listing: StudioWorkspacePage
/// The Studio's whole workspace on a page of its own, pushed from its sample: its own layout - kept across launches -
/// over the notes the gallery shares, the notes a link names, and Keep layout, Restore layout and Reset sizes on the page's bar. A drag
/// of an editor's words takes a phone's keyboard down.
struct StudioWorkspacePage: View {
    @State private var documents = StudioDomainSample.StudioDocuments.shared
    @Environment(\.window) private var window
    @Environment(\.device) private var device
    // Kept across launches: it comes back as the user left it.
    @State(persistentKey: .studioWorkspace) private var layout = StudioDomainSample.studioLayout()
    @State private var shownLink: SplitBookmark<String>?
    @State private var kept: SplitLayout<StudioDomainSample.StudioItem>?

    var body: some View {
        // The workspace fills the page under its bar, its other edges as far from the page's as its dividers are
        // wide - on macOS the room the system leaves around its sidebar; a page on Windows names nothing above it.
        Grid { StudioDomainSample.workspace($layout, documents: documents, window: window, on: device.info.formFactor) }
            .rows(.fill)
            .padding(start: margin, top: topMargin, end: margin, bottom: margin)
            #if APPKIT || UIKIT || ANDROID || GTK || WEB
            .galleryPage("Workspace")
            #endif
            .toolbar {
                ControlGroup {
                    ToolbarButton("Keep layout").onClicked { kept = layout }
                    ToolbarButton("Restore layout").isEnabled(kept != nil).onClicked {
                        if let kept { layout = kept }
                    }
                    ToolbarButton("Reset sizes").onClicked { resetSizes() }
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

    /// The room between the workspace and the page's edges, the dividers' own: the room the gallery writes, else the
    /// platform's dots' - 4, half as much again on a phone or a tablet.
    private var margin: Double {
        #if APPKIT
        8
        #elseif GTK || WINUI || UIKIT || WEB
        StudioDomainSample.dividerRoom(on: device.info.formFactor)
        #else
        device.info.formFactor == .phone || device.info.formFactor == .tablet ? 6 : 4
        #endif
    }

    /// The room above the workspace: none under a bar, the margin where the page names nothing above it.
    private var topMargin: Double {
        #if WINUI
        margin
        #else
        0
        #endif
    }

    /// Every divider back where the layout declares it: those between the regions, then those in each region, in
    /// one write.
    private func resetSizes() {
        var branches: [SplitNodeID] = []
        func betweenRegions(_ tree: SplitRegionTreeView) {
            guard case let .branch(id, _, children) = tree else { return }
            branches.append(id)
            children.forEach(betweenRegions)
        }
        func inRegion(_ tree: SplitTreeView) {
            guard case let .branch(id, _, children) = tree else { return }
            branches.append(id)
            children.forEach(inRegion)
        }
        betweenRegions(layout.regionTree)
        layout.regions.compactMap(layout.tree(in:)).forEach(inRegion)
        var edited = layout
        for branch in branches { try? edited.resetSize(branch) }
        if edited.revision != layout.revision { layout = edited }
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

extension PersistentKey where Value == SplitLayout<StudioDomainSample.StudioItem> {
    /// The Studio's workspace page: its layout, kept across launches.
    static let studioWorkspace = PersistentKey("dev.stateui.gallery.studioWorkspace")
}
