// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

enum Category: String, CaseIterable, Sendable {
    case gear = "Gear"
    case clothing = "Clothing"
    case food = "Food & water"
    case personal = "Personal"
}

struct Item: Equatable, Sendable {
    var id: Int
    var name: String
    var category: Category
    var grams: Int
    var quantity: Int
    var packed: Bool
    var note = ""

    var mass: Int64 { Int64(grams) * Int64(quantity) }
}

struct Trip: Equatable, Sendable {
    let id: Int
    var name: String
    var items: [Item]

    var packed: [Item] { items.filter(\.packed) }
    var mass: Int64 { packed.reduce(0) { $0 + $1.mass } }

    static let examples = [
        Trip(id: 1, name: "Dolomites weekend", items: [
            Item(id: 1, name: "Backpack", category: .gear, grams: 800, quantity: 1, packed: true),
            Item(id: 2, name: "Tent", category: .gear, grams: 2200, quantity: 1, packed: true),
            Item(id: 3, name: "Sleeping bag", category: .gear, grams: 1200, quantity: 1, packed: true),
            Item(id: 4, name: "Water bottle", category: .food, grams: 750, quantity: 1, packed: true),
            Item(id: 5, name: "Rain jacket", category: .clothing, grams: 340, quantity: 1, packed: false),
            Item(id: 6, name: "Trail mix", category: .food, grams: 150, quantity: 2, packed: false),
            Item(id: 7, name: "First aid kit", category: .personal, grams: 115, quantity: 1, packed: false),
        ]),
        Trip(id: 2, name: "Coastal walk", items: [
            Item(id: 8, name: "Daypack", category: .gear, grams: 530, quantity: 1, packed: true),
            Item(id: 9, name: "Sun hat", category: .clothing, grams: 95, quantity: 1, packed: true),
            Item(id: 10, name: "Water bottle", category: .food, grams: 500, quantity: 2, packed: false),
        ]),
        Trip(id: 3, name: "City break", items: [
            Item(id: 11, name: "Camera", category: .gear, grams: 625, quantity: 1, packed: true),
            Item(id: 12, name: "Travel adapter", category: .personal, grams: 85, quantity: 1, packed: false),
        ])
    ]
}

enum ItemOrder: String, CaseIterable {
    case manual = "List order"
    case weight = "Heaviest"
    case name = "Name"
}

struct ItemDraft {
    var name = ""
    var grams = ""
    var note = ""
    var category = Category.gear

    var detail: String { note.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
    var title: String { name.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    var weight: Int? {
        guard let value = Int(grams), (1...99999).contains(value) else { return nil }
        return value
    }
}
