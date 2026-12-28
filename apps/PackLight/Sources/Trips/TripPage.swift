// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct TripPage: View {
    let model: Planner

    var body: some View {
        GeometryReader { room in
            let beside = room.size.width >= 580 && room.size.height <= 470
            let width = Room.widths.value(at: room.size.width)
            let column = beside ? 1 : 0
            let summary = min(228.0, room.size.width * 0.32)
            Grid {
                if model.editor == .trip || model.editor == .rename {
                    NameField(model: model).gridColumnSpan(column + 1)
                } else if let notice = model.notice {
                    HStack {
                        Text(notice).font(.size(14)).alignment(vertical: .center)
                            .accessibilityIdentifier("notice")
                        Spacer()
                        Button("Dismiss") { model.notice = nil }.width(74).height(34)
                    }.padding(10).background(Paint.tint).gridColumnSpan(column + 1)
                }
                if beside {
                    summaryColumn(height: room.size.height).gridRow(1)
                }
                ScrollView {
                    content(width, beside: beside, height: room.size.height)
                }
                .scrollOffset(model.$offset)
                .samples(\.layoutFrame[in: .global]) { model.viewport = $0 }
                .gridColumn(column).gridRow(1).accessibilityIdentifier("packing.scroll")
            }
            .columns(beside ? [.fixed(summary), .fill] : [.fill])
            .rows(.automatic, .fill)
        }
        .onChanged(model.searching, policy: .cancelPrevious) { try await model.followSearch() }
        .pageBackground(Paint.page)
        .pageTitle(model.trip.name)
    }

    private func summaryColumn(height: Double) -> some View {
        let compact = height < 260
        return ScrollView {
            Grid {
                TripCover(trip: model.trip, layout: compact ? .compact : .summary)
                WeightCard(model: model, layout: .short).gridRow(1)
            }
            .rows(.proportional(compact ? 29 : 36), .proportional(compact ? 71 : 64))
            .rowSpacing(8)
            .padding(start: 12, top: 8, end: 0, bottom: 8)
            .height(max(220, height))
        }
    }

    private func content(_ width: Room, beside: Bool, height: Double) -> some View {
        let wide = !beside && width.wide
        return Grid {
            if !beside {
                TripCover(trip: model.trip, layout: width.small ? .narrow : .banner)
                    .gridColumnSpan(wide ? 2 : 1)
                WeightCard(model: model, layout: wide ? .tall : .wide)
                    .gridRow(1).alignment(vertical: .top)
            }
            PackingTable(model: model, small: beside || width.small)
                .gridColumn(wide ? 1 : 0).gridRow(beside ? 0 : wide ? 1 : 2)
                .minimumHeight(model.reservedHeight > 0 ? max(height, model.reservedHeight) : 0)
                .accessibilityIdentifier("items.panel")
                .alignment(vertical: .top)
                .samples(\.layoutFrame.y) { model.listTop = $0 }
        }
        .columns(wide ? [.fixed(256), .fill] : [.fill])
        .rows(.automatic(count: beside ? 1 : wide ? 2 : 3))
        .rowSpacing(width.gap).columnSpacing(width.gap)
        .padding(horizontal: beside ? 12 : width.margin, vertical: beside ? 10 : width.gap)
        .maximumWidth(1100)
    }
}
