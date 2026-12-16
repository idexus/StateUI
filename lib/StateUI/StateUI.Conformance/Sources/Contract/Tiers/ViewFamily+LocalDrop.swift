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
                .onFrameChanged(in: .global) { sources.values.append($0) }
                .dragValue(17, in: area)
            }
            .width(160).height(90)
            .onFrameChanged(in: .global) { surfaces.values.append($0) }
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
