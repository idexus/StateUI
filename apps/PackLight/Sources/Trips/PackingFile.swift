// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A portable, human-readable checklist. Every import receives fresh local identities.
package struct PackingFile {
    static let maximumBytes = 1024 * 1024
    static let maximumItems = 500
    let name: String
    let items: [Item]

    init(trip: Trip) {
        name = trip.name
        items = trip.items
    }

    package var text: String {
        var lines = ["# " + name]
        for item in items {
            let mark = item.packed ? "x" : " "
            lines.append("- [\(mark)] \(item.quantity) × \(item.grams) g | \(item.category.rawValue) | \(item.name)")
            if !item.note.isEmpty { lines.append("  > " + item.note) }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    package init?(bytes: [UInt8]) {
        guard bytes.count <= Self.maximumBytes, let text = String(validating: bytes, as: UTF8.self) else { return nil }
        let lines = text.split(whereSeparator: \.isNewline)
        guard let title = lines.first, title.hasPrefix("# "), lines.count <= 2 * Self.maximumItems + 1 else { return nil }
        name = String(title.dropFirst(2))
        guard Self.valid(name) else { return nil }
        var entries: [Item] = []
        for line in lines.dropFirst() {
            if line.hasPrefix("  > ") {
                let note = String(line.dropFirst(4))
                guard Self.valid(note), entries.last?.note == "" else { return nil }
                entries[entries.count - 1].note = note
                continue
            }
            guard entries.count < Self.maximumItems else { return nil }
            let fields = line.split(separator: " | ", maxSplits: 2, omittingEmptySubsequences: false)
            guard fields.count == 3, let category = Category(rawValue: String(fields[1])),
                  Self.valid(String(fields[2])), line.hasPrefix("- [x] ") || line.hasPrefix("- [ ] ") else { return nil }
            let amounts = fields[0].dropFirst(6).split(separator: " ")
            guard amounts.count == 4, amounts[1] == "×", amounts[3] == "g",
                  let count = Int(amounts[0]), (1...99).contains(count),
                  let grams = Int(amounts[2]), (1...99999).contains(grams) else { return nil }
            entries.append(Item(id: entries.count, name: String(fields[2]), category: category,
                                grams: grams, quantity: count, packed: line.hasPrefix("- [x] ")))
        }
        items = entries
    }

    static func valid(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= 512 && name == name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
