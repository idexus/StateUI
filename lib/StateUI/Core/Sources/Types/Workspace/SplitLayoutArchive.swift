// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A layout's coded form - its openings, the keys of declared openings since closed, each arrangement's groups,
/// selections and sizes by region key, and the numbers it gave - which lands back over a declaration. It holds no
/// view, no handler, no focus and no maximization; which arrangement shows is the room's.
/// Design: docs/design/core/workspace.md#an-archive
struct SplitLayoutArchive<Item: SplitItem & Codable>: Codable, Equatable {
    var version: Int
    var openings: [Opening]
    var closedKeys: [String]
    /// One, or the landscape and the portrait one.
    var arrangements: [Arrangement]
    /// The highest numbers given, never given again; at most `Int64.max`, as every number it holds.
    var lastNode: UInt64
    var lastTab: UInt64

    /// An opening, with the key its declaration gave it; nil for one opened since.
    struct Opening: Codable, Equatable {
        var id: SplitTabID
        var item: Item
        var key: String?
    }

    /// Its regions' trees by key, every group and branch, the group worked in last and the last of each domain.
    struct Arrangement: Codable, Equatable {
        /// `landscape` or `portrait`.
        var variant: String
        var regions: [Region]
        var nodes: [Node]
        var active: SplitNodeID?
        var activeGroups: [SplitNodeID]
        var regionSizes: [RegionSize]
    }

    /// A region's tree by its key; nil names a single-domain layout's one region.
    struct Region: Codable, Equatable {
        var key: String?
        var root: SplitNodeID
    }

    /// A group - its tabs and the one it shows - or a branch - its axis and children - with its size and its share.
    struct Node: Codable, Equatable {
        var id: SplitNodeID
        var tabs: [SplitTabID]?
        var selected: SplitTabID?
        var axis: String?
        var children: [SplitNodeID]?
        var size: SplitSize?
        var slack: Double?
        var maximizationScope: Bool?
    }

    /// A size given a region or a branch between regions, named by the keys of the regions it holds.
    struct RegionSize: Codable, Equatable {
        var regions: [String]
        var size: SplitSize?
        var slack: Double?
    }
}

extension SplitLayoutArchive.Opening: Sendable where Item: Sendable {}
extension SplitLayoutArchive: Sendable where Item: Sendable {}
extension SplitLayoutArchive.Arrangement: Sendable {}
extension SplitLayoutArchive.Region: Sendable {}
extension SplitLayoutArchive.Node: Sendable {}
extension SplitLayoutArchive.RegionSize: Sendable {}
