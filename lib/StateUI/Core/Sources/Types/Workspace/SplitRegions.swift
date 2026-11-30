// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The fixed arrangement of workspace regions and the initial groups in each.
public struct SplitRegions<Item: SplitItem> {
    let preset: SplitPreset<SplitRegionPreset<Item>>

    /// A named region that accepts items of one domain. Each region key in the layout must be unique.
    public static func region(_ key: String, title: String, accepting domain: Item.Domain, content: SplitGroups<Item>) -> Self {
        Self(preset: SplitPreset(content: .leaf(SplitRegionPreset(key: key, title: title, domain: domain, groups: content.preset))))
    }

    /// Places two or more regions or branches side by side in reading order.
    public static func columns(_ first: Self, _ second: Self, _ rest: Self...) -> Self {
        Self(preset: SplitPreset(content: .branch(.horizontal, ([first, second] + rest).map(\.preset))))
    }

    /// Places two or more regions or branches from top to bottom.
    public static func rows(_ first: Self, _ second: Self, _ rest: Self...) -> Self {
        Self(preset: SplitPreset(content: .branch(.vertical, ([first, second] + rest).map(\.preset))))
    }

    /// Gives this region or region branch its initial length and bounds along its parent's axis.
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
