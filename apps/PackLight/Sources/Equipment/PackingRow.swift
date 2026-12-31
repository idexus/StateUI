// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct PackingRow: View {
    let model: Planner
    let item: Item
    let small: Bool
    @Environment(\.device) private var device

    var body: some View {
        let row = ZStack {
            if model.editor == .item(item.id) {
                ItemEditor(model: model, item: item)
            } else {
                summary
                Rectangle().fill(Paint.edge).height(1).alignment(vertical: .top)
            }
        }
        .accessibilityIdentifier("row.\(item.id)")
        return model.canMove ? row.dragValue(item.id, in: model.drag) : row
    }

    private var summary: some View {
        Grid {
            if model.canMove && !small {
                Image("grip.png").width(16).height(32)
                    .alignment(horizontal: .center, vertical: .center)
            }
            check.gridColumn(1)
            details.gridColumn(2)
            quantity.gridColumn(3)
            if !small {
                Text(Weight.label(item.mass, pounds: model.pounds))
                    .font(.size(15).weight(.semibold))
                    .textAlignment(horizontal: .end)
                    .accessibilityIdentifier("total.\(item.id)")
                    .gridColumn(4).alignment(vertical: .center)
            }
        }
        .columns(small ? [.fixed(0), .fixed(36), .fill, .fixed(91)] :
                  [.fixed(22), .fixed(40), .fill, .fixed(108), .fixed(88)])
        .rows(.fill)
        .columnSpacing(small ? 2 : 8)
        .height(small ? 64 : 68)
    }

    private var check: some View {
        Button(item.packed ? "Unpack \(item.name)" : "Pack \(item.name)") {
            model.update(item.id) { $0.packed.toggle() }
        } content: {
            Image(item.packed ? "checked.png" : "unchecked.png").width(24).height(24)
        }
        .background(Paint.clear).height(42)
        .accessibilityValue(item.packed ? "Packed" : "Not packed")
        .accessibilityIdentifier("check.\(item.id)")
        .alignment(vertical: .center)
    }

    private var details: some View {
        let description = small ? Weight.label(item.mass, pounds: model.pounds) :
            item.category.rawValue + "  ·  " + Weight.label(Int64(item.grams), pounds: model.pounds) + " each"
        var button = Button("Edit \(item.name)") {
            model.begin(.item(item.id))
        } content: {
            HStack {
                if !small {
                    Image(item.symbol).width(39).height(39).alignment(vertical: .center)
                }
                VStack {
                    Text(item.name).font(.size(small ? 14 : 16).weight(.semibold))
                        .maximumLines(1).accessibilityIdentifier("name.\(item.id)")
                    Text(item.note.isEmpty ? description : item.note).font(.size(12)).textColor(Paint.muted).maximumLines(1)
                }.spacing(4).alignment(vertical: .center)
                Spacer()
            }.spacing(12)
        }
        .height(56).background(Paint.clear)
        .alignment(vertical: .center)
        .isEnabled(model.editor == nil)
        .accessibilityValue("\(item.name), \(item.quantity), \(description)")
        .accessibilityIdentifier("edit.\(item.id)")
        // A context menu on a child competes with the row's long press on touch screens.
        if device.info.formFactor == .desktop || !model.canMove {
            button = button.contextMenu {
                Button("Edit") { model.begin(.item(item.id)) }
                Button(item.packed ? "Unpack" : "Pack") { model.update(item.id) { $0.packed.toggle() } }
                Separator()
                Button("Remove") { model.remove(item.id) }.role(.destructive)
            }
        }
        if device.honors(VisualElementContract.accessibilityActions, on: ButtonContract.self) {
            return button
                .accessibilityAction("Increase quantity") { adjust(by: 1) }
                .accessibilityAction("Decrease quantity") { adjust(by: -1) }
        }
        return button
    }

    private func adjust(by amount: Int) {
        model.update(item.id) { $0.quantity = max(1, min(99, $0.quantity + amount)) }
    }

    private var quantity: some View {
        HStack {
            Button("−") { adjust(by: -1) }
                .width(small ? 29 : 34).height(39).isEnabled(item.quantity > 1)
                .font(.size(18)).accessibilityLabel("Fewer \(item.name)")
                .accessibilityIdentifier("minus.\(item.id)")
            Text("\(item.quantity)").width(small ? 27 : 32)
                .font(.size(15).weight(.semibold)).textAlignment(horizontal: .center)
                .alignment(vertical: .center).accessibilityIdentifier("quantity.\(item.id)")
            Button("+") { adjust(by: 1) }
                .width(small ? 29 : 34).height(39).isEnabled(item.quantity < 99)
                .font(.size(18)).accessibilityLabel("More \(item.name)")
                .accessibilityIdentifier("plus.\(item.id)")
        }
        .spacing(0).background(Paint.field).shape(.roundedRectangle(10))
        .alignment(horizontal: .center, vertical: .center)
    }
}

private extension Item {
    var symbol: ImageSource {
        switch name {
        case "Tent": "tent.png"
        case "Sleeping bag": "sleeping.png"
        case "Rain jacket": "jacket.png"
        case "Water bottle": "bottle.png"
        default:
            switch category {
            case .gear: "pack.png"
            case .clothing: "jacket.png"
            case .food: "food.png"
            case .personal: "personal.png"
            }
        }
    }
}
