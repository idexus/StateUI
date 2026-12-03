// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A layout decoded from its coded form, waiting for the declaration it lands on: its archive, and how it installs
/// it there. Two are equal where they came from the same decoding.
/// Design: docs/design/core/workspace.md#a-layout-kept
struct SplitAwaitingDeclaration<Item: SplitItem>: Equatable {
    /// The archive decoded, as `encode(to:)` writes it again.
    let archive: Any
    /// Installs the archive over a layout's declaration, or throws having changed nothing a caller keeps.
    let install: (inout SplitLayout<Item>) throws -> Void
    private let number = UInt64.random(in: 1...UInt64.max)

    static func == (one: Self, other: Self) -> Bool { one.number == other.number }
}

extension SplitLayout: Codable where Item: Codable {
    /// Writes the layout as it can come back - its openings, the keys of declared openings since closed, and every
    /// arrangement's groups, selections, sizes and active groups; no declaration, no maximization, no arrangement
    /// shown.
    public func encode(to encoder: any Encoder) throws {
        try ((awaiting?.archive as? SplitLayoutArchive<Item>) ?? archive()).encode(to: encoder)
    }

    /// A layout read back, which takes its place over the declaration of the state it lands in: each region it names
    /// gets its groups, an opening declared under a key it closed stays closed. One of another version, or not a
    /// layout, throws.
    public init(from decoder: any Decoder) throws {
        let archive = try SplitLayoutArchive<Item>(from: decoder)
        guard archive.version == 1 else { throw SplitEditError.invalidArchive }
        self.init()
        awaiting = SplitAwaitingDeclaration(archive: archive) { try $0.install(archive) }
    }
}

extension SplitLayout: PersistentValue where Item: Codable {
    /// Text: the layout's coded form.
    public static var persistentKind: PersistentKind { .string }

    /// The layout's coded form as text; nothing where an item cannot be written down, which keeps nothing.
    public var persistentValue: MemberValue {
        guard let text = try? JSONText.write(self) else {
            complain("a workspace layout holds an item that cannot be written down: it is not kept")
            return .nothing
        }
        return .string(text)
    }

    /// The layout the text holds, landing over its state's declaration; nil for text that is no layout of this
    /// version, which leaves the declared one.
    public init?(persistentValue: MemberValue) {
        guard let text = persistentValue.string, let read = JSONText.read(Self.self, from: text) else { return nil }
        self = read
    }
}

extension SplitLayout: LaidOverDeclaration {
    /// A decoded layout installed over the standing one's declaration - the standing one where it does not fit; a
    /// copy of the standing layout keeping every number the standing one gave, so none is given twice; any other
    /// itself.
    /// Design: docs/design/core/workspace.md#a-layout-kept
    func laid(over standing: SplitLayout) -> SplitLayout {
        if let awaiting {
            var draft = standing
            draft.awaiting = nil
            guard (try? awaiting.install(&draft)) != nil else { return standing }
            draft.revision = standing.revision + 1
            draft.instance = SplitLayoutInstance()
            return draft
        }
        guard instance.number == standing.instance.number,
              lastTab < standing.lastTab || lastNode < standing.lastNode || lastRegion < standing.lastRegion
        else { return self }
        var kept = self
        (kept.lastTab, kept.lastNode, kept.lastRegion) = (
            max(lastTab, standing.lastTab), max(lastNode, standing.lastNode), max(lastRegion, standing.lastRegion))
        return kept
    }
}
