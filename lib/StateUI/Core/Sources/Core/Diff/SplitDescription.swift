// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A split's custom divider drawing and its bound panel sizes.
final class SplitDescription {
    let dividerDrawing: (@MainActor (SplitDividerContext) -> [Node])?
    let layout: Binding<SplitViewLayout>?

    init(dividerDrawing: (@MainActor (SplitDividerContext) -> [Node])? = nil, layout: Binding<SplitViewLayout>? = nil) {
        self.dividerDrawing = dividerDrawing
        self.layout = layout
    }
}
