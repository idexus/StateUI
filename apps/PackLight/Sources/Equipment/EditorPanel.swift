// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// The draft stays beside the row it belongs to while the list changes order.
struct ItemEditor: View {
    let model: Planner
    let item: Item?
    @State private var field = Control<TextField>()

    var body: some View {
        VStack {
            Grid {
                TextField(model.$draft.name)
                    .control(field).placeholder("Item name")
                    .font(.size(16).weight(.semibold))
                    .accessibilityLabel("Item name").accessibilityIdentifier("draft.name")
                    .onSubmitted(model.save).minimumHeight(46)
                    .onCreated { try await field.focus() }
                if let item {
                    Button {
                        model.remove(item.id)
                    } label: {
                        Label("Remove item", icon: .delete)
                    }
                    .shows(.iconOnly).role(.destructive)
                    .accessibilityIdentifier("delete").minimumHeight(44).gridColumn(1)
                }
            }
            .columns(.fill, .automatic).rows(.automatic).columnSpacing(6)
            TextField(model.$draft.note).placeholder("Add a note")
                .accessibilityLabel("Note").accessibilityIdentifier("draft.note")
                .onSubmitted(model.save).minimumHeight(44)
            Grid {
                GramField(model: model)
                Text("g each").font(.size(12)).textColor(Paint.muted).alignment(vertical: .center)
                    .gridColumn(1)
                Picker(Category.allCases, selection: model.$draft.category) { $0.rawValue }
                    .accessibilityLabel("Category").accessibilityIdentifier("draft.category")
                    .minimumHeight(44).gridColumn(2)
            }
            .columns(.fixed(78), .automatic, .fill).rows(.automatic).columnSpacing(8)
            Validation(model: model)
        }
        .padding(10).spacing(6)
        .background(Paint.tint).shape(.roundedRectangle(14))
        .samples(\.layoutFrame[in: .global]) { model.reveal($0) }
        .accessibilityIdentifier("draft.item")
    }
}

struct NameField: View {
    let model: Planner
    @State private var field = Control<TextField>()

    var body: some View {
        VStack {
            TextField(model.$draft.name).placeholder("Trip name")
                .control(field)
                .accessibilityLabel("Trip name").accessibilityIdentifier("draft.name")
                .onSubmitted(model.save).minimumHeight(46)
                .onCreated { try await field.focus() }
            Validation(model: model)
        }.padding(12)
    }
}

struct GramField: View {
    let model: Planner
    var body: some View {
        TextField(model.$draft.grams)
            .placeholder("Grams").accessibilityLabel("Grams")
            .accessibilityIdentifier("draft.grams")
            .onSubmitted(model.save).minimumHeight(44)
    }
}

struct Validation: View {
    let model: Planner
    var body: some View {
        VStack {
            if model.draft.title.utf8.count > 512 || model.draft.detail.utf8.count > 512 {
                Text("Shorten the name or note.").font(.size(13)).textColor(Paint.rust)
            } else if !model.draft.grams.isEmpty && model.draft.weight == nil {
                Text("Enter a whole number from 1 to 99999 g.").font(.size(13)).textColor(Paint.rust)
                    .accessibilityIdentifier("draft.error")
            }
        }
    }
}
