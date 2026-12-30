// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct NotePage: View {
    let note: Note
    let notebook: Notebook
    let editor: Control<TextEditor>

    var body: some View {
        Grid {
            if let problem = note.savingProblem {
                VStack {
                    Text("This note is not saved. Your words stay here until you quit. \(problem)")
                        .accessibilityIdentifier("note.savingProblem")
                    Button("Try again") { notebook.save(note) }
                        .alignment(horizontal: .start)
                        .accessibilityIdentifier("note.saveAgain")
                }
                .spacing(8)
                .margin(start: 0, top: 0, end: 0, bottom: 12)
            }
            TextEditor(note.$text)
                .onTextChanged { _ in notebook.noteChanged(note) }
                .placeholder("Write a note")
                .font(.size(16))
                .control(editor)
                .accessibilityLabel("Note")
                .accessibilityIdentifier("note.text")
                .gridRow(1)
        }
        .rows(.automatic, .fill)
        .padding(16)
    }
}
