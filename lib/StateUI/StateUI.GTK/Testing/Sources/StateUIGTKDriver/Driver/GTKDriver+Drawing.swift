// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What the GTK driver reads of what StateUI draws, and does on a canvas as its user does: the color a view shows at
/// a point, as GTK renders it, and a press, its drag and its release through the canvas's own gesture.
/// Design: docs/design/host/conformance.md#a-color-drawn
extension GTKDriver {
    /// The color `element` shows at `point`, in its own coordinates, as GTK renders it; nil where it shows nothing.
    func color(of element: MountedElement, at point: Point) throws -> Color? {
        try colors(of: element, at: [point])[0]
    }

    func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
        guard let view = (element.native as? GTKElement)?.view else {
            throw DriverCannot("read the color of \(element.type.name)")
        }
        let positions = points.map { ($0.x, $0.y) }
        return try completedARGB(of: element, at: points, premultiplied: true) {
            runtime?.layOut()
            return GTKTestHost.drawing(of: view.widget, at: positions, type: element.type)
        }
    }
}
