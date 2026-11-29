// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `CorneredShapeContract` on a host: a shape's corners are joined as the tree says, a miter cut across past its
/// limit, read off what the host draws; each case made for every shape wearing the tier.
/// Design: docs/design/host/conformance.md#a-drawing-read-by-its-colors
@_spi(Host) public enum CorneredShapeFamily: ConformanceFamily {
    public static let name = "CorneredShape"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(CorneredShapeContract.self).flatMap { element in
            [
                joined(element), limited(element),
                MemberCases.holds(
                    CorneredShapeContract.lineJoin, on: element, .miter, then: .bevel,
                    with: ShapeFamily.stroked(element)),
                MemberCases.holds(
                    CorneredShapeContract.miterLimit, on: element, 10, then: 4, with: ShapeFamily.stroked(element)),
            ]
        }
    }

    /// A corner is mitered to a point, and cut across once the tree bevels it.
    @MainActor
    static func joined(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).joinsItsCornersAsTheTreeSays", proves: [
            VerdictSubject(CorneredShapeContract.lineJoin, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let bevelled = State(wrappedValue: false)
            s.start {
                Specimens.page(element, ShapeFamily.outlined(element, width: 8) + [
                    Write(CorneredShapeContract.lineJoin, bevelled.wrappedValue ? LineJoin.bevel : .miter),
                    Write(CorneredShapeContract.miterLimit, 10.0),
                ], beside: [Button("Bevel").onClicked { bevelled.wrappedValue = true }.id("change")])
            }
            let tip = Self.cornerTip(element)
            let shape = try s.specimen(element)
            try s.settle { try s.shows(.red, on: shape, at: tip) }
            s.expect(try s.color(of: shape, at: tip), shows: .red, "a mitered corner reaches its point")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.color(of: shape, at: tip) == nil }
            s.expect(try s.color(of: shape, at: tip), nil, "a bevelled one is cut across")
        }
    }

    /// A mitered corner is cut off where its point would reach past the limit the tree sets: nothing stands past the
    /// reach the limit allows, however a platform cuts it - across the corner, or at that reach.
    @MainActor
    static func limited(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).limitsItsMitersAsTheTreeSays", proves: [
            VerdictSubject(CorneredShapeContract.miterLimit, on: element),
        ], needs: [VerdictSubject(CorneredShapeContract.lineJoin, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let limited = State(wrappedValue: false)
            s.start {
                Specimens.page(element, ShapeFamily.outlined(element, width: 16) + [
                    Write(CorneredShapeContract.lineJoin, LineJoin.miter),
                    Write(CorneredShapeContract.miterLimit, limited.wrappedValue ? 1.0 : 10.0),
                ], beside: [Button("Limit").onClicked { limited.wrappedValue = true }.id("change")])
            }
            let tip = Self.pastTheLimit(element)
            let shape = try s.specimen(element)
            try s.settle { try s.shows(.red, on: shape, at: tip) }
            s.expect(try s.color(of: shape, at: tip), shows: .red, "a right angle's miter within ten")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.color(of: shape, at: tip) == nil }
            s.expect(try s.color(of: shape, at: tip), nil, "cut across past a limit of one")
        }
    }

    /// A point just inside the outer side of a corner, eight wide, that a miter covers and a bevel leaves bare.
    static func cornerTip(_ element: String) -> Point {
        element == "Rectangle" ? Point(x: 0, y: 0) : Point(x: 35, y: 5)
    }

    /// A point inside the outer side of a corner, sixteen wide, that a miter covers and a limit of one leaves bare: past
    /// the reach the limit allows by more than a pixel at any scale.
    /// Design: docs/design/host/conformance.md#a-drawing-read-by-its-colors
    static func pastTheLimit(_ element: String) -> Point {
        element == "Rectangle" ? Point(x: 0, y: 0) : Point(x: 38.5, y: 1.5)
    }
}
