// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI

struct MainPage: View {
    let notebook: Notebook
    @State private var openNote: UUID?
    @State private var showsList = true
    @State private var detail = Control<ZStack>()
    @State private var editor = Control<TextEditor>()

    var body: some View {
        SidebarView {
            NoteList(notebook: notebook, openNote: $openNote)
        } detail: {
            ZStack {
                if let note = notebook.note(openNote) {
                    NotePage(note: note, notebook: notebook, editor: editor)
                        .id(note.id)
                } else {
                    Text(notebook.notes.isEmpty
                        ? "No notes yet. Press New note to write one."
                        : "Choose a note, or press New note.")
                        .alignment(horizontal: .center, vertical: .center)
                        .accessibilityIdentifier("notes.noneOpen")
                }
            }
            .control(detail)
            .pageTitle("Notes")
            .toolbar {
                Button("New note", policy: .ignoreWhileRunning, action: startNote)
                    .accessibilityIdentifier("notes.new")
            }
        }
        .showsSidebar($showsList)
    }

    private func startNote() async throws {
        let opening = try detail.presentationChange { openNote = notebook.startNote().id }
        // The editor can take focus once it is on the page.
        guard try await opening.applied() else { return }
        try await editor.focus()
    }
}
