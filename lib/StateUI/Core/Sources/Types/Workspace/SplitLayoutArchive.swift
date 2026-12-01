// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a workspace keeps of itself to come back as the same window: every opening with its item and the key it was
/// declared under, the keys of declared openings since closed, and each arrangement's groups, selections and sizes
/// by region key. It holds no view, no handler, no focus and no maximization; which arrangement shows is the room's.
///
///     let kept = layout.archive()
///     var restored = SplitLayout<Note>(regions: notesPreset)
///     try restored.restore(from: kept)
public struct SplitLayoutArchive<Item: SplitItem & Codable>: Codable, Equatable {
    /// The form this archive is written in; a layout restores only the one it writes.
    public var version: Int

    /// Every opening, in the order it was opened.
    public var openings: [Opening]

    /// The keys of declared openings since closed, which a newer declaration naming them does not open again.
    public var closedKeys: [String]

    /// Each arrangement the layout keeps: one, or the landscape and the portrait one.
    public var arrangements: [Arrangement]

    /// The highest group and branch number the layout has given, which a restored layout never gives again.
    public var lastNode: UInt64
    /// The highest tab number the layout has given, which a restored layout never gives again.
    public var lastTab: UInt64

    /// One opening: its identity, its item, and the key its declaration gave it.
    public struct Opening: Codable, Equatable {
        /// The opening's number in its layout.
        public var id: SplitTabID
        /// What it opens.
        public var item: Item
        /// The key its declaration gave it; nil for one opened since.
        public var key: String?
    }

    /// One arrangement: its regions' groups by region key, every group and branch, and the active group.
    public struct Arrangement: Codable, Equatable {
        /// `landscape` or `portrait`.
        public var variant: String
        /// Each region's tree of groups.
        public var regions: [Region]
        /// Every group and branch of those trees.
        public var nodes: [Node]
        /// The group the user worked in last.
        public var active: SplitNodeID?
        /// The sizes the user gave the slots between regions, by the slot's place: child positions from the root.
        public var regionSlots: [RegionSlot]
    }

    /// A region's tree of groups, the region named by its key; nil names the one region of a single-domain layout.
    public struct Region: Codable, Equatable {
        /// The region's key in its declaration.
        public var key: String?
        /// The group or branch at the top of its tree.
        public var root: SplitNodeID
    }

    /// A group with its tabs and the one it shows, or a branch with its axis and children; and the slot it stands in.
    public struct Node: Codable, Equatable {
        /// The group's or branch's number.
        public var id: SplitNodeID
        /// A group's tabs in their order; nil for a branch.
        public var tabs: [SplitTabID]?
        /// The tab a group shows; nil for an empty group or a branch.
        public var selected: SplitTabID?
        /// A branch's axis, `horizontal` or `vertical`; nil for a group.
        public var axis: String?
        /// A branch's children in their order; nil for a group.
        public var children: [SplitNodeID]?
        /// The slot it stands in, where it has its own.
        public var size: Length?
        /// A branch's share of the room its adjusted slots leave; nil where it keeps none.
        public var slack: Double?
        /// Whether a maximization of a group under it fills it rather than the whole workspace.
        public var maximizationScope: Bool?
    }

    /// A user's adjustment of a slot between regions, where the declaration has the same branch.
    public struct RegionSlot: Codable, Equatable {
        /// The slot's place: each child's position from the region arrangement's root.
        public var path: [Int]
        /// Its length, as declared and as adjusted.
        public var length: Length
    }

    /// A slot's length as declared: `fixed`, `automatic` or `proportional` with its value, its bounds, and what the
    /// user made of it.
    public struct Length: Codable, Equatable {
        /// `fixed`, `automatic` or `proportional`.
        public var kind: String
        /// The points of a fixed length, the share of a proportional one.
        public var value: Double
        /// The least the slot takes.
        public var minimum: Double
        /// The most it takes; nil for no bound.
        public var maximum: Double?
        /// What the user made of it; nil where they left it.
        public var adjusted: AdjustedLength?
    }

    /// The length the user adjusted a slot to.
    public struct AdjustedLength: Codable, Equatable {
        /// `fixed`, `automatic` or `proportional`.
        public var kind: String
        /// The points of a fixed length, the share of a proportional one.
        public var value: Double
    }
}

extension SplitLayoutArchive.Opening: Sendable where Item: Sendable {}
extension SplitLayoutArchive: Sendable where Item: Sendable {}
extension SplitLayoutArchive.Arrangement: Sendable {}
extension SplitLayoutArchive.Region: Sendable {}
extension SplitLayoutArchive.Node: Sendable {}
extension SplitLayoutArchive.RegionSlot: Sendable {}
extension SplitLayoutArchive.Length: Sendable {}
extension SplitLayoutArchive.AdjustedLength: Sendable {}
