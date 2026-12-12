import StateUI

/// The page's toolbar acts on the whole desk. Each panel owns its local toolbar.
struct StudioDesk: View {
    @State private var session: DeskSession
    @Environment(\.window) private var window
    @Environment(\.application) private var application

    init() {
        self.init(session: DeskSession())
    }

    init(address: String) {
        self.init(session: DeskSession(address: address))
    }

    init(session: DeskSession) {
        _session = State(wrappedValue: session)
    }

    var body: some View {
        let session = self.session
        Grid { SplitWorkspace(session: session) }
            .rows(.fill)
            .pageTitle("Studio")
            .toolbar {
                Button(session.word(.keep)) { session.keep() }.icon(.save)
                Button(session.word(.restoreLayout)) { session.restore() }.icon(.restore).isEnabled(session.kept != nil)
                Button(session.word(.reset)) { session.edit { $0.resetSizes() } }.icon(.refresh)
            }
            .toolbar(.bottom) {
                Label(session.statusItem, icon: .edit)
                    .id("studio.status.item")
                    .placement(at: .start)
                Text(session.statusDetail)
                    .id("studio.status.detail")
                    .placement(at: .end)
            }
            .onCreated {
                session.live = true
                window.title = "Studio"
                window.width = 1200
                window.height = 780
            }
            .onDestroying { session.live = false }
            .onChanged(session.layout) { session.persist() }
            .onLinkOpened(policy: .waitForPrevious) { address in
                if let mark = StudioAddress(reading: address) { try await session.open(mark, with: application) }
            }
    }
}
