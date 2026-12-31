// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A figure drawn from a sequence of lines and curves.
///
///     let triangle = PathGeometry(from: Point(x: 0, y: 40)) { path in
///         path.line(to: Point(x: 20, y: 0))
///         path.line(to: Point(x: 40, y: 40))
///         path.close()
///     }
///     Path(triangle).fill(.gold).contentMode(.fit)
///
/// The outline has its own coordinates. The content mode fits them into the
/// room the view receives. A canvas uses the same points directly.
public struct Path: FilledShape, CorneredShape {
    /// The node this control describes.
    public var node: Node

    init() {
        node = Node(contract: PathContract.self)
    }

    /// Draws the given outline. Give it a fill, a stroke, or both.
    public init(_ geometry: PathGeometry) {
        self.init()
        node.write(PathContract.geometry, geometry)
    }

    func geometry(_ value: PathGeometry) -> Modified { setValue(PathContract.geometry, value) }
}
