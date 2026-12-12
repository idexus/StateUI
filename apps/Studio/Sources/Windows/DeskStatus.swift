import StateUI

extension DeskSession {
    private var activeItem: DeskItem? {
        layout.current.nodes[layout.current.active]?.selected.flatMap { layout.openings[$0] }
    }

    var statusItem: String {
        activeItem.map(title) ?? title(layout.current.nodes[layout.current.active]?.region)
    }

    var statusDetail: String {
        switch activeItem {
        case .source(let file):
            let note = documents[file]
            if note.dirty { return word(.dirty) }
            return note.locked ? word(.locked) : word(.saved)
        case .preview: return word(.previewStatus)
        case .tool: return word(.tool)
        case nil: return word(.empty)
        }
    }
}
