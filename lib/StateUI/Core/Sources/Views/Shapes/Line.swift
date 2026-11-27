// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A straight line between two points, in device units from the top left of the
/// space the line is given.
///
///     Line(from: Point(x: 0, y: 0), to: Point(x: 240, y: 0))
///         .stroke(.lightGray)
///         .lineWidth(1)
///
/// A line is drawn by its stroke alone: it encloses nothing to fill.
public struct Line: Shape {
    /// The node this control describes.
    public var node: Node

    /// Empty, for an initializer to fill.
    init() {
        node = Node(contract: LineContract.self)
    }

    /// A line from `start` to `end`.
    public init(from start: Point, to end: Point) {
        node = Node(contract: LineContract.self)
        node.write(LineContract.from, start)
        node.write(LineContract.to, end)
    }

    /// A line between two states' points, animated by the host on their channels: a write sends an end there under the
    /// state's motion, and no view is rebuilt for it.
    public init(from start: Binding<Point>, to end: Binding<Point>) {
        self = Line().from(start).to(end)
    }
}

extension Line {
    /// Where the line starts.
    func from(_ value: Point) -> Modified { setValue(LineContract.from, value) }

    /// Where it starts, from a state the host animates on its channel.
    func from(_ state: Binding<Point>) -> Modified {
        twin(LineContract.from, by: state)
    }

    /// Where the line ends.
    func to(_ value: Point) -> Modified { setValue(LineContract.to, value) }

    /// Where it ends, from a state the host animates on its channel.
    func to(_ state: Binding<Point>) -> Modified {
        twin(LineContract.to, by: state)
    }
}
