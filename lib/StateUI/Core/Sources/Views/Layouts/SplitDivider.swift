// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A divider's private reader; a change to its presentation only describes this branch again.
struct SplitDivider: View {
    @State private var reported: SplitDividerContext?
    let after: ElementID?
    let direction: Orientation
    let thickness: Double
    let drivenThickness: StateAttachment?
    let appearance: ((SplitDividerContext) -> [Node])?

    init(after: ElementID?, direction: Orientation, thickness: Double, drivenThickness: StateAttachment?,
         appearance: ((SplitDividerContext) -> [Node])?) {
        self.after = after
        self.direction = direction
        self.thickness = thickness
        self.drivenThickness = drivenThickness
        self.appearance = appearance
    }

    var body: some View {
        var holder = DividerElement(after: after)
            .onEvent(FocusElementContract.isFocusedChanged) { _ in }
            .onKeyPressed(direction == .vertical ? [.leftArrow, .rightArrow, .home, .end, .escape] : [.upArrow, .downArrow, .home, .end, .escape]) { _ in }

        if let appearance {
            let current = reported.flatMap { $0.orientation == direction ? $0 : nil } ??
                SplitDividerContext(orientation: direction, isHovered: false, isFocused: false, isResizing: false,
                                    isRevealed: true, isDropTarget: false, isAdjustable: false)
            // A drawing of nothing leaves the platform's line standing, as no drawing does.
            let drawn = appearance(current)
            var drawing = ZStack()
            drawing.node.children = drawn
            let decoration = drawing
                .clipsContent(true)
                .ignoresInput(true)
                .accessibilityPresence(.hiddenWithContents)
            var clipped = direction == .vertical
                ? decoration.width(thickness).horizontalAlignment(.center)
                : decoration.height(thickness).verticalAlignment(.center)
            if let drivenThickness {
                clipped.node.driven[direction == .vertical ? VisualElementContract.width.token : VisualElementContract.height.token] = drivenThickness
            }
            holder.node.children = drawn.isEmpty ? [] : [clipped.node]
            holder = holder.onEvent(SplitDividerContract.contextChanged) { context in
                if context.orientation == direction && reported != context { reported = context }
            }
        }
        return holder
    }

    private struct DividerElement: ElementView, FocusElement {
        var node: Node

        init(after: ElementID?) {
            node = Node(contract: SplitDividerContract.self)
            if let after { node.write(SplitDividerContract.after, after) }
        }
    }
}
