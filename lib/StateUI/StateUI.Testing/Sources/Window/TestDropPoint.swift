// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A destination in a target's local coordinates. Edges are inset by ten percent.
public enum TestDropPoint: Sendable {
    /// Midpoint of the target.
    case center
    /// Near the upper edge.
    case top
    /// Near the lower edge.
    case bottom
    /// Near the reading start.
    case start
    /// Near the reading end.
    case end
    /// A point inside the target.
    case point(Point)

    func resolve(_ frame: Rect, rtl: Bool) -> Point {
        let w = frame.width, h = frame.height
        switch self {
        case .center: return Point(x: w/2, y: h/2)
        case .top: return Point(x: w/2, y: h*0.1)
        case .bottom: return Point(x: w/2, y: h*0.9)
        case .start: return Point(x: w*(rtl ? 0.9 : 0.1), y: h/2)
        case .end: return Point(x: w*(rtl ? 0.1 : 0.9), y: h/2)
        case .point(let p): return p
        }
    }
}

/// Delivery of the gesture to the local surface. The application decides what to commit.
public enum TestDropResult: Sendable, Equatable {
    /// The drag ended on its surface.
    case delivered
    /// The destination is inactive, or stands under no surface of the source's.
    case refused
    /// A participant left or moved away during the drag, or the drag was let go beyond its surface.
    case cancelled
}

extension TestElement {
    /// Presses this source, moves to the target, and releases if the same target still stands there.
    public func drag(to target: TestElement, at point: TestDropPoint = .center) async throws -> TestDropResult {
        guard window === target.window, let driver = window.driver as? ToolkitlessDriver else {
            throw TestFailure(code: .unsupportedAction, description: "A model drag needs two elements of the same window.")
        }
        let source = try mounted(), destination = try target.mounted()
        guard let surface = source.localDropTarget, destination.acceptsContact else { return .refused }
        var ancestor: MountedElement? = destination
        while let node = ancestor, node !== surface { ancestor = node.parent }
        guard ancestor != nil else { return .refused }
        let start = try frame(), end = try target.frame()
        let p = point.resolve(end, rtl: destination.layoutDirection == .rightToLeft)
        guard start.width > 0, start.height > 0, p.x >= 0, p.x < end.width, p.y >= 0, p.y < end.height else {
            throw TestFailure(description: "Invalid drag geometry for \(self) → \(target)")
        }
        let down = Point(x: start.width/2, y: start.height/2)
        // A user drags from where the source is drawn to where the target is.
        guard let from = source.drawnFrame, let over = destination.drawnFrame else {
            throw TestFailure(description: "\(self) or \(target) stands in no window")
        }
        let to = Point(x: over.x - from.x + p.x, y: over.y - from.y + p.y)
        guard down != to else { throw TestFailure(description: "The drag has no movement") }
        // The card it began on, whatever it is called since; a press that ended by itself is over.
        func letGo() {
            window.pressedAt = nil
            guard driver.press?.element === source else { return }
            window.stepNumber += 1
            try? window.diagnostics.observing { try driver.perform(.cancelPress, on: source) }
        }
        try send(.pressDown(at: down))
        do {
            try send(.drag(to: to))
            try await window.flush()
            guard (try? mounted()) === source, (try? target.mounted()) === destination, destination.acceptsContact,
                  source.isDraggingLocalValue, source.localDropTarget === surface, destination.drawnFrame == over else {
                letGo()
                try await window.flush()
                return .cancelled
            }
            // Let go beyond its surface, the host cancels the drag, by the host layer's rule.
            let lands = surface.drawnFrame.map { ground in
                LocalDropAnswer.lands(
                    at: Point(x: over.x + p.x - ground.x, y: over.y + p.y - ground.y),
                    onSurfaceOf: Size(width: ground.width, height: ground.height))
            } ?? false
            try send(.lift)
            try await window.flush()
            return lands ? .delivered : .cancelled
        } catch {
            letGo()
            throw error
        }
    }
}
