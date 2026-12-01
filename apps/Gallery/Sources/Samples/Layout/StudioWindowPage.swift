import StateUI

/// A window of notes opened on their own: a layout of its own - its own openings, editors and selections - over the
/// notes the gallery shares, so its words are the same as in the window it was opened from.
struct StudioWindowPage: View {
    @State private var layout: SplitLayout<StudioDomainSample.StudioItem>

    init(address: String) {
        let notes = StudioDomainSample.StudioLink.notes(in: address) ?? []
        _layout = State(wrappedValue: SplitLayout(regions: .region(
            "notes", title: "Notes", accepting: .document, content: .group(notes.map { .source($0) }))))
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
