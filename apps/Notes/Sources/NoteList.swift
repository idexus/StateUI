// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI

struct NoteList: View {
    let notebook: Notebook
    @Binding var openNote: UUID?
    @State private var list = Control<ItemsView<UUID>>()

    var body: some View {
        Grid {
            if let problem = notebook.readingProblem {
                Text(problem)
                    .padding(12)
                    .accessibilityIdentifier("notes.readingProblem")
            }
            ItemsView(notebook.notes, id: \.id) { note in
                NoteRow(note: note)
            }
            .selection($openNote)
            .control(list)
            .accessibilityLabel("Notes")
            .gridRow(1)
        }
        .rows(.automatic, .fill)
        .onChanged(notebook.notes.first?.id, policy: .cancelPrevious) { _, top in
            if let top, top == openNote { try await list.scroll(to: top, alignment: .start) }
        }
    }
}

private struct NoteRow: View {
    let note: Note

    var body: some View {
        VStack {
            Text(note.title)
                .maximumLines(1)
                .accessibilityIdentifier("note.\(note.id)")
            if note.savingProblem != nil {
                Text("Not saved").font(.size(12))
            }
        }
        .padding(horizontal: 12, vertical: 8)
    }
}
