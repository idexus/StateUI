// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Builds content for the selected width range. Give the container a width independent of that content.
///
///     Adaptive(by: ByWidth(false).from(480, true)) { wide in
///         Text(wide ? "Show forecast" : "Forecast")
///     }
///
/// The first positive layout width selects the initial content. Within a range, resizing alone
/// does not rebuild the content. Use width rules directly on a grid when only the cells change.
public struct Adaptive<Variant: Equatable & Sendable>: View {
    private let rule: ByWidth<Variant>
    private let build: (Variant) -> [Node]
    @State private var choice = WidthChoice<Variant>()

    /// Passes the local choice to the content builder. The same builder path keeps its identity.
    public init<Content: Views>(by rule: ByWidth<Variant>, @ViewBuilder content: @escaping (Variant) -> Content) {
        self.rule = rule
        build = { content($0).nodes }
    }

    /// The content for this container's last positive layout width.
    public var body: some View {
        Grid { BuiltViews(nodes: choice.selected.map(build) ?? []) }
            .samples(\.layoutFrame.width) { width in choice.select(rule, at: width) }
            .onChanged(rule) { choice.select(rule, at: choice.width) }
    }
}

@MainActor private final class WidthChoice<Variant: Equatable & Sendable> {
    var width = 0.0
    @State var selected: Variant?

    func select(_ rule: ByWidth<Variant>, at width: Double) {
        guard width.isFinite, width > 0 else { return }
        self.width = width
        let value = rule.value(at: width)
        if value != selected { selected = value }
    }
}
