// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ViewFamily {
    /// A native drag from an element carries its Swift value within its enclosing area.
    @MainActor
    static func carriesLocalValue(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).carriesAPrivateValueInsideItsSurface", proves: [
            VerdictSubject(ViewContract.localDragScope, on: element),
        ], needs: [VerdictSubject(ZStackContract.localDropUpdated)]) { s in
            try ZStackFamily.carryLocalValue(from: element, in: s)
        }
    }
}

extension ZStackFamily {
    @MainActor
    static var receivesLocalValue: ConformanceCase {
        ConformanceCase("aPrivateDropLandsAtTheReleaseInItsSurface", proves: [
            VerdictSubject(ZStackContract.localDropScope), VerdictSubject(ZStackContract.localDropUpdated),
        ]) { s in
            try carryLocalValue(from: "Rectangle", in: s)
        }
    }

    /// A surface whose proposal refuses the value where it is dragged answers its platform's drag so - the native mark
    /// of a refused drop - a turn later, takes it again over a point it takes, and once the drag ends.
    @MainActor
    static var refusesWhereItsProposalRefuses: ConformanceCase {
        ConformanceCase("aSurfaceRefusesThePlatformsDragWhereItsProposalRefuses", proves: [
            VerdictSubject(ZStackContract.localDropRefused),
        ], needs: [VerdictSubject(ZStackContract.localDropUpdated)]) { s in
            let area = LocalDrag<Int>()
            let preview = State<Int?>(wrappedValue: nil)
            s.start(clock: DriverClock()) {
                ZStack {
                    Rectangle()
                        .width(40).height(40)
                        .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
                        .id("specimen")
                        .dragValue(17, in: area)
                }
                .width(160).height(90)
                .id("surface")
                // The left half takes the value, the right half refuses it.
                .onLocalDrop(in: area, proposing: { $0.at.x < 80 ? 1 : nil }, preview: preview.projectedValue) { _ in }
            }
            let source = try s.element("specimen"), surface = try s.element("surface")
            let refused = { try s.held(ZStackContract.localDropRefused, on: surface) == true }
            s.expect(try refused(), false, "before any drag")
            // Points in the source's own coordinates: 10 points right of it is 30 into the surface, 100 is 120.
            try s.perform(.pressDown(at: Point(x: 4, y: 4)), on: source)
            try s.perform(.drag(to: Point(x: 100, y: 20)), on: source)
            try s.settle { try refused() }
            s.expect(try refused(), true, "over the half its proposal refuses")
            try s.perform(.drag(to: Point(x: 20, y: 20)), on: source)
            try s.settle { try !refused() }
            s.expect(try refused(), false, "over the half it takes")
            try s.perform(.drag(to: Point(x: 100, y: 20)), on: source)
            try s.settle { try refused() }
            try s.perform(.lift(at: Point(x: 100, y: 20)), on: source)
            try s.settle { try !refused() }
            s.expect(try refused(), false, "once the drag ended")
        }
    }

    @MainActor
    static func carryLocalValue(from element: String, in s: CaseHarness) throws {
        let area = LocalDrag<Int>()
        let drops = Received<Point>(), values = Received<Int>()
        let sources = Received<Rect>(), surfaces = Received<Rect>()
        s.start(clock: DriverClock()) {
            ZStack {
                Specimens.view(element, [
                    Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
                    Write(ViewContract.area, Area.absolute(Rect(x: 10, y: 10, width: 40, height: 40))),
                ])
                .samples(\.layoutFrame[in: .global]) { sources.values.append($0) }
                .dragValue(17, in: area)
            }
            .width(160).height(90)
            .samples(\.layoutFrame[in: .global]) { surfaces.values.append($0) }
            .onLocalDropUpdated(in: area) { drop in
                if drop.phase == .ended { values.values.append(drop.value); drops.values.append(drop.at) }
            }
        }
        let source = try s.element("specimen")
        s.settle { !sources.values.isEmpty && !surfaces.values.isEmpty }
        guard let origin = sources.values.last, let surface = surfaces.values.last else {
            return s.fail("The source and its drop surface must both report their frames.")
        }
        let from = Point(x: 4, y: 4), to = Point(x: 54, y: 24)
        try s.perform(.pressDown(at: from), on: source)
        try s.perform(.drag(to: to), on: source)
        try s.perform(.lift(at: to), on: source)
        s.settle { !drops.values.isEmpty }
        s.expect(values.values, [17], "the original value is delivered once")
        let release = Point(x: origin.x - surface.x + to.x, y: origin.y - surface.y + to.y)
        s.expect(drops.values, [release], "the release in the surface's coordinates")
    }
}
