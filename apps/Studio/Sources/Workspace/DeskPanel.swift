import StateUI

struct DeskPanel: View {
    static let inset = Insets(3)
    let session: DeskSession
    let panel: DeskNode
    let carry: LocalDrag<DeskSource>
    let geometry: DeskGeometry

    var body: some View {
        Grid {
            Grid {
                if let selected = panel.selected, let item = session.layout.openings[selected] {
                    StudioContent(session: session, item: item, opening: selected).id(selected)
                } else {
                    Button(panel.region == .editors ? session.word(.openReadme) : session.word(.openFiles)) {
                        session.edit { $0.open(panel.region == .editors ? .source(.readme) : .tool(.files), at: .panel(panel.id)) }
                    }
                }
            }
            .rows(.fill)
            .safeAreaInset(edge: .top, spacing: 0) { DeskHeader(session: session, panel: panel, carry: carry, geometry: geometry) }
        }
        .rows(.fill)
        .padding(Self.inset)
        .stroke(Color.gray.opacity(0.45))
        .lineWidth(1)
        .shape(.roundedRectangle(9))
        .clipsContent(true)
        .onFocusWithinChanged { inside in
            if inside { session.edit { $0.activate(panel.id) } }
        }
        .onFrameChanged(in: .global) { geometry.panels[panel.id] = $0 }
        .accessibilityIdentifier("studio.panel.\(panel.id)")
    }
}

extension DeskSession {
    func name(_ panel: DeskNode) -> String {
        [title(panel.region), panel.selected.flatMap { layout.openings[$0].map(title) }].compactMap { $0 }.joined(separator: " · ")
    }
}
