// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ToolkitlessDriver {
    func measureChild(_ element: MountedElement, width: Double?, height: Double?) -> HostChildSize {
        let child = TestPlacement(element: element, layout: layout, measurements: InsetMeasurements(), over: [])
        return HostChildSize(size: child.size(offered: width, height: height), firstBaseline: child.firstBaseline(offered: width))
    }

    func arrange() {
        guard let runtime, let root = runtime.tree.root else { return }
        let size = layout?.size
        let room = size.map { Rect(x: 0, y: 0, width: $0.width, height: $0.height) }
        let measurements = InsetMeasurements()
        // What stands over the windows is stood after the pass and keeps its places through it: a movement sets out from them.
        let over = Set(root.windows.compactMap { presentations[$0.mount] }.flatMap { shown in
            shown.overlays + shown.sheets.compactMap { $0.enclosing(type: .sheet) } + shown.sheetOverlays.flatMap(\.overlays)
        }.map(\.mount))
        TestPlacement(element: root, layout: layout, measurements: measurements, over: over)
            .stand(at: room, holder: nil, in: runtime)
        // The sheets stand over the window, and the overlays over it or over their sheet, whichever view declares them.
        for window in root.windows {
            guard let shown = presentations[window.mount] else { continue }
            let layers = [(window, shown.overlays), (window, shown.sheets)]
                + shown.sheetOverlays.map { ($0.sheet, $0.overlays) }
            for (owner, laid) in layers {
                guard let view = owner.native as? ToolkitlessView else { continue }
                let bounds = view.placed.map { Rect(x: 0, y: 0, width: $0.width, height: $0.height) }
                for layer in laid {
                    TestPlacement(element: layer, layout: layout, measurements: measurements, over: over)
                        .stand(at: bounds, holder: view, in: runtime)
                }
            }
        }
        // The pass has ended, as a toolkit's does: whoever reads a frame is told now, whatever the clock.
        // Design: docs/design/host/runtime.md#where-a-view-stands
        runtime.frames.laidOut()
        runtime.frames.reportLaidOut()
    }
}

@MainActor private struct TestPlacement: LayoutChild {
    let element: MountedElement
    let layout: TestLayout?
    /// What this pass measured of an inset chain's views.
    let measurements: InsetMeasurements
    /// The sheets and the overlays in sight, by their mounts, which the pass passes over: `arrange` stands them.
    let over: Set<UInt64>
    /// The places of the inset chain this view stands on the path of; nil off any.
    var chain: InsetChainPlaces? = nil
    var values: LayoutValues { element.layoutValues }
    var isShown: Bool { element.standsShown }

    /// The children it arranges, what an anchor holds in the anchor's place as on every host: a declaration - a word of
    /// the scroll edge, a toolbar's group - takes no place and no gap. On an inset chain's path, each view on it.
    var children: [Self] { (placesWhatAnchorsHold ? element.arrangedChildren : heldInLayout).map(standing) }

    private var placesWhatAnchorsHold: Bool { !element.wrapsContent && chain == nil }
    private var heldInLayout: [MountedElement] { element.children.filter { !NodeType.slotTypes.contains($0.type) } }

    /// What is declared on the element, and on an anchor whose content it places.
    private var declared: [MountedElement] {
        func slots(of holder: MountedElement) -> [MountedElement] {
            holder.slots + holder.children.flatMap { child in
                NodeType.slotTypes.contains(child.type) ? [child]
                    : placesWhatAnchorsHold && child.type == .anchor ? slots(of: child) : []
            }
        }
        return slots(of: element)
    }

    /// `element`, placed by the same pass.
    private func standing(_ element: MountedElement) -> Self {
        Self(element: element, layout: layout, measurements: measurements, over: over)
    }

    /// Measures `view` once for each proposal this pass.
    private func measured(_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        measurements.size(of: view, width: width, height: height) {
            Self(element: view, layout: layout, measurements: measurements, over: over).size(offered: width, height: height)
        }
    }
    var padding: Insets { element.value(.padding).flatMap(Insets.init(memberValue:)) ?? Insets(0) }
    var orientation: Orientation {
        element.value(StackContract.orientation.token).flatMap(Orientation.init(memberValue:)) ?? .vertical
    }
    var spacing: Double { element.number(StackElementContract.spacing.token) ?? 0 }
    var lines: StackArithmetic.Lines { StackArithmetic.Lines(read(StackContract.self)) }

    /// The element's values as a host reads them, by its contract.
    private func read<Contract: ElementContract>(_ contract: Contract.Type) -> ElementValues<Contract> {
        ElementValues(changed: [], reading: { [element] in element.value($0) })
    }
    var measure: ((LayoutProposal) -> TestMeasure)? {
        element.string(.accessibilityIdentifier).flatMap { layout?.measurements[$0] }
    }

    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }

    func size(offered width: Double?, height: Double?) -> Size {
        let w = values.offer(width), h = values.offerHeight(height)
        let size: Size
        if let measure {
            size = measure(LayoutProposal(width: w, height: h)).size
        } else if element.layoutProgram != nil {
            size = element.programSize(w) ?? .zero
        } else if element.type == .stack {
            size = StackArithmetic.size(of: children, orientation: orientation, spacing: spacing, lines: lines,
                                        padding: padding, width: w, height: h)
        } else if element.type == .grid {
            let grid = read(GridContract.self)
            size = GridArithmetic.size(
                of: children, rows: grid[GridContract.rows] ?? Thresholds([]), columns: grid[GridContract.columns] ?? Thresholds([]),
                rowSpacing: grid[GridContract.rowSpacing] ?? 0, columnSpacing: grid[GridContract.columnSpacing] ?? 0,
                padding: padding, width: w, height: h)
        } else if element.type == .zStack {
            size = ZStackArithmetic.size(of: children, padding: padding, width: w, height: h)
        } else if let inset = element.insetChainSize(
            width: w, height: h, measure: measured) {
            size = inset
        } else if let framed = element.arrangementSize(width: w, height: h, measure: measured, pages: { width, height in
            SingleChildArithmetic.size(of: children.first, width: width, height: height)
        }) {
            size = framed
        } else {
            size = SingleChildArithmetic.size(of: children.first, width: w, height: h)
        }
        return values.sized(size)
    }

    func firstBaseline(offered width: Double?) -> Double? {
        measure?(LayoutProposal(width: width)).firstBaseline
    }

    /// Stands the element at `place` at once, in its holder's coordinates - the window's with none - and lays out
    /// what it holds there.
    func stand(at place: Rect?, holder: ToolkitlessView?, in runtime: HostRuntime) {
        guard let view = element.native as? ToolkitlessView else { return }
        view.holder = holder
        view.placed = place
        layOut(in: place.map { Size(width: $0.width, height: $0.height) }, in: runtime)
    }

    /// Lays out what the element holds in a room `room` big, in its own coordinates. A stack's, a grid's and a
    /// ZStack's children travel to their places as a host's do (`TravelingPlaces`), laid out meanwhile at the size they are
    /// bound for; a layout's program places its own, and every other holder its child at once.
    /// Design: docs/design/host/testing.md#a-window-with-no-toolkit
    private func layOut(in room: Size?, in runtime: HostRuntime) {
        guard let view = element.native as? ToolkitlessView else { return }
        if let numbers = view.frameNumbers() { element.reportFrame(numbers, in: runtime) }
        let bounds = room.map { Rect(x: 0, y: 0, width: $0.width, height: $0.height) }
        if element.type == .itemsView {
            let list = view.collection ?? TestCollection(element, in: runtime)
            view.collection = list
            let across = list.items.layout.isAcross
            let viewport = layout == nil ? nil : (room ?? .zero)
            list.display(width: viewport?.width ?? values.width, height: viewport?.height ?? values.height) { item, cross in
                Self(element: item, layout: layout, measurements: measurements, over: over).size(offered: across ? nil : cross, height: across ? cross : nil)
            }
            if let bounds {
                let rows = list.places(in: bounds)
                for row in rows {
                    (row.item.native as? ToolkitlessView)?.estimatedRow = row.estimated
                    Self(element: row.item, layout: layout, measurements: measurements, over: over).stand(at: row.place, holder: view, in: runtime)
                }
                list.items.showing(rows.compactMap { list.items.identity(of: $0.item) })
            }
            // What is declared on the list and stands over the window goes with the list out of sight.
            for slot in element.children where [.overlay, .sheet].contains(slot.type) && !over.contains(slot.mount) {
                standing(slot).stand(at: nil, holder: view, in: runtime)
            }
            return
        }
        var items = children
        let direction = element.layoutDirection
        let places: [Rect?]
        var travels = false
        // An arrangement's own insets stand around its pages, by the host layer's one operation.
        // Design: docs/design/host/layout.md#an-arrangements-insets
        let around = bounds.flatMap {
            element.arrangementPlaces(in: LayoutSpace(whole: $0, safe: $0, ground: $0), measure: measured)
        }
        if let bounds {
            let chain = element.beginsInsetChain
                ? element.insetChainPlaces(in: bounds, space: nil, measure: measured)
                : self.chain
            switch element.type {
            case _ where chain != nil:
                // On an inset chain's path: each view on it in the whole room, each layer at its band's place, the
                // content by its own sizing and alignment in the room left it.
                let chain = chain!
                let layer = element.insetLayer
                items = items.map { item in
                    var each = item
                    if chain.frame(of: item.element) != nil, item.element !== layer, item.element !== chain.content {
                        each.chain = chain
                    }
                    return each
                }
                places = items.map { chain.frame(of: $0.element) }
            case _ where element.layoutProgram != nil:
                let run = element.placeForTesting(in: Size(width: bounds.width, height: bounds.height))
                places = items.indices.map { index in
                    guard let run, run.places.indices.contains(index), !run.places[index].measuringOnly else { return nil }
                    return run.place(of: index, in: bounds)
                }
            case .stack:
                travels = true
                places = StackArithmetic.places(of: items, orientation: orientation, spacing: spacing, lines: lines,
                    padding: padding, in: bounds, direction: direction)
            case .grid:
                travels = true
                let grid = read(GridContract.self)
                places = GridArithmetic.places(
                    of: items, rows: grid[GridContract.rows] ?? Thresholds([]), columns: grid[GridContract.columns] ?? Thresholds([]),
                    rowSpacing: grid[GridContract.rowSpacing] ?? 0, columnSpacing: grid[GridContract.columnSpacing] ?? 0,
                    padding: padding, in: bounds, direction: direction)
            case .zStack:
                travels = true
                places = ZStackArithmetic.places(of: items, in: bounds, padding: padding, direction: direction)
            default:
                let room = around?.space.whole ?? bounds
                places = items.map {
                    $0.isShown ? SingleChildArithmetic.place(of: $0, in: room, direction: direction) : nil
                }
            }
        } else { places = Array(repeating: nil, count: items.count) }
        if travels, let bounds { view.places.begin(width: bounds.width, height: bounds.height) }
        for (child, place) in zip(items, places) {
            guard travels, let place, let placed = child.element.native as? ToolkitlessView else {
                child.stand(at: place, holder: view, in: runtime)
                continue
            }
            placed.holder = view
            view.places.place(placed, mount: child.element.mount, at: place, values: child.values,
                              natural: { child.size(offered: $0) }, enter: nil)
            child.layOut(in: Size(width: place.width, height: place.height), in: runtime)
        }
        for slot in declared where !over.contains(slot.mount) {
            // An overlay or a sheet out of sight stands nowhere.
            let place = [.overlay, .sheet].contains(slot.type) ? nil : around?.insets.first { $0.inset === slot }?.frame ?? bounds
            standing(slot).stand(at: place, holder: view, in: runtime)
        }
    }
}

extension TestElement {
    /// Returns the element's bounds in window coordinates, in logical units.
    ///
    /// A row of a list that nothing measures stands at the host layer's estimate, and a frame read in it says so: give
    /// the row a height, or a `TestLayout` measure for its identifier.
    public func frame() throws -> Rect {
        let element = try mounted()
        guard let values = element.native.frameNumbers(), values.count >= 6 else {
            throw TestFailure(description: "\(self) has no frame. Supply a TestLayout or a driver with geometry.")
        }
        // By what each view stands in, as its corner is read: a sheet a row presents stands in the window.
        var standing = element.native as? ToolkitlessView
        while let view = standing {
            if view.estimatedRow == true {
                throw TestFailure(description: "\(self) stands in a row of a list that nothing measures, at the estimated "
                    + "row size. Give the row a height, or a TestLayout measure for its identifier.")
            }
            standing = view.holder
        }
        return Rect(x: values[4], y: values[5], width: values[2], height: values[3])
    }
}
