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

    /// The highest group, branch and tab numbers the layout has given, which a restored layout never gives again.
    public var lastNode: UInt64
    public var lastTab: UInt64

    /// One opening: its identity, its item, and the key its declaration gave it.
    public struct Opening: Codable, Equatable {
        public var id: SplitTabID
        public var item: Item
        public var key: String?
    }

    /// One arrangement: its regions' groups by region key, every group and branch, and the active group.
    public struct Arrangement: Codable, Equatable {
        /// `landscape` or `portrait`.
        public var variant: String
        public var regions: [Region]
        public var nodes: [Node]
        public var active: SplitNodeID?
        /// The sizes the user gave the slots between regions, by the slot's place: child positions from the root.
        public var regionSlots: [RegionSlot]
    }

    /// A region's tree of groups, the region named by its key; nil names the one region of a single-domain layout.
    public struct Region: Codable, Equatable {
        public var key: String?
        public var root: SplitNodeID
    }

    /// A group with its tabs and the one it shows, or a branch with its axis and children; and the slot it stands in.
    public struct Node: Codable, Equatable {
        public var id: SplitNodeID
        public var tabs: [SplitTabID]?
        public var selected: SplitTabID?
        public var axis: String?
        public var children: [SplitNodeID]?
        public var size: Length?
    }

    /// A user's adjustment of a slot between regions, where the declaration has the same branch.
    public struct RegionSlot: Codable, Equatable {
        public var path: [Int]
        public var length: Length
    }

    /// A slot's length as declared or adjusted: `fixed`, `fill`, `automatic` or `proportional` with its value, and
    /// what the user made of it.
    public struct Length: Codable, Equatable {
        public var kind: String
        public var value: Double
        public var minimum: Double
        public var maximum: Double?
        public var adjusted: AdjustedLength?
    }

    /// The length the user adjusted a slot to.
    public struct AdjustedLength: Codable, Equatable {
        public var kind: String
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
