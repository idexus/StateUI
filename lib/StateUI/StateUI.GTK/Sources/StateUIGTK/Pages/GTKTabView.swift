// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A TabView: a `GtkStack` of its tabs, selected by a bar of tabs - each its caption and its picture - which stands beneath
/// the header bar of the frame the tabbed view stands in.
/// Design: docs/design/platforms/gtk/pages.md#tabs
@MainActor
final class GTKTabView: GTKLayoutView {
    /// Which tab the view shows, by the host layer's rule.
    private(set) var selection = TabSelection()

    /// What the view does when the user selects a tab, handed the one it showed and the one it shows.
    var onSelection: ((_ previous: Int, _ selected: Int) -> Void)?

    /// The bar of tabs its frame shows beneath its header bar.
    let switcher = GTKTabBarView(floats: false)

    private let stack = GTKWidgetView { gtk_stack_new() }
    private var tabs: [GTKView] = []
    private var shown: [ShownChoice] = []

    override init() {
        super.init()
        stack.placingLayout = self
        setChildren([stack])
        switcher.onSelectionChanged = { [weak self] index in self?.selectByUser(index) }
        connectNotify(UnsafeMutableRawPointer(stack.widget), "visible-child", number: number) { _, _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKTabView)?.visibleChildMoved() }
        }
    }

    /// The tab the view shows among its tabs (`TabSelection.shown(among:)`); nil while it has none.
    var shownIndex: Int? { selection.shown(among: tabs.count) }

    /// The tabs: each a view of the stack, named as its title, in the tree's order - the stack adds a page last
    /// alone, so from the first tab out of its place each is taken off and added again in turn.
    @discardableResult
    override func setItems(_ items: [GTKLayoutChild]) -> Bool {
        let views = items.map(\.view)
        guard views.count != tabs.count || !zip(views, tabs).allSatisfy({ $0 === $1 }) else { return false }

        ProgramWrite.perform {
            for gone in tabs where !views.contains(where: { $0 === gone }) {
                gtk_stack_remove(stack.widget.opaque, gone.widget)
            }
            let standing = tabs.filter { tab in views.contains { $0 === tab } }
            let first = zip(views, standing).enumerated().first { $0.element.0 !== $0.element.1 }?.offset ?? standing.count
            for moved in standing[first...] { gtk_stack_remove(stack.widget.opaque, moved.widget) }
            for (index, view) in views.enumerated() where index >= first {
                view.placingLayout = nil
                gtk_stack_add_titled(stack.widget.opaque, view.widget, "tab\(view.number)", title(at: index))
            }
            tabs = views
            showSelected()
        }
        invalidateMeasurements()
        return true
    }

    /// Names the tabs and shows the one the tree asks for among `elements`, where the user has not selected another
    /// since; answers the tab shown instead of one the tree named that went, to tell it.
    @discardableResult
    func show(_ shown: [ShownChoice], requested: Int?, among elements: [ElementID]) -> Int? {
        self.shown = shown
        for (index, view) in tabs.enumerated() {
            guard let page = gtk_stack_get_page(stack.widget.opaque, view.widget) else { continue }
            gtk_stack_page_set_title(page, title(at: index))
        }
        let asked = selection.ask(requested, among: elements)
        if asked.changed {
            ProgramWrite.perform { showSelected() }
        }
        markSelected()
        return asked.tell
    }

    private func title(at index: Int) -> String {
        shown.indices.contains(index) ? shown[index].words : ""
    }

    /// The bar shows the tabs, and the one the view shows selected.
    private func markSelected() {
        switcher.setOptions(shown, selectedIndex: shownIndex ?? -1, writeSelection: true)
    }

    private func showSelected() {
        guard let shownIndex else { return }
        gtk_stack_set_visible_child(stack.widget.opaque, tabs[shownIndex].widget)
    }

    /// The stack shows another tab: the user selected it.
    private func visibleChildMoved() {
        guard !ProgramWrite.isWriting, let shown = gtk_stack_get_visible_child(stack.widget.opaque),
              let index = tabs.firstIndex(where: { $0.widget == shown }),
              let previous = selection.select(index, of: tabs.count)
        else { return }

        markSelected()
        onSelection?(previous, index)
    }

    /// Shows the tab the user chose on the bar.
    func selectByUser(_ index: Int) {
        guard tabs.indices.contains(index) else { return }
        gtk_stack_set_visible_child(stack.widget.opaque, tabs[index].widget)
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        stack.measure(width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        stack.layout(bounds)
    }

    override func detach() {
        super.detach()
        onSelection = nil
    }
}
