// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitDividerStyle {
    /// The quiet color of a look at rest.
    private static let quiet = Color(light: Color(hex: 0x000000, opacity: 0.3), dark: Color(hex: 0xFFFFFF, opacity: 0.35))

    /// The look's drawing inside a divider in `context`: none for a line at rest, where the platform's line stands.
    /// Design: docs/design/host/layout.md#the-standard-looks
    @MainActor
    func drawing(_ context: SplitDividerContext) -> [Node] {
        // A divider's focus alone lights nothing: the keyboard reaching it is no hand on it.
        let lit = context.isHovered || context.isResizing || context.isDropTarget
        let across = context.orientation == .vertical
        let color = lit ? Color.accent : Self.quiet
        let opacity: Double = lit || context.isRevealed ? 1 : 0
        switch self {
        case .line:
            guard lit else { return [] }
            // Along the divider's whole length, centered across it.
            let line = Rectangle().fill(.accent)
            return [across
                ? line.width(2).horizontalAlignment(.center).verticalAlignment(.fill).node
                : line.height(2).horizontalAlignment(.fill).verticalAlignment(.center).node]
        case .capsule:
            let scale = DividedElementContract.lookScale
            let length = (context.isDropTarget ? 48 : 24) * scale, breadth = 3 * scale
            return [Capsule().fill(color).width(across ? breadth : length).height(across ? length : breadth).opacity(opacity)
                .horizontalAlignment(.center).verticalAlignment(.center).node]
        case .dots:
            let size = 2 * DividedElementContract.lookScale
            let dots = (0..<3).map { _ in Ellipse().fill(color).width(size).height(size).node }
            var stack = across ? VStack().spacing(size) : HStack().spacing(size)
            stack.node.children = dots
            return [stack.opacity(opacity).horizontalAlignment(.center).verticalAlignment(.center).node]
        }
    }
}
