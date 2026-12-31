// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI

@MainActor
final class Notebook {
    @State private(set) var notes: [Note]
    let readingProblem: String?
    private let folder: NoteFolder
    private var lastEdit: Date

    init(folder: NoteFolder) {
        self.folder = folder
        do {
            let found = try folder.read()
            _notes = State(wrappedValue: found.notes.map { Note($0) }.sorted { $0.changedAt > $1.changedAt })
            readingProblem = found.unreadableFiles.isEmpty ? nil : """
                Some notes could not be opened. Their files are untouched in \(folder.url.path):
                \(found.unreadableFiles.joined(separator: ", "))
                """
        } catch {
            _notes = State(wrappedValue: [])
            readingProblem = "Your notes could not be opened. \(error.localizedDescription)"
        }
        lastEdit = _notes.wrappedValue.first?.changedAt ?? .distantPast
    }

    func note(_ id: UUID?) -> Note? {
        notes.first { $0.id == id }
    }

    func startNote() -> Note {
        let note = notes.first { $0.text.isEmpty } ?? Note()
        moveToTop(note)
        return note
    }

    func noteChanged(_ note: Note) {
        // Keep the order across a restart even when two edits share a clock tick or the clock moves back.
        lastEdit = max(Date(), Date(timeIntervalSinceReferenceDate: lastEdit.timeIntervalSinceReferenceDate.nextUp))
        note.changedAt = lastEdit
        moveToTop(note)
        save(note)
    }

    private func moveToTop(_ note: Note) {
        guard notes.first !== note else { return }
        notes = [note] + notes.filter { $0 !== note }
    }

    func save(_ note: Note) {
        do {
            try folder.write(SavedNote(
                id: note.id, startedAt: note.startedAt, changedAt: note.changedAt, text: note.text))
            note.savingProblem = nil
        } catch {
            note.savingProblem = error.localizedDescription
        }
    }
}
