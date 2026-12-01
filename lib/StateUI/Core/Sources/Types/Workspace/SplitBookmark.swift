// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a tab, a group or groups hold, written to open them in another window: each group's resources in their order
/// and the one it shows, and the axes, sizes and shares between groups. It names resources by the application's keys
/// and holds no tab or group number; the window opening it gives fresh ones. Every bookmark names at least one
/// resource, and one read from a coding is checked as it is read.
///
///     if let mark = selection.bookmark(mapping: { "\($0.number)" }) {
///         try layout.open(mark, in: notes) { Note(key: $0) }
///     }
public struct SplitBookmark<Resource: Codable & Hashable>: Codable, Hashable {
    let root: Part

    /// One group holding one tab, the bookmark of a single resource.
    public init(single resource: Resource) {
        root = Part(tabs: [resource], selected: 0)
    }

    init?(_ root: Part) {
        guard !root.resources.isEmpty else { return nil }
        self.root = root
    }

    /// The one resource of a bookmark of one group holding one tab; nil for any other.
    public var singleResource: Resource? {
        guard let resources = root.tabs, resources.count == 1 else { return nil }
        return resources[0]
    }

    /// Every resource, group after group in the order they stand.
    public var resources: [Resource] { root.resources }

    /// The resource each group shows, group after group in the order they stand.
    public var selectedResources: [Resource] { root.shown }

    /// A group with its resources and the position of the one it shows, or a branch with its axis, parts and the
    /// share of the room its adjusted parts leave; and the size it takes along its parent.
    struct Part: Codable, Hashable {
        var tabs: [Resource]?
        var selected: Int?
        var axis: String?
        var children: [Part]?
        var size: SplitSize?
        var slack: Double?
    }

    private enum CodingKeys: CodingKey { case version, root }

    /// Reads a bookmark, refusing one of another version, one naming no resource, and one no layout can stand.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard try container.decode(Int.self, forKey: .version) == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: container, debugDescription: "Another version.")
        }
        let root = try container.decode(Part.self, forKey: .root)
        guard root.isValid(), !root.resources.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .root, in: container, debugDescription: "No layout.")
        }
        self.root = root
    }

    /// Writes the bookmark with its version.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(1, forKey: .version)
        try container.encode(root, forKey: .root)
    }

    /// The bookmark as JSON text, its members in one order, so equal bookmarks are one text. Throws what a resource's
    /// own encoding throws.
    public var json: String {
        get throws { try JSONText.write(self) }
    }

    /// The bookmark a JSON text says, in any spelling; nil for text that is no bookmark, checked as `init(from:)`
    /// checks one.
    public init?(json: String) {
        guard let read = JSONText.read(Self.self, from: json) else { return nil }
        self = read
    }

    /// The bookmark naming each resource by what `resource` gives; nil where it gives nothing for one.
    func map<Other>(_ resource: (Resource) -> Other?) -> SplitBookmark<Other>? {
        root.map(resource).flatMap(SplitBookmark<Other>.init)
    }
}

extension SplitBookmark.Part {
    var resources: [Resource] { tabs ?? (children ?? []).flatMap(\.resources) }

    var shown: [Resource] {
        if let tabs { return selected.map { [tabs[$0]] } ?? [] }
        return (children ?? []).flatMap(\.shown)
    }

    /// Whether a layout can stand the part `depth` levels down: a group showing one of its resources, or none when it
    /// holds none; a branch of an axis, at least two parts and a share no less than nothing; every size one a
    /// declaration and a divider can make.
    func isValid(depth: Int = 0) -> Bool {
        guard depth < 64, size.map({ SplitLayoutSize(archived: $0) != nil }) ?? true else { return false }
        if let tabs, axis == nil, children == nil, slack == nil {
            return selected.map(tabs.indices.contains) ?? tabs.isEmpty
        }
        guard let axis, Orientation(archived: axis) != nil, let children, children.count >= 2, selected == nil,
              slack.map({ $0.isFinite && $0 >= 0 }) ?? true
        else { return false }
        return children.allSatisfy { $0.isValid(depth: depth + 1) }
    }

    func map<Other>(_ resource: (Resource) -> Other?) -> SplitBookmark<Other>.Part? {
        if let tabs {
            let mapped = tabs.compactMap(resource)
            return mapped.count == tabs.count ? .init(tabs: mapped, selected: selected, size: size) : nil
        }
        var parts: [SplitBookmark<Other>.Part] = []
        for child in children ?? [] {
            guard let part = child.map(resource) else { return nil }
            parts.append(part)
        }
        return .init(axis: axis, children: parts, size: size, slack: slack)
    }
}

extension SplitBookmark: Sendable where Resource: Sendable {}
extension SplitBookmark.Part: Sendable where Resource: Sendable {}
