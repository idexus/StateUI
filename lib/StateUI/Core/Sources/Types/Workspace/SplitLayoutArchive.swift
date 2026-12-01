// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a workspace keeps of itself to come back as the same window: every opening with its item and the key it was
/// declared under, the keys of declared openings since closed, and each arrangement's groups, selections and sizes
/// by region key. It holds no view, no handler, no focus and no maximization; which arrangement shows is the room's.
///
///     let kept = layout.archive()
///     var reopened = SplitLayout<Note>(regions: notesPreset)
///     try reopened.unarchive(kept)
public struct SplitLayoutArchive<Item: SplitItem & Codable>: Codable, Equatable {
    /// The form this archive is written in; a layout unarchives only the one it writes.
    public var version: Int

    /// Every opening, in the order it was opened.
    public var openings: [Opening]

    /// The keys of declared openings since closed, which a newer declaration naming them does not open again.
    public var closedKeys: [String]

    /// Each arrangement the layout keeps: one, or the landscape and the portrait one.
    public var arrangements: [Arrangement]

    /// The highest group and branch number the layout has given, which an unarchived layout never gives again; at
    /// most `Int64.max`, as every number the archive holds.
    public var lastNode: UInt64
    /// The highest tab number the layout has given, which an unarchived layout never gives again; at most
    /// `Int64.max`, as every number the archive holds.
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

    /// One arrangement: its regions' groups by region key, every group and branch, and the active groups.
    public struct Arrangement: Codable, Equatable {
        /// `landscape` or `portrait`.
        public var variant: String
        /// Each region's tree of groups.
        public var regions: [Region]
        /// Every group and branch of those trees.
        public var nodes: [Node]
        /// The group the user worked in last.
        public var active: SplitNodeID?
        /// The group the user worked in last in each domain, in the order of their numbers.
        public var activeGroups: [SplitNodeID]
        /// The sizes the user gave the regions and the branches between them.
        public var regionSizes: [RegionSize]
    }

    /// A region's tree of groups, the region named by its key; nil names the one region of a single-domain layout.
    public struct Region: Codable, Equatable {
        /// The region's key in its declaration.
        public var key: String?
        /// The group or branch at the top of its tree.
        public var root: SplitNodeID
    }

    /// A group with its tabs and the one it shows, or a branch with its axis and children; and the size it takes.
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
        /// The size it takes along its parent's axis, where it has its own.
        public var size: SplitSize?
        /// A branch's share of the room its adjusted children leave; nil where it keeps none.
        public var slack: Double?
        /// Whether a maximization of a group under it fills it rather than the whole workspace.
        public var maximizationScope: Bool?
    }

    /// The size a user gave a region or a branch between regions, named by the regions it holds. It comes back where
    /// the declaration holds the same regions in the same order at the same declared length.
    public struct RegionSize: Codable, Equatable {
        /// The keys of the regions it holds in their order: a region's own key, or every key under a branch.
        public var regions: [String]
        /// Its size as declared and as adjusted; nil where it keeps only a share.
        public var size: SplitSize?
        /// A branch's share of the room its adjusted children leave; nil where it keeps none.
        public var slack: Double?
    }
}

extension SplitLayoutArchive.Opening: Sendable where Item: Sendable {}
extension SplitLayoutArchive: Sendable where Item: Sendable {}
extension SplitLayoutArchive.Arrangement: Sendable {}
extension SplitLayoutArchive.Region: Sendable {}
extension SplitLayoutArchive.Node: Sendable {}
extension SplitLayoutArchive.RegionSize: Sendable {}
