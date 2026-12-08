// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One part of a bar's run at a position, the same on every host: a group of items standing together, or the bar's
/// room - flexible, or of a fixed width.
/// Design: docs/design/host/pages.md#room-on-a-bar
@_spi(Host) @MainActor public enum BarPart {
    /// Items standing together, one shared background where the platform draws one.
    case group([MountedElement])

    /// The bar's room (`ToolbarSpacer`).
    case space(MountedElement)

    /// The items of a group; none for room.
    public var items: [MountedElement] {
        if case .group(let items) = self { return items }
        return []
    }

    /// The width of fixed room; nil for flexible room or another part.
    public var fixedWidth: Double? {
        guard case .space(let room) = self else { return nil }
        return room.number(ToolbarSpacerContract.width.token)
    }

    /// What stands on a bar keeping the first `count` groups of `parts`: those groups and the room among them.
    public static func standing(_ parts: [BarPart], groups count: Int) -> [BarPart] {
        var kept: [BarPart] = []
        var groups = 0
        for part in parts {
            if case .group = part {
                guard groups < count else { break }
                groups += 1
            }
            kept.append(part)
        }
        return kept
    }

    /// The items of each group of `parts` after the first `count`, which leave the bar.
    public static func left(_ parts: [BarPart], groups count: Int) -> [[MountedElement]] {
        Array(groups(of: parts).dropFirst(count))
    }

    /// The items of each group of `parts`, in order.
    public static func groups(of parts: [BarPart]) -> [[MountedElement]] {
        parts.compactMap { if case .group(let items) = $0 { items } else { nil } }
    }
}
