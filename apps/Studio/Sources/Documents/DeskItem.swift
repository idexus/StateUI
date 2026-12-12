import StateUI

enum NoteFile: String, CaseIterable {
    case readme, todo
    var title: String { self == .readme ? "README.md" : "TODO.md" }
    var sample: String {
        switch self {
        case .readme: "# Studio\n\nA workspace for notes.\n\nEdit this document, then open a preview beside it."
        case .todo: "# Tasks\n\n- Review the workspace\n- Save the changes"
        }
    }
}

enum StudioTool: String, CaseIterable {
    case files = "Files", search = "Search", calendar = "Calendar", clock = "Clock", tasks = "Tasks", alerts = "Alerts"
    var icon: ImageSource {
        switch self {
        case .files: .copy
        case .search: .search
        case .calendar: .calendar
        case .clock: .clock
        case .tasks: .checkmark
        case .alerts: .warning
        }
    }
}

enum DeskItem: Hashable {
    case source(NoteFile), preview(NoteFile), tool(StudioTool)
    var isDocument: Bool {
        if case .tool = self { return false }
        return true
    }
    var token: String {
        switch self {
        case .source(let file): "s-" + file.rawValue
        case .preview(let file): "p-" + file.rawValue
        case .tool(let tool): "t-" + tool.rawValue
        }
    }
    init?(token: String) {
        let value = String(token.dropFirst(2))
        if token.hasPrefix("s-"), let file = NoteFile(rawValue: value) { self = .source(file) }
        else if token.hasPrefix("p-"), let file = NoteFile(rawValue: value) { self = .preview(file) }
        else if token.hasPrefix("t-"), let tool = StudioTool(rawValue: value) { self = .tool(tool) }
        else { return nil }
    }
}

@MainActor final class StudioNote {
    @State var text: String
    @State var locked = false
    @State private(set) var saved: String
    init(_ file: NoteFile) {
        let saved = State(wrappedValue: file.sample, persistentKey: PersistentKey("studio.note." + file.rawValue))
        _saved = saved
        _text = State(wrappedValue: saved.wrappedValue)
    }
    var dirty: Bool { text != saved }
    func save() { saved = text }
    func revert() { text = saved }
}

@MainActor final class StudioDocuments {
    static let shared = StudioDocuments()
    private let notes = Dictionary(uniqueKeysWithValues: NoteFile.allCases.map { ($0, StudioNote($0)) })
    subscript(_ file: NoteFile) -> StudioNote { notes[file]! }
    func saveAll() { for note in notes.values { note.save() } }
}
