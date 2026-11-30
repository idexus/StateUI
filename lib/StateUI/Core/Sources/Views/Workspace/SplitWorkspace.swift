// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Presents a workspace layout: each group as a panel with its tabs over the selected tab's content, and a divider
/// between neighboring panels the user can move.
///
///     @State private var layout = SplitLayout<Note>(.columns(.group([.readme]), .group([.todo])))
///
///     var body: some View {
///         SplitWorkspace($layout) { tab in
///             SplitTab(tab.item.title) { Text(tab.item.title) }
///         }
///         .panelShape(.roundedRectangle(12))
///     }
///
/// Moving a divider records the new sizes in the layout, with one write when the user lets go.
/// Design: docs/design/host/workspace.md
public struct SplitWorkspace<Item: SplitItem, Content: Views>: View {
    // State first. Design: docs/design/views/composition.md#state-declared-first
    @State private var memory = SplitWorkspaceMemory()
    private let layout: Binding<SplitLayout<Item>>
    private let tab: @MainActor (SplitTabContext<Item>) -> SplitTab<Content>
    private var shape: @MainActor () -> BoxShape = { .rectangle }
    private var thickness: @MainActor () -> Double = { 8 }
    private var appearance: (@MainActor (SplitDividerContext) -> [Node])?

    /// A workspace presenting the layout in `state`, which describes each opening's tab and content with `tab`.
    public init(_ state: Binding<SplitLayout<Item>>,
                tab: @escaping @MainActor (SplitTabContext<Item>) -> SplitTab<Content>) {
        layout = state
        self.tab = tab
    }

    /// The outline of every group's panel: its header, local tools and content.
    public func panelShape(_ shape: BoxShape) -> Self {
        var copy = self
        copy.shape = { shape }
        return copy
    }

    /// The outline of every group's panel from a state; a change describes the panels again.
    public func panelShape(_ state: Binding<BoxShape>) -> Self {
        var copy = self
        copy.shape = { state.wrappedValue }
        return copy
    }

    /// The space between neighboring panels in logical units, which the dividers take.
    public func dividerThickness(_ value: Double) -> Self {
        precondition(value.isFinite && value >= 0, "A divider's thickness must be finite and nonnegative.")
        var copy = self
        copy.thickness = { value }
        return copy
    }

    /// The space between neighboring panels from a state; a change lays the panels out again.
    public func dividerThickness(_ state: Binding<Double>) -> Self {
        var copy = self
        copy.thickness = {
            let value = state.wrappedValue
            precondition(value.isFinite && value >= 0, "A divider's thickness must be finite and nonnegative.")
            return value
        }
        return copy
    }

    /// Supplies the appearance inside each divider, as `SplitView.divider(_:)` does.
    public func divider<Drawing: Views>(
        @ViewBuilder _ appearance: @escaping @MainActor (SplitDividerContext) -> Drawing
    ) -> Self {
        var copy = self
        copy.appearance = { appearance($0).nodes }
        return copy
    }

    /// The element holding every place of the layout.
    public var body: some View {
        let model = layout.wrappedValue
        let shape = self.shape(), thickness = self.thickness()
        let groups = model.allGroups
        memory.show(groups.compactMap { model.selected(in: $0) }, open: Set(model.tabOrder))
        var places: [Node] = []
        for group in groups.sorted(by: { $0.rawValue < $1.rawValue }) {
            places.append(SplitPanel(shape: shape).node.identified(SplitPlace.frame(group)))
        }
        let contexts = Dictionary(uniqueKeysWithValues: model.openTabs.map { ($0.id, $0) })
        let regionOf = model.groupRegions
        for opening in model.tabOrder where memory.shown.contains(opening) {
            guard let context = contexts[opening] else { continue }
            let descriptor = tab(context)
            places.append(ZStack { descriptor.content() }.node.identified(SplitPlace.content(opening)))
        }
        for group in groups.sorted(by: { $0.rawValue < $1.rawValue }) {
            let titles = model.tabIDs(in: group).compactMap { contexts[$0] }.map { (tab($0).title, $0.id == model.selected(in: group)) }
            let region = regionOf[group].flatMap { model.regionTitles[$0] } ?? ""
            places.append(SplitGroupHeader(titles: titles, placeholder: region).node.identified(SplitPlace.header(group)))
        }
        for (branch, after, direction) in model.boundaries.sorted(by: { ($0.0.rawValue, $0.1.rawValue) < ($1.0.rawValue, $1.1.rawValue) }) {
            let divider = SplitDivider(after: nil, direction: direction, thickness: thickness, drivenThickness: nil,
                                       appearance: appearance)
            places.append(divider.node.identified(SplitPlace.divider(branch, after: after)))
        }
        var element = WorkspaceElement()
        element.node.children = places
        let inset = shape.panelInset
        element.node.workspaceArrangement = { place in
            SplitWorkspaceArrangement(root: model.workspaceTree(place), dividerThickness: thickness, inset: inset)
        }
        let binding = layout
        element.node.addHandler(SplitWorkspaceContract.branchResized) { change in
            _ = try? binding.editSplitLayout(origin: .user) { try $0.adjust(change) }
        }
        return element
    }

    private struct WorkspaceElement: ElementView {
        var node = Node(contract: SplitWorkspaceContract.self)
    }
}

private extension Node {
    func identified(_ place: SplitPlace) -> Node {
        var copy = self
        copy.identify(place)
        return copy
    }
}

private extension BoxShape {
    // A square content corner stays inside a rounded panel's outline.
    var panelInset: Double {
        switch self {
        case .rectangle: 1
        case .roundedRectangle(let radius): (max(0, radius) * 0.3).rounded(.up) + 1
        case .ellipse, .capsule: 8
        }
    }
}
