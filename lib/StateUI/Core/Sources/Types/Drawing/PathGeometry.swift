// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An outline in absolute points, shared by a `Path` and canvas drawings.
///
///     let peak = PathGeometry(from: Point(x: 0, y: 40)) { path in
///         path.line(to: Point(x: 20, y: 0))
///         path.line(to: Point(x: 40, y: 40))
///     }
///     Path(peak).stroke(.orange)
///
/// Copy the outline before closing it to fill an area and stroke its open edge.
/// A nonfinite coordinate, radius or rotation invalidates the whole outline.
public struct PathGeometry: Equatable, Sendable {
    /// Which of the two arcs in the chosen direction connects the endpoints.
    public enum ArcSize: Int32, Sendable {
        /// At most half a turn.
        case small = 0
        /// At least half a turn.
        case large = 1
    }

    /// The direction of travel with x pointing right and y pointing down.
    public enum Sweep: Int32, Sendable {
        /// In the direction of a clock's hands.
        case clockwise = 1
        /// Against the direction of a clock's hands.
        case counterclockwise = 0
    }

    enum Segment: Equatable, Sendable {
        case move(Point)
        case line(Point)
        case cubic(Point, Point, Point)
        case quadratic(Point, Point)
        case arc(Size, Double, ArcSize, Sweep, Point)
        case close
    }

    private(set) var segments: [Segment]

    /// Starts at a point and appends the segments in the closure, in order.
    /// The starting point alone draws nothing.
    public init(from start: Point, _ build: (inout PathGeometry) -> Void = { _ in }) {
        segments = [.move(start)]
        if !start.finite { invalidate("start", at: 0) }
        build(&self)
    }

    /// Starts another contour without drawing a connecting line.
    public mutating func move(to point: Point) {
        guard point.finite else { return invalidate("move endpoint") }
        append(.move(point))
    }

    /// Draws a straight line to the endpoint.
    public mutating func line(to end: Point) {
        guard end.finite else { return invalidate("line endpoint") }
        append(.line(end))
    }

    /// Draws a quadratic Bézier curve with one control point.
    public mutating func quadratic(to end: Point, control: Point) {
        guard end.finite else { return invalidate("quadratic endpoint") }
        guard control.finite else { return invalidate("quadratic control") }
        append(.quadratic(control, end))
    }

    /// Draws a cubic Bézier curve. The first control sets the starting tangent and the second the ending tangent.
    public mutating func cubic(to end: Point, control1: Point, control2: Point) {
        guard end.finite else { return invalidate("cubic endpoint") }
        guard control1.finite else { return invalidate("cubic control1") }
        guard control2.finite else { return invalidate("cubic control2") }
        append(.cubic(control1, control2, end))
    }

    /// Draws an elliptical arc to the endpoint. Width and height give the radii along the ellipse's axes,
    /// rotated clockwise in degrees. Radii are taken by magnitude and enlarged together if needed to reach
    /// the endpoint. A zero radius draws a line.
    public mutating func arc(
        to end: Point, radii: Size, rotation: Double = 0, size: ArcSize, sweep: Sweep
    ) {
        guard end.finite else { return invalidate("arc endpoint") }
        guard radii.width.isFinite, radii.height.isFinite else { return invalidate("arc radii") }
        guard rotation.isFinite else { return invalidate("arc rotation") }
        append(.arc(Size(width: abs(radii.width), height: abs(radii.height)), rotation, size, sweep, end))
    }

    /// Joins the current contour to its start. The next segment begins there.
    public mutating func close() {
        if segments.last != .close { append(.close) }
    }

    private mutating func append(_ segment: Segment) {
        if !segments.isEmpty { segments.append(segment) }
    }

    private mutating func invalidate(_ argument: String, at index: Int? = nil) {
        guard !segments.isEmpty else { return }
        complain("PathGeometry segment \(index ?? segments.count): nonfinite \(argument). The outline is empty.")
        segments = []
    }

    init(segments: [Segment]) {
        self.segments = segments
    }
}

private extension Point {
    var finite: Bool { x.isFinite && y.isFinite }
}
