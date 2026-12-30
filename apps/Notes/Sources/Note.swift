// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI

@MainActor
final class Note {
    let id: UUID
    let startedAt: Date
    var changedAt: Date
    @State var text: String
    @State var savingProblem: String?

    init(text: String = "") {
        id = UUID()
        startedAt = Date()
        changedAt = startedAt
        _text = State(wrappedValue: text)
        _savingProblem = State(wrappedValue: nil)
    }

    init(_ saved: SavedNote) {
        id = saved.id
        startedAt = saved.startedAt
        changedAt = saved.changedAt ?? saved.startedAt
        _text = State(wrappedValue: saved.text)
        _savingProblem = State(wrappedValue: nil)
    }

    var title: String {
        let lines = text.split(whereSeparator: \.isNewline).lazy
            .map { $0.trimmingCharacters(in: .whitespaces) }
        return lines.first { !$0.isEmpty } ?? "New note"
    }
}
