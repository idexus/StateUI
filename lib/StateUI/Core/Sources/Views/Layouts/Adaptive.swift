// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Builds content for the selected layout variant. Give the container a width independent of that content.
///
///     Adaptive(by: ByWidth(false).from(480, true)) { wide in
///         Text(wide ? "Show forecast" : "Forecast")
///     }
///
/// The first positive layout width selects the initial content. Within a range, resizing alone
/// does not rebuild the content. Use width rules directly on a grid when only the cells change.
public struct Adaptive<Variant: Equatable & Sendable>: View {
    private let select: (Size) -> Variant?
    private let build: (Variant) -> [Node]
    @State private var choice = LayoutChoice<Variant>()

    /// Passes the local width choice to the content builder. The same builder path keeps its identity.
    public init<Content: Views>(by rule: ByWidth<Variant>, @ViewBuilder content: @escaping (Variant) -> Content) {
        select = { rule.value(at: $0.width) }
        build = { content($0).nodes }
    }

    /// Chooses from the local width and height. Both must be positive and independent of the content.
    /// Keep the selector pure. A resize rebuilds the content only when the chosen value changes.
    public init<Content: Views>(select: @escaping (Size) -> Variant, @ViewBuilder content: @escaping (Variant) -> Content) {
        self.select = { $0.height.isFinite && $0.height > 0 ? select($0) : nil }
        build = { content($0).nodes }
    }

    /// The content for this container's last usable size.
    public var body: some View {
        Grid { BuiltViews(nodes: choice.selected.map(build) ?? []) }
            .samples(\.layoutFrame) { frame in
                guard frame.width.isFinite, frame.width > 0 else { return }
                let size = Size(width: frame.width, height: frame.height)
                guard let value = select(size) else { return }
                choice.size = size
                choice.take(value)
            }
            .onChanged(choice.size.flatMap(select)) {
                if let value = choice.size.flatMap(select) { choice.take(value) }
            }
    }
}

@MainActor private final class LayoutChoice<Variant: Equatable & Sendable> {
    var size: Size?
    @State var selected: Variant?

    func take(_ value: Variant) {
        if selected != value { selected = value }
    }
}
