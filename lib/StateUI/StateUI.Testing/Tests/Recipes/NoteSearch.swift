// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct NoteSearch: View {
    private struct Note {
        let id: Int
        let title: String
        let archived: Bool
    }

    private let notes = [
        Note(id: 1, title: "Milk", archived: false),
        Note(id: 2, title: "Almonds", archived: false),
        Note(id: 3, title: "Lime", archived: false),
        Note(id: 4, title: "Bread", archived: false),
        Note(id: 5, title: "Milk powder", archived: true)
    ]
    @State private var query = ""
    @State private var byTitle = false

    private var visibleNotes: [Note] {
        let words = query.lowercased()
        let isBlank = words.allSatisfy(\.isWhitespace)
        let matches = notes.filter {
            !$0.archived && (isBlank || $0.title.lowercased().contains(words))
        }
        return byTitle ? matches.sorted { $0.title < $1.title } : matches
    }

    var body: some View {
        VStack {
            SearchField($query).placeholder("Find a note").accessibilityIdentifier("query")
            Toggle("Sort by title", isOn: $byTitle).accessibilityIdentifier("sort")
            let results = visibleNotes
            if results.isEmpty {
                Text("No notes with those words").accessibilityIdentifier("empty")
            }
            ForEach(results, id: \.id) { note in
                Text(note.title).accessibilityIdentifier("note.\(note.id)")
            }
        }
    }
}
