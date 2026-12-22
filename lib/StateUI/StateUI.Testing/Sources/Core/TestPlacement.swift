// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ToolkitlessDriver {
    func arrange() {
        guard let runtime, let root = runtime.tree.root else { return }
        let size = layout?.size
        let room = size.map { Rect(x: 0, y: 0, width: $0.width, height: $0.height) }
        TestPlacement(element: root, layout: layout).stand(at: room, holder: nil, in: runtime)
        runtime.tree.reportFrameSets()
    }
}

@MainActor private struct TestPlacement: LayoutChild {
    let element: MountedElement
    let layout: TestLayout?
    /// The space an inset standing in another was handed by it; nil for any other view.
    var space: LayoutSpace? = nil
    /// The spacing an inset saying none takes, as a toolkit's standard.
    static let standardSpacing = 8.0
    var values: LayoutValues { element.layoutValues }
    var isShown: Bool { element.bool(.isVisible) != false }
    var children: [Self] { element.children.map { Self(element: $0, layout: layout) } }
    var padding: Insets { element.value(.padding).flatMap(Insets.init(memberValue:)) ?? Insets(0) }
    var orientation: Orientation {
        element.value(StackContract.orientation.token).flatMap(Orientation.init(memberValue:)) ?? .vertical
    }
    var spacing: Double { element.number(StackElementContract.spacing.token) ?? 0 }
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
            size = StackArithmetic.size(of: children, orientation: orientation, spacing: spacing,
                                        padding: padding, width: w, height: h)
        } else if element.type == .zStack {
            size = ZStackArithmetic.size(of: children, padding: padding, width: w, height: h)
        } else if let inset = element.insetSize(width: w, height: h, standardSpacing: Self.standardSpacing, measure: {
            Self(element: $0, layout: layout).size(offered: $1, height: $2)
        }) {
            size = inset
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

    /// Lays out what the element holds in a room `room` big, in its own coordinates. A stack's and a ZStack's
    /// children travel to their places as a host's do (`TravelingPlaces`), laid out meanwhile at the size they are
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
                Self(element: item, layout: layout).size(offered: across ? nil : cross, height: across ? cross : nil)
            }
            if let bounds {
                for row in list.places(in: bounds) {
                    (row.item.native as? ToolkitlessView)?.estimatedRow = row.estimated
                    Self(element: row.item, layout: layout).stand(at: row.place, holder: view, in: runtime)
                }
            }
            return
        }
        var items = children
        let direction = element.layoutDirection
        let places: [Rect?]
        var travels = false
        if let bounds {
            switch element.type {
            case .safeAreaInset:
                let placed = element.insetPlaces(
                    in: bounds, space: space, standardSpacing: Self.standardSpacing,
                    measure: { Self(element: $0, layout: layout).size(offered: $1, height: $2) })
                let content = element.insetContentChild, layer = element.insetLayer
                items = items.map { item in
                    var each = item
                    if item.element === content, item.element.placed?.type == .safeAreaInset { each.space = placed?.contentSpace }
                    return each
                }
                places = items.map { item in
                    item.element === content ? placed?.content : item.element === layer ? placed?.layer : nil
                }
            case _ where element.layoutProgram != nil:
                for item in items {
                    (item.element.native as? ToolkitlessView)?.measure = item.measure
                }
                let run = element.placeForTesting(in: Size(width: bounds.width, height: bounds.height))
                places = items.indices.map { index in
                    guard let run, run.places.indices.contains(index), !run.places[index].measuringOnly else { return nil }
                    return run.place(of: index, in: bounds)
                }
            case .stack:
                travels = true
                places = StackArithmetic.places(of: items, orientation: orientation, spacing: spacing,
                    padding: padding, in: bounds, direction: direction)
            case .zStack:
                travels = true
                places = ZStackArithmetic.places(of: items, in: bounds, padding: padding, direction: direction)
            default:
                places = items.map {
                    $0.isShown ? SingleChildArithmetic.place(of: $0, in: bounds, direction: direction) : nil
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
        for slot in element.slots { Self(element: slot, layout: layout).stand(at: bounds, holder: view, in: runtime) }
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
        var standing: MountedElement? = element
        while let view = standing {
            if (view.native as? ToolkitlessView)?.estimatedRow == true {
                throw TestFailure(description: "\(self) stands in a row of a list that nothing measures, at the estimated "
                    + "row size. Give the row a height, or a TestLayout measure for its identifier.")
            }
            standing = view.parent
        }
        return Rect(x: values[4], y: values[5], width: values[2], height: values[3])
    }
}
