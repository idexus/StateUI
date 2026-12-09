// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The look a bar's own buttons wear where a host draws the bar itself - the way back, a sidebar view's sidebar
/// toggle, More, a sheet's close: each stands as a lone item does, in the box the look of its bar's groups gives
/// it (`.toolbarGroup`), under the look of its bar's actions (`.toolbarButton`) - in the state the user puts it in.
/// They are no element, so the host asks as the user moves over them, and StateUI orders the states as everywhere.
/// Design: docs/design/views/styles.md#a-bars-own-buttons
@_spi(Host) public enum BarOwnButtons {
    /// The values the two looks say on the bar at `edge`, each with its states that hold laid over its own - the
    /// button's over the group's box - each theme picked.
    @MainActor
    public static func look(pressed: Bool, hovered: Bool, edge: ToolbarEdge) -> [PropertyKey: MemberValue] {
        let facts = ControlStateRules.Facts(pressed: pressed, hovered: hovered)
        let box = [BorderElementContract.shape.token, BorderElementContract.stroke.token,
                   BorderElementContract.lineWidth.token, BackgroundElementContract.background.token]
        var group = Node(contract: ToolbarGroupContract.self), button = Node(contract: ToolbarButtonContract.self)
        group.barStanding = BarStanding(author: ToolbarGroupContract.nodeType, edge: edge)
        button.barStanding = BarStanding(author: ButtonContract.nodeType, edge: edge)
        let boxed = resolved(group, facts).filter { box.contains($0.key) }
        return boxed.merging(resolved(button, facts)) { _, button in button }
    }

    /// The values `node` takes from its style in the state `facts` say, each theme picked.
    @MainActor
    private static func resolved(_ node: Node, _ facts: ControlStateRules.Facts) -> [PropertyKey: MemberValue] {
        let node = styled(node, with: Renderer.shared.differ.styles)
        let holding = ControlStateRules.holding(node.declaredStates, facts: facts)
        return ControlStateRules.resolved(node.properties, states: node.controlStates, holding: holding)
            .mapValues { $0.isThemed ? $0.resolvingTheme() : $0 }
    }
}
