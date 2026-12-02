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
    @State private var dropping: SplitDrop?
    @Environment(\.application) private var application
    private let layout: Binding<SplitLayout<Item>>
    private let tab: @MainActor (SplitTabContext<Item>) -> SplitTab<Content>
    private var shape: @MainActor () -> BoxShape = { .rectangle }
    private var thickness: @MainActor () -> Double = { 8 }
    private var appearance: (@MainActor (SplitDividerContext) -> [Node])?
    private var empty: (@MainActor (SplitGroupContext<Item>) -> [Node])?
    private var tools: (@MainActor (SplitGroupContext<Item>) -> [Node])?
    private var closePolicy: (@MainActor (SplitCloseRequest<Item>) async -> Bool)?
    private var address: (@MainActor (SplitSelection<Item>) -> String?)?
    private var written = WrittenOnView()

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

    /// The space between neighboring panels in logical units, which the dividers take; 8 unless set. It is the
    /// workspace's own setting, which no style sets.
    public func dividerThickness(_ value: Double) -> Self {
        precondition(value.isFinite && value >= 0, "A divider's thickness must be finite and nonnegative.")
        var copy = self
        copy.thickness = { value }
        return copy
    }

    /// The space between neighboring panels from a state; a change describes the workspace again and lays its
    /// panels out anew, with no movement of its own.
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

    /// What the panel of an empty group shows below its header, such as a button opening content its region accepts.
    ///
    ///     .emptyPanel { group in
    ///         Button("Open README.md").onClicked { try layout.open(.readme, at: .group(group.id)) }
    ///     }
    public func emptyPanel<Shown: Views>(@ViewBuilder _ content: @escaping @MainActor (SplitGroupContext<Item>) -> Shown) -> Self {
        var copy = self
        copy.empty = { content($0).nodes }
        return copy
    }

    /// The controls at the end of each group's header, acting on that group. The context names the group and its
    /// selected tab, so the tools can follow the tab the panel shows.
    ///
    ///     .panelToolbar { group in
    ///         if group.selected != nil { Button("Save").onClicked { save(group.selected) } }
    ///     }
    ///
    /// A control's `.id` is its own within its group, so two panels can each have a "save".
    public func panelToolbar<Tools: Views>(@ViewBuilder _ content: @escaping @MainActor (SplitGroupContext<Item>) -> Tools) -> Self {
        var copy = self
        copy.tools = { content($0).nodes }
        return copy
    }

    /// Answers each close the user asks for - a tab, or a panel with all its tabs - before anything closes: true
    /// closes, false keeps. The answer may wait for the user; one that comes after the tab moved to another panel, the
    /// panel's tabs changed or the layout was restored closes nothing. With none, a close the user asks for closes.
    ///
    ///     .onCloseRequested { request in
    ///         request.items.allSatisfy { !documents.isDirty($0) }
    ///     }
    ///
    /// A program's own `layout.close` is a decision already taken and asks nothing.
    public func onCloseRequested(_ policy: @escaping @MainActor (SplitCloseRequest<Item>) async -> Bool) -> Self {
        var copy = self
        copy.closePolicy = policy
        return copy
    }

    /// The address that opens a tab's or a panel's items elsewhere - another window, another application - which
    /// each panel's `…` menu offers as Open separately; nil where a selection has none. Opening it leaves the tab, its
    /// identity and its unsaved words where they are: what the address opens makes openings of its own.
    ///
    ///     .externalAddress { selection in
    ///         selection.single.map { "notes://note/\($0.number)" }
    ///     }
    public func externalAddress(_ make: @escaping @MainActor (SplitSelection<Item>) -> String?) -> Self {
        var copy = self
        copy.address = make
        return copy
    }

    /// Asks `policy` before the user's close of `source` takes `binding`'s layout; the answer closes only what still
    /// stands as it was asked about, while the workspace whose `memory` asked stands.
    /// Design: docs/design/core/workspace.md#a-close-asked
    private static func requestClose(_ source: SplitSource, in binding: Binding<SplitLayout<Item>>,
                                     policy: (@MainActor (SplitCloseRequest<Item>) async -> Bool)?,
                                     asker memory: SplitWorkspaceMemory) {
        let model = binding.wrappedValue
        guard let ticket = model.closeTicket(for: source) else { return }
        guard let policy else {
            _ = try? binding.editSplitLayout(origin: .user) { try $0.close(ticket) }
            return
        }
        let request = SplitCloseRequest(source: source, tabs: ticket.tabs, items: ticket.tabs.compactMap { model.items[$0] })
        Task { @MainActor [weak memory] in
            guard await policy(request), memory != nil else { return }
            _ = try? binding.editSplitLayout(origin: .user) { try $0.close(ticket) }
        }
    }

    /// The element holding every place of the layout.
    public var body: some View {
        let model = layout.wrappedValue
        let binding = layout
        memory.show(model.allGroups.compactMap { model.selected(in: $0) }, open: Set(model.tabOrder))
        let places = SplitWorkspacePlaces(
            model: model, tab: tab, shape: shape(), thickness: thickness(), appearance: appearance, empty: empty,
            tools: tools, address: address, shown: memory.shown, dropping: dropping,
            perform: { [closePolicy, application, memory] action in
                if case .close(let source) = action {
                    Self.requestClose(source, in: binding, policy: closePolicy, asker: memory)
                } else if case .openSeparately(let address) = action {
                    // The platform opens it; whatever it answers, the source stands as it was.
                    Task { @MainActor in _ = try? await application.launch(address) }
                } else {
                    _ = try? binding.editSplitLayout(origin: .user) { try action.apply(to: &$0) }
                }
            })
        var element = WorkspaceElement()
        element.node.children = places.nodes()
        element.node.split = SplitDescription(dividerDrawing: element.node.split?.dividerDrawing, arrangement: places.arrangement)
        element.node.addHandler(SplitWorkspaceContract.branchResized) { change in
            _ = try? binding.editSplitLayout(origin: .user) { try $0.adjust(change) }
        }
        element.node.addHandler(SplitWorkspaceContract.focusEntered) { group in
            _ = try? binding.editSplitLayout(origin: .user) { try $0.activate(group) }
        }
        element.node.addHandler(SplitWorkspaceContract.variantChanged) { wanted in
            binding.showSplitVariant(wanted)
        }
        let carried = $dropping
        element.node.addHandler(SplitWorkspaceContract.dropTargetChanged) { drop in
            if carried.wrappedValue != drop { carried.wrappedValue = drop }
        }
        // Escape returns the maximization holding the active group, else the last one; with none it is no key of the
        // workspace's. Design: docs/design/core/workspace.md#maximizing
        if let restored = model.maximizationToRestore() {
            element = element.onKeyPressed([.escape]) { _ in
                _ = try? binding.editSplitLayout(origin: .user) { try $0.restore(restored) }
            }
        }
        element.node.addHandler(SplitWorkspaceContract.dropped) { drop in
            if carried.wrappedValue != nil { carried.wrappedValue = nil }
            _ = try? binding.editSplitLayout(origin: .user) { try $0.move(drop.source, to: drop.target) }
        }
        return element
    }

    private struct WorkspaceElement: ElementView, KeyboardElement {
        var node = Node(contract: SplitWorkspaceContract.self)
    }
}

extension SplitWorkspace: SplitWorkspaceProperties {
    /// The room between each panel's header and its content from a state: the host follows a change, describing
    /// no panel again.
    public func headerSpacing(_ state: Binding<Double>) -> Self {
        twin(SplitWorkspaceContract.headerSpacing, by: state)
    }
}

extension SplitWorkspace {
    /// What every view's modifiers give back: the workspace itself, so its own modifiers come after any of theirs.
    public typealias Modified = Self

    /// The placeholder its body is built under, with what every view's modifiers wrote on it. Assigning to it does
    /// nothing.
    public var node: Node {
        get { written.node(of: self) }
        set {}
    }

    /// A copy with one more modifier written on it.
    public func modified(_ change: (inout Node) -> Void) -> Self {
        var copy = self
        copy.written.write(change, on: Self.self)
        return copy
    }
}
