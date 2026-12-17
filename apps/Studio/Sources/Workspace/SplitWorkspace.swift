import StateUI

/// Studio's workspace uses the public split and identity rules for every branch.
struct SplitWorkspace: View {
    @Environment(\.window) private var window
    let session: DeskSession
    @State private var carry = LocalDrag<DeskSource>()
    @State private var geometry = DeskGeometry()

    var body: some View {
        let layout = session.layout
        let graph = layout.current
        let root = session.narrow ? graph.active : graph.root
        let carry = self.carry
        let geometry = self.geometry
        return ZStack {
            DeskBranch(session: session, id: root, carry: carry, geometry: geometry)
            if let preview = geometry.preview {
                DeskDropPreview(session: session, layout: preview.layout, group: preview.group, geometry: geometry)
                    .ignoresInput(true)
            }
        }
        .onFrameChanged(in: .global) { frame in
            geometry.surface = frame
            session.measured(frame, keyboardCover: window.isOnScreenKeyboardVisible)
        }
        .onChanged(layout) { geometry.discardClosedParts(of: layout) }
        .onChanged(window.isOnScreenKeyboardVisible) {
            session.measured(geometry.surface, keyboardCover: window.isOnScreenKeyboardVisible)
        }
        .onLocalDrop(in: carry, proposing: { drop in
            geometry.proposal(drop.value, phase: drop.phase, at: drop.at, direction: drop.layoutDirection, session: session)
        }, preview: geometry.$preview) { session.layout = $0.layout }
        .onKeyPressed(graph.maximized.isEmpty ? [] : [.escape]) { _ in session.edit { $0.restoreMaximized() } }
        .identityScope(keeping: layout.openingIDs)
        .accessibilityIdentifier("studio.workspace")
    }
}
