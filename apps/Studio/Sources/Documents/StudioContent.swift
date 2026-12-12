import StateUI

struct StudioContent: View {
    let session: DeskSession
    let item: DeskItem
    let opening: OpeningID

    var body: some View {
        switch item {
        case .source(let file), .preview(let file):
            let document = session.documents[file]
            TextEditor(document.$text)
                .isReadOnly(item == .preview(file) || document.locked)
                .accessibilityLabel(session.title(item))
                .accessibilityIdentifier("studio.editor.\(opening.number)")
        case .tool(let tool):
            VStack {
                Image(tool.icon).width(28).height(28)
                Text(session.title(.tool(tool)))
            }
            .spacing(8)
            .horizontalAlignment(.center)
            .verticalAlignment(.center)
        }
    }
}
