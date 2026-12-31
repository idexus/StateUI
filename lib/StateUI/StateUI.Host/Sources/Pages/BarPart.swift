// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One part of a bar's run at a position, the same on every host: a group of items standing together, the bar's
/// room - flexible, or of a fixed width - or, on a bar StateUI's hosts lay out, its search.
/// Design: docs/design/host/pages.md#room-on-a-bar
@_spi(Host) @MainActor public enum BarPart {
    /// Items standing together, one shared background where the platform draws one.
    case group([MountedElement])

    /// The bar's room (`ToolbarSpacer`).
    case space(MountedElement)

    /// The bar's search (`ToolbarSearchField`), a field taking the bar's free room or its magnifier
    /// (`BarSearchFold`). A page's top bar stands its search as its platform does (`ChromeActions.search`).
    case search(MountedElement)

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
        fitting(parts, groups: count) { if case .group = $0 { true } else { false } }.kept
    }

    /// The items of each group of `parts` after the first `count`, which leave the bar.
    public static func left(_ parts: [BarPart], groups count: Int) -> [[MountedElement]] {
        fitting(parts, groups: count) { if case .group = $0 { true } else { false } }.left.map(\.items)
    }

    /// The first `count` groups of a bar's `parts` - a part a group where `isGroup` says, else room - with the room
    /// among them, and the groups after them, which leave the bar for its More: room never leaves with them, and room
    /// after the last group kept stands nowhere.
    /// Design: docs/design/host/pages.md#room-on-a-bar
    public static func fitting<Part>(
        _ parts: [Part], groups count: Int, isGroup: (Part) -> Bool
    ) -> (kept: [Part], left: [Part]) {
        var kept: [Part] = []
        var left: [Part] = []
        var room: [Part] = []
        var groups = 0
        for part in parts {
            guard isGroup(part) else {
                if groups < count { room.append(part) }
                continue
            }
            if groups < count {
                kept += room + [part]
                groups += 1
            } else {
                left.append(part)
            }
            room = []
        }
        return (kept, left)
    }

    /// The items of each group of `parts`, in order, on `bar`, which keeps no room among its items: room among
    /// them is said once to be left out there.
    public static func groups(of parts: [BarPart], leavingRoomOn bar: String) -> [[MountedElement]] {
        if parts.contains(where: { if case .space = $0 { true } else { false } }) { roomLeftOut(on: bar) }
        return groups(of: parts)
    }

    /// Says once a process that `bar` keeps no room among its items: a `Spacer` written on it was left out.
    public static func roomLeftOut(on bar: String) {
        Complaints.say(roomLeftOutWords(on: bar))
    }

    /// What `roomLeftOut(on:)` says.
    public static func roomLeftOutWords(on bar: String) -> String {
        "\(bar) keeps no room among its items: a Spacer written on it was left out"
    }

    /// The items of each group of `parts`, in order.
    public static func groups(of parts: [BarPart]) -> [[MountedElement]] {
        parts.compactMap { if case .group(let items) = $0 { items } else { nil } }
    }
}
