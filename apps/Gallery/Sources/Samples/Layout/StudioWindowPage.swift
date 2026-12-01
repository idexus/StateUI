import StateUI

/// A window of notes opened on their own: a layout of its own - its own openings, editors and selections - over the
/// notes the gallery shares, so its words are the same as in the window it was opened from.
struct StudioWindowPage: View {
    @State private var layout: SplitLayout<StudioDomainSample.StudioItem>

    init(address: String) {
        _layout = State(wrappedValue: Self.layout(opening: address))
    }

    /// The notes `address` names, each a new tab, in their panels as the link carries them; an empty panel for a link
    /// to a file the editor does not know.
    static func layout(opening address: String) -> SplitLayout<StudioDomainSample.StudioItem> {
        var layout = SplitLayout<StudioDomainSample.StudioItem>(regions: .region(
            "notes", title: "Notes", accepting: .document, content: .group([])))
        if let notes = layout.region(named: "notes"), let mark = StudioDomainSample.StudioLink.bookmark(in: address) {
            _ = try? layout.open(mark, in: notes, resolving: StudioDomainSample.StudioLink.item)
        }
        return layout
    }

    var body: some View {
        SplitWorkspace($layout) { tab in
            SplitTab(tab.item.title) {
                StudioDomainSample.StudioTabBody(item: tab.item, documents: .shared)
            }
        }
        .panelShape(.roundedRectangle(12))
        .onCloseRequested { request in
            // The words are the gallery's: a note not saved stays open here too.
            request.items.allSatisfy { item in
                guard case .source(let id) = item else { return true }
                return StudioDomainSample.StudioDocuments.shared[id]?.isDirty != true
            }
        }
    }
}
