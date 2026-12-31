// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Builds content for a local layout variant. Choose by one independent dimension or by both.
///
///     let count = Thresholds(6).from(640, 8)
///     Adaptive(byWidth: count) { hours in
///         Text("Forecast for the next \(hours) hours")
///     }
///
/// Resizing within a variant does not by itself rebuild the content. Use a grid rule
/// when only the tracks or cell positions change.
public struct Adaptive<Variant: Equatable & Sendable>: View {
    private let axes: Orientations
    private let select: (Size) -> Variant
    private let build: (Variant) -> [Node]
    @State private var choice = LayoutChoice<Variant>()

    /// Chooses from the local width. The parent must supply the width. The content can determine the height.
    public init<Content: Views>(byWidth rule: Thresholds<Variant>, @ViewBuilder content: @escaping (Variant) -> Content) {
        axes = .horizontal
        select = { rule.value(at: $0.width) }
        build = { content($0).nodes }
    }

    /// Chooses from the local height. The parent must supply the height. The content can determine the width.
    public init<Content: Views>(byHeight rule: Thresholds<Variant>, @ViewBuilder content: @escaping (Variant) -> Content) {
        axes = .vertical
        select = { rule.value(at: $0.height) }
        build = { content($0).nodes }
    }

    /// Chooses from both local dimensions. Give the view a width and height independent of its content.
    /// The selector receives a positive size. Keep it free of side effects.
    public init<Content: Views>(select: @escaping (Size) -> Variant, @ViewBuilder content: @escaping (Variant) -> Content) {
        axes = .all
        self.select = select
        build = { content($0).nodes }
    }

    /// The content for the last usable measurement. A missing required dimension delays the first build.
    public var body: some View {
        Grid { BuiltViews(nodes: choice.selected.map(build) ?? []) }
            .samples(\.layoutFrame) { frame in
                let size = Size(width: frame.width, height: frame.height)
                choice.size = size
                if let value = variant(in: size) {
                    choice.take(value)
                } else {
                    #if DEBUG
                    choice.reportMissingRoom(in: size, requiring: axes)
                    #endif
                }
            }
            .onChanged(choice.size.flatMap(variant)) {
                if let value = choice.size.flatMap(variant) { choice.take(value) }
            }
    }

    private func variant(in size: Size) -> Variant? {
        if axes.contains(.horizontal), !size.width.isFinite || size.width <= 0 { return nil }
        if axes.contains(.vertical), !size.height.isFinite || size.height <= 0 { return nil }
        return select(size)
    }
}

@MainActor private final class LayoutChoice<Variant: Equatable & Sendable> {
    var size: Size?
    @State var selected: Variant?

    func take(_ value: Variant) {
        if selected != value { selected = value }
    }

    #if DEBUG
    private var reported = false

    func reportMissingRoom(in size: Size, requiring axes: Orientations) {
        guard !reported, selected == nil, size.width > 0 || size.height > 0 else { return }
        reported = true
        let widthMissing = axes.contains(.horizontal) && !(size.width.isFinite && size.width > 0)
        let missing = widthMissing ? "width" : "height"
        let alternative = widthMissing ? "byHeight:" : "byWidth:"
        complain("Adaptive is waiting for a positive \(missing). Give it a \(missing) independent of its content, "
            + "or use Adaptive(\(alternative)) if only the other dimension matters.", code: .emptyViewport)
    }
    #endif
}
