import StateUI

struct DeskBranch: View {
    let session: DeskSession
    let id: Int
    let carry: LocalDrag<DeskSource>
    let geometry: DeskGeometry

    var body: AnyView {
        let layout = session.layout
        let graph = layout.current
        if let shown = graph.maximized[id], shown != id {
            return AnyView(DeskBranch(session: session, id: shown, carry: carry, geometry: geometry))
        }
        guard let node = graph.nodes[id] else { return AnyView(ZStack()) }
        switch node.content {
        case .group:
            return AnyView(DeskPanel(session: session, panel: node, carry: carry, geometry: geometry))
        case .split(let axis, let parts):
            let variant = layout.variant
            let sizes = session.$layout[dynamicMember: \DeskLayout.[sizesFor: id, in: variant, children: parts]]
            return AnyView(SplitView(axis.orientation, layout: sizes) {
                ForEach(parts, id: \.self) { part in
                    let view = DeskBranch(session: session, id: part, carry: carry, geometry: geometry)
                    return DeskPaneSizing.child(AnyView(view), node: graph.nodes[part]!, axis: axis)
                }
            }.dividerStyle(.dots).dividerThickness(6))
        }
    }
}
