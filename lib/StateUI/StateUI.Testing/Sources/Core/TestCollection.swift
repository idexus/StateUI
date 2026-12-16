// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor final class TestCollection {
    private final class Cell: ItemHolder {
        var identity: String?
        weak var shown: MountedElement?

        func hold(_ identity: String, _ item: MountedElement?) {
            self.identity = identity
            shown = item
        }
        func letGo() { identity = nil; shown = nil }
    }

    let items: ItemHolders
    private var cells: [Cell] = []
    private var visible: [String] = []
    private var lastSize: Size?
    private var reported = false

    func checkRoom() {
        guard let element = items.element, let size = lastSize, size.height == 0,
              !items.identities.isEmpty, element.bool(.isVisible) != false else {
            reported = false
            return
        }
        guard !reported else { return }
        reported = true
        let parent = element.parent?.type.name ?? "window"
        HostBoundary.complain("ItemsView in \(parent) has \(size.width) × \(size.height) for \(items.identities.count) entries. Give the list a height or let it grow in a bounded parent.", code: .emptyViewport)
    }

    var first = 0

    init(_ element: MountedElement, in runtime: HostRuntime) {
        items = ItemHolders(element, in: runtime)
    }

    func places(in room: Rect) -> [(MountedElement, Rect)] {
        let across = items.layout.isAcross
        let extent = ItemHolders.estimatedExtent(across: across)
        return cells.enumerated().compactMap { index, cell in
            guard let item = cell.shown else { return nil }
            let shift = Double(index) * extent
            return (item, Rect(x: room.x + (across ? shift : 0), y: room.y + (across ? 0 : shift),
                               width: across ? extent : room.width, height: across ? room.height : extent))
        }
    }

    func display(in size: Size) {
        lastSize = size
        _ = items.takeEntries()
        let across = items.layout.isAcross
        let length = across ? size.width : size.height
        let extent = ItemHolders.estimatedExtent(across: across)
        let count = Int(min(Double(items.identities.count), (max(0, length) / extent).rounded(.up)))
        if let target = items.scrollTarget, let index = items.identities.firstIndex(of: target.identity) {
            first = index
        }
        first = min(first, max(0, items.identities.count - count))
        let names = Array(items.identities.dropFirst(first).prefix(count))
        if names != visible {
            visible = names
            let previous = cells
            cells = names.map { _ in Cell() }
            items.hold(Array(zip(names, cells)), endingShowing: previous)
        }
        _ = items.childrenChanged()
        _ = items.laidOut()
    }
}
