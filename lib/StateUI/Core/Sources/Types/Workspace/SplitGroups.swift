// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The initial tree of groups in one workspace region.
public struct SplitGroups<Item: SplitItem> {
    let preset: SplitPreset<[Item]>

    /// A group containing a new opening for each item, initially selecting the first.
    public static func group(_ items: [Item]) -> Self {
        Self(preset: SplitPreset(content: .leaf(items)))
    }

    /// Places two or more groups or branches side by side in reading order.
    public static func columns(_ first: Self, _ second: Self, _ rest: Self...) -> Self {
        Self(preset: SplitPreset(content: .branch(.horizontal, ([first, second] + rest).map(\.preset))))
    }

    /// Places two or more groups or branches from top to bottom.
    public static func rows(_ first: Self, _ second: Self, _ rest: Self...) -> Self {
        Self(preset: SplitPreset(content: .branch(.vertical, ([first, second] + rest).map(\.preset))))
    }

    /// Gives this slot its initial length and bounds along its parent's axis.
    public func size(_ length: GridLength = .fill, minimum: Double = 0, maximum: Double? = nil) -> Self {
        Self(preset: preset.sized(length, minimum: minimum, maximum: maximum))
    }

    /// Makes this branch the room a group inside it fills when maximized.
    public func maximizationScope() -> Self {
        var copy = preset
        copy.scope = true
        return Self(preset: copy)
    }
}
