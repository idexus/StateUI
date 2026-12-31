// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct PackingTable: View {
    let model: Planner
    let small: Bool
    @State private var frames: FrameSet<Int>?
    @State private var preview: Move?

    private struct Move: Equatable {
        let source: Int
        let destination: Int
    }

    var body: some View {
        let items = model.visible
        VStack {
            HStack {
                Text("Items").font(.size(20).weight(.bold)).alignment(vertical: .center)
                ZStack {
                    Text("\(items.count)").font(.size(13).weight(.semibold))
                        .textColor(Paint.accent)
                        .accessibilityIdentifier("items.count")
                }
                .padding(horizontal: 8, vertical: 3)
                .background(Paint.tint).shape(.roundedRectangle(11))
                .alignment(vertical: .center)
                Spacer()
                Picker(ItemOrder.allCases, selection: model.$order) { $0.rawValue }
                    .kind(.menu).accessibilityLabel("Sort items")
                    .accessibilityIdentifier("sort").width(126).minimumHeight(36)
            }.spacing(8)
            if model.editor == .item(nil) {
                ItemEditor(model: model, item: nil)
            }
            if items.isEmpty && model.editor != .item(nil) {
                Text(model.search.isEmpty ? "Add the first item for this trip." : "No matching items")
                    .textColor(Paint.muted).padding(20)
            } else {
                ZStack {
                    VStack {
                        ForEach(items, id: \.id) { item in
                            PackingRow(model: model, item: item, small: small)
                                .frameKey(item.id)
                                .background(preview?.destination == item.id ? Paint.tint : Paint.card)
                        }
                    }.spacing(0)
                }
                .onFramesChanged(for: Int.self) { frames = $0 }
                .onLocalDrop(in: model.drag, proposing: proposal, preview: $preview) { move in
                    model.move(move.source, to: move.destination)
                }
            }
        }
        .padding(small ? 12 : 20).spacing(13)
        .background(Paint.card).shape(.roundedRectangle(18))
    }

    private func proposal(_ drop: LocalDropUpdate<Int>) -> Move? {
        guard model.canMove, let frames,
              let target = model.trip.items.first(where: { frames.contains(drop.at, in: $0.id) }),
              target.id != drop.value else { return nil }
        return Move(source: drop.value, destination: target.id)
    }
}
