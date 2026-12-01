// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One arrangement of a layout's openings: regions of the domains they accept, rows and columns, and groups naming
/// the openings they show by key. A layout can hold one arrangement for landscape and another for portrait.
///
///     .columns(
///         .region("left", title: "Tools", accepting: .tool, content: .group(["files"])),
///         .region("editors", title: "Editors", accepting: .document,
///                 content: .group(["readme", "todo"], selected: "readme"))
///     )
public struct SplitArrangement<Domain: Hashable> {
    indirect enum Part {
        case region(key: String, title: String, domain: Domain, content: SplitArrangement)
        case group(tabs: [String], selected: String?)
        case branch(Orientation, [SplitArrangement])
    }

    let part: Part
    var size = SplitLayoutSize()
    var scope = false

    /// A group showing the openings named by `tabs`, in order, with `selected` shown, or else the first. A group
    /// belongs to its arrangement alone and is named by the openings it shows.
    public static func group(_ tabs: [String], selected: String? = nil) -> Self {
        Self(part: .group(tabs: tabs, selected: selected))
    }

    /// A region accepting one domain. A key standing in both arrangements names the same region.
    public static func region(_ key: String, title: String, accepting domain: Domain, content: Self) -> Self {
        Self(part: .region(key: key, title: title, domain: domain, content: content))
    }

    /// Places two or more parts side by side in reading order.
    public static func columns(_ first: Self, _ second: Self, _ rest: Self...) -> Self {
        Self(part: .branch(.horizontal, [first, second] + rest))
    }

    /// Places two or more parts from top to bottom.
    public static func rows(_ first: Self, _ second: Self, _ rest: Self...) -> Self {
        Self(part: .branch(.vertical, [first, second] + rest))
    }

    /// Gives this part its initial length and bounds along its parent's axis.
    public func size(_ length: GridLength = .fill, minimum: Double = 0, maximum: Double? = nil) -> Self {
        var copy = self
        copy.size = SplitLayoutSize(length: length, minimum: minimum, maximum: maximum)
        return copy
    }

    /// Makes this region or branch the room a group inside it fills when maximized.
    public func maximizationScope() -> Self {
        var copy = self
        copy.scope = true
        return copy
    }
}
