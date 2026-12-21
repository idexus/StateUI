// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A sheet pulled down by a finger, where the host draws its own sheets: how far below its place it stands as the
/// finger moves - never above it - and, as the finger lifts, whether the sheet closes: pulled past a quarter of its
/// height, or thrown down past it, as a view thrown away is let go.
/// Design: docs/design/host/pages.md#a-sheet-pulled-down
@_spi(Host) @MainActor public struct SheetPull {
    /// The rule the lift is read by: down alone, a quarter of the sheet's height at the least of 80 points.
    public let rule: HostDismissal

    private var down = 0.0
    private var trail = GestureVelocity()

    /// A pull on a sheet `height` points tall.
    public init(height: Double) {
        rule = HostDismissal(directions: .down, threshold: max(height / 4, 80), law: .eased(.milliseconds(300)))
    }

    /// The finger stands `moved` points below where it went down, at `time`: how far below its place the sheet stands.
    public mutating func moved(to moved: Double, at time: Double) -> Double {
        let standing = max(moved, 0)
        trail.moved(Point(x: 0, y: standing - down), at: time)
        down = standing
        return down
    }

    /// The finger lifts at `time`: whether the sheet closes.
    public func closes(at time: Double) -> Bool {
        MountedElement.dismissed(by: rule, gone: Point(x: 0, y: down), velocity: trail.velocity(at: time)) == .down
    }
}
