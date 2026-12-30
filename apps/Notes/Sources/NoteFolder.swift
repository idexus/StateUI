// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

struct SavedNote: Codable {
    let id: UUID
    let startedAt: Date
    var changedAt: Date?
    let text: String
}

struct NoteFolder {
    let url: URL

    func read() throws -> (notes: [SavedNote], unreadableFiles: [String]) {
        try createIfMissing()
        var notes: [SavedNote] = []
        var unreadableFiles: [String] = []
        let files = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "json" {
            do {
                var note = try JSONDecoder().decode(SavedNote.self, from: Data(contentsOf: file))
                guard file.lastPathComponent == filename(for: note.id) else {
                    unreadableFiles.append(file.lastPathComponent)
                    continue
                }
                // Files without an edit date still carry the time of the last write.
                if note.changedAt == nil {
                    note.changedAt = try file.resourceValues(forKeys: [.contentModificationDateKey])
                        .contentModificationDate
                }
                notes.append(note)
            } catch {
                unreadableFiles.append(file.lastPathComponent)
            }
        }
        return (notes, unreadableFiles.sorted())
    }

    func write(_ note: SavedNote) throws {
        try createIfMissing()
        let file = url.appendingPathComponent(filename(for: note.id))
        try JSONEncoder().encode(note).write(to: file, options: .atomic)
    }

    private func filename(for id: UUID) -> String {
        "\(id.uuidString).json"
    }

    private func createIfMissing() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
