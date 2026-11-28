// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A TabView: the chosen tab's page over a row of tabs along the bottom, the host's `StateUITabs`.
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
        var chosenColor: MemberValue?
    }

    /// Which tab the view shows, by the host layer's rule.
    private(set) var choice = TabChoice()

    /// What the view does when the user chooses a tab, handed the one it showed and the one it shows.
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

    /// Shows `row` and the tab the tree asks for, where the user has not chosen another since.
    /// Design: docs/design/host/pages.md#tabs
    func show(_ row: Row, requested: Int?) {
        if choice.request(requested) {
            holdChildren()
            invalidateMeasurements()
        }
        let chosen = choice.shown(among: row.tabs.count) ?? -1
        guard row != shownRow || chosen != markedTab else { return }

        shownRow = row
        markedTab = chosen
        self.row.show(row, chosen: chosen)
    }

    /// The user chose a tab: it shows, and the view says so.
    func selectByUser(_ index: Int) {
        guard let previous = choice.choose(index, of: items.count) else { return }

        markedTab = index
        holdChildren()
        invalidateMeasurements()
        row.show(shownRow, chosen: index)
        onSelection?(previous, index)
    }

    private var selectedItem: AndroidLayoutChild? {
        choice.shown(among: items.count).map { items[$0] }
    }

    override func contentSize(width: Double?) -> Size {
        let page = SingleChildArithmetic.size(of: selectedItem, width: width)
        return RowEdge.size(page: page, row: rowHeight(width: width))
    }

    /// The row across the bottom, the chosen tab's page over the rest (`RowEdge`).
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
