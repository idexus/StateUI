// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A TabView: the selected tab's page over a row of tabs along the bottom, the host's `StateUITabs`.
/// Design: docs/design/platforms/android/pages.md#tabs
@MainActor
final class AndroidTabView: AndroidLayoutView {
    /// One tab as its row shows it.
    struct Tab: Equatable {
        var title: String
        var picture: HostPicture?
    }

    /// The row's tabs and colors, as the tree says them.
    struct Row: Equatable {
        var tabs: [Tab] = []
        var background: MemberValue?
        var color: MemberValue?
        var selectedColor: MemberValue?
    }

    /// Which tab the view shows, by the host layer's rule.
    private(set) var selection = TabSelection()

    /// What the view does when the user selects a tab, handed the one it showed and the one it shows.
    var onSelection: ((_ previous: Int, _ selected: Int) -> Void)?

    private let row = AndroidTabsView()
    private var shownRow = Row()
    /// The tab the row marks; -1 for none.
    private(set) var markedTab = -1

    override init() {
        super.init()
        row.onSelectionChanged = { [weak self] index in self?.selectByUser(index) }
    }

    override func heldViews() -> [AndroidView] {
        (selectedItem.map { [$0.view] } ?? []) + [row]
    }

    /// Shows `row` and the tab the tree asks for among `elements`, where the user has not selected another since;
    /// answers the tab shown instead of one the tree named that went, to tell it.
    /// Design: docs/design/host/pages.md#tabs
    @discardableResult
    func show(_ row: Row, requested: Int?, among elements: [ElementID]) -> Int? {
        let asked = selection.ask(requested, among: elements)
        if asked.changed {
            holdChildren()
            invalidateMeasurements()
        }
        let selected = selection.shown(among: row.tabs.count) ?? -1
        guard row != shownRow || selected != markedTab else { return asked.tell }

        shownRow = row
        markedTab = selected
        self.row.show(row, selected: selected)
        return asked.tell
    }

    /// The user selected a tab: it shows, and the view says so.
    func selectByUser(_ index: Int) {
        guard let previous = selection.select(index, of: items.count) else { return }

        markedTab = index
        holdChildren()
        invalidateMeasurements()
        row.show(shownRow, selected: index)
        onSelection?(previous, index)
    }

    private var selectedItem: AndroidLayoutChild? {
        selection.shown(among: items.count).map { items[$0] }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        let row = rowHeight(width: width)
        let page = SingleChildArithmetic.size(of: selectedItem, width: width, height: RowEdge.pageHeight(in: height, row: row))
        return RowEdge.size(page: page, row: row)
    }

    /// The row across the bottom, the selected tab's page over the rest (`RowEdge`).
    override func arrange(in bounds: Rect) {
        // The row reaches under what stands over the bottom, its tabs clear of it; the page takes the rest.
        let (rowInsets, pageInsets) = roomInsets.overABarAtTheBottom
        row.pad(rowInsets)
        let (rowRoom, room) = RowEdge.bottom.split(bounds, row: rowHeight(width: bounds.width))
        row.layout(rowRoom)
        guard let page = selectedItem else { return }

        (page.view as? AndroidLayoutView)?.roomInsets = pageInsets
        page.view.layout(SingleChildArithmetic.place(of: page, in: room, direction: direction))
    }

    private func rowHeight(width: Double?) -> Double {
        let widthSpec = width.map {
            AndroidViewConstants.spec(AndroidViewConstants.exactly, AndroidPixels.size($0, density: density))
        } ?? AndroidViewConstants.unspecified
        return Double(row.measure(width: widthSpec, height: AndroidViewConstants.unspecified).height) / density
    }

    override func detach() {
        super.detach()
        onSelection = nil
    }
}
