// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ToolkitlessDriver {
    func arrange() {
        guard let runtime, let root = runtime.tree.root else { return }
        let size = layout?.size
        let room = size.map { Rect(x: 0, y: 0, width: $0.width, height: $0.height) }
        TestPlacement(element: root, layout: layout).place(in: room, in: runtime)
        runtime.tree.reportFrameSets()
    }
}

@MainActor private struct TestPlacement: LayoutChild {
    let element: MountedElement
    let layout: TestLayout?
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
        } else {
            size = SingleChildArithmetic.size(of: children.first, width: w, height: h)
        }
        return values.sized(size)
    }

    func firstBaseline(offered width: Double?) -> Double? {
        measure?(LayoutProposal(width: width)).firstBaseline
    }

    func place(in room: Rect?, in runtime: HostRuntime) {
        guard let view = element.native as? ToolkitlessView else { return }
        if let room {
            let frame = MountedElement.frameNumbers(place: room, corner: Point(x: room.x, y: room.y), content: .zero)
            view.frame = frame
            element.reportFrame(frame, in: runtime)
        } else { view.frame = nil }
        if element.type == .itemsView {
            let list = view.collection ?? TestCollection(element, in: runtime)
            view.collection = list
            let size = Size(width: room?.width ?? values.width ?? 0, height: room?.height ?? values.height ?? 0)
            let across = list.items.layout.isAcross
            list.display(in: size) { item in
                Self(element: item, layout: layout).size(offered: across ? nil : size.width, height: across ? size.height : nil)
            }
            if let room {
                for row in list.places(in: room) {
                    (row.item.native as? ToolkitlessView)?.estimatedRow = row.estimated
                    Self(element: row.item, layout: layout).place(in: row.place, in: runtime)
                }
            }
            return
        }
        let items = children
        let direction = element.layoutDirection
        let places: [Rect?]
        if let room {
            let bounds = Rect(x: 0, y: 0, width: room.width, height: room.height)
            switch element.type {
            case _ where element.layoutProgram != nil:
                for item in items {
                    (item.element.native as? ToolkitlessView)?.measure = item.measure
                }
                let run = element.placeForTesting(in: Size(width: room.width, height: room.height))
                places = items.indices.map { index in
                    guard let run, run.places.indices.contains(index), !run.places[index].measuringOnly else { return nil }
                    var local = run.place(of: index, in: bounds)
                    local.x += room.x
                    local.y += room.y
                    return local
                }
            case .stack:
                places = StackArithmetic.places(of: items, orientation: orientation, spacing: spacing,
                    padding: padding, in: room, direction: direction)
            case .zStack:
                places = ZStackArithmetic.places(of: items, in: room, padding: padding, direction: direction)
            default:
                places = items.map { $0.isShown ? SingleChildArithmetic.place(of: $0, in: room, direction: direction) : nil }
            }
        } else { places = Array(repeating: nil, count: items.count) }
        for (child, place) in zip(items, places) { child.place(in: place, in: runtime) }
        for slot in element.slots { Self(element: slot, layout: layout).place(in: room, in: runtime) }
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
