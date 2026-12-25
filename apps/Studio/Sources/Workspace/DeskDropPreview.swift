import StateUI

/// A second description of the candidate's geometry. Only the destination is
/// painted. Its branches use the same split sizes and bounds as the live desk.
struct DeskDropPreview: View {
    let session: DeskSession
    let layout: DeskLayout
    let group: Int
    let geometry: DeskGeometry

    var body: some View {
        let tree = layout.current
        preview(session.narrow ? group : tree.root)
            .accessibilityPresence(.hiddenWithContents)
    }

    private func preview(_ id: Int) -> AnyView {
        let tree = layout.current
        if let selected = tree.maximized[id], selected != id { return preview(selected) }
        guard let node = tree.nodes[id] else { return AnyView(ZStack()) }
        switch node.content {
        case .group:
            return AnyView(ZStack {
                footprint(of: node)
                if id == group {
                    Rectangle().fill(Color.accent.opacity(0.25)).accessibilityIdentifier("studio.drop.preview")
                }
            }.clipsContent(true))
        case .split(let axis, let parts):
            let sizes = State(wrappedValue: node.sizes)
            return AnyView(SplitView(axis.orientation, layout: sizes.projectedValue) {
                ForEach(parts, id: \.self) { part in
                    DeskPaneSizing.child(preview(part), node: tree.nodes[part]!, axis: axis)
                }
            }.dividerStyle(.dots).dividerThickness(6))
        }
    }

    /// Automatic slots measure the candidate's tabs and tool content. The sizing child sits outside
    /// the clipped panel and takes no input. Documents have proportional slots and mount no second editor.
    private func footprint(of panel: DeskNode) -> some View {
        let source = panel.selected.flatMap { session.layout.current.group(of: $0)?.id }
        let height = geometry.headers[panel.id]?.height ?? source.flatMap { geometry.headers[$0]?.height }
        return Layout([0]) { _ in
            Grid {
                HStack {
                    if panel.tabs.isEmpty {
                        Text(session.title(panel.region))
                    } else {
                        HStack {
                            ForEach(panel.tabs, id: \.number) { id in
                                session.tabButton(layout.openings[id]!) {}
                            }
                        }.spacing(DeskHeader.tabSpacing)
                    }
                    Menu {
                    } label: {
                        Label(session.word(.menu), icon: .more)
                    }
                    .panelMenuFace()
                }
                .spacing(0)
                .minimumHeight(height ?? 0)
                if let selected = panel.selected, let item = layout.openings[selected], case .tool = item {
                    StudioContent(session: session, item: item, opening: selected).gridRow(1)
                } else if panel.selected == nil {
                    Button(panel.region == .editors ? session.word(.openReadme) : session.word(.openFiles)) {}.gridRow(1)
                }
            }
            .rows(.automatic, .fill)
            .padding(DeskPanel.inset)
            .isEnabled(false)
            .ignoresInput(true)
            .clipsContent(true)
            .accessibilityPresence(.hiddenWithContents)
        } placements: { context in
            [.measureOnly]
        }
        .measure { context in
            context.subviews[0].sizeThatFits(width: context.proposal.width, height: context.proposal.height)
        }
    }

}
