import StateUI

@MainActor final class DeskSession {
    @State var layout: DeskLayout
    @State var kept: DeskLayout?
    @State var narrow = false
    @State private var lastArchive: String
    let localization = Localization(StudioCatalog.self)
    let documents: StudioDocuments
    let savesOnExit: Bool
    var live = true

    init(address: String? = nil, documents: StudioDocuments = .shared) {
        self.documents = documents
        savesOnExit = address == nil
        let archive = State(wrappedValue: "", persistentKey: PersistentKey<String>("studio.lastWorkspace"))
        _lastArchive = archive
        let saved = address == nil ? DeskLayout(archive: archive.wrappedValue, over: .initial()) : nil
        let opened = address.flatMap(StudioAddress.init(reading:))
        _layout = State(wrappedValue: opened?.newDesk() ?? saved ?? .initial())
    }

    func edit(_ edit: (inout DeskLayout) -> Void) {
        var next = layout
        edit(&next)
        if next != layout { layout = next }
    }

    func measured(_ size: Rect, keyboardCover: Bool = false) {
        guard size.width > 0, size.height > 0 else { return }
        let variant = size.width == size.height ? layout.variant : size.width > size.height ? .landscape : .portrait
        if variant != layout.variant && !keyboardCover { edit { $0.show(variant) } }
        let min = minimum(of: layout.current.root)
        let needsOne = layout.current.groups.count > 1 && (size.width < min.width || size.height < min.height)
        if narrow != needsOne { narrow = needsOne }
    }

    func minimum(of id: Int) -> Size {
        guard let node = layout.current.nodes[id] else { return .zero }
        switch node.content {
        case .group:
            return Size(width: node.region == .editors ? 192 : 128, height: 96)
        case .split(let axis, let parts):
            let children = parts.map(minimum)
            let space = Double(max(0, parts.count - 1)) * 6
            return axis == .row
                ? Size(width: children.reduce(space) { $0 + $1.width }, height: children.map(\.height).max() ?? 0)
                : Size(width: children.map(\.width).max() ?? 0, height: children.reduce(space) { $0 + $1.height })
        }
    }

    func keep() { kept = layout }
    func restore() { if let kept { edit { $0.restore(kept) } } }

    func persist() {
        guard savesOnExit else { return }
        let archive = layout.archive
        if archive != lastArchive { lastArchive = archive }
    }

    func askToClose(_ source: DeskSource, window: WindowSession) async {
        await close(source) { files in
            let names = files.map(\.title).joined(separator: ", ")
            let title = localization.resolvedLanguage == .polish ? "Zapisać zmiany w \(names)?" : "Save the changes to \(names)?"
            return try? await window.chooseAction(title, among: [CloseChoice.save, .discard],
                                                   caption: { self.word($0 == .save ? .save : .discard) })
        }
    }

    enum CloseChoice: Equatable { case save, discard }

    func close(_ source: DeskSource, choosing answer: ([NoteFile]) async -> CloseChoice?) async {
        guard let ticket = layout.closeTicket(source) else { return }
        let remaining = layout.openings.filter { !ticket.ids.contains($0.key) }.values
        let dirty = NoteFile.allCases.filter { file in
            documents[file].dirty && ticket.ids.contains { layout.openings[$0] == .source(file) } && !remaining.contains(.source(file))
        }
        if !dirty.isEmpty {
            guard let choice = await answer(dirty) else { return }
            if choice == .save { for file in dirty { documents[file].save() } }
        }
        guard live else { return }
        edit { _ = $0.close(ticket) }
    }

    func open(_ address: StudioAddress, with application: ApplicationSession) async throws {
        do { try await application.openWindow(.studioNotes, value: address.url) }
        catch WindowError.unsupported { edit { address.show(in: &$0) } }
    }
}
