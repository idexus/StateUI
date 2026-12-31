// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct TripPage: View {
    let model: Planner

    private enum Layout: Sendable {
        case phone, medium, wide, compactLandscape

        static let widths = Thresholds(Self.phone).from(540, .medium).from(768, .wide)
        var beside: Bool { self == .compactLandscape }
        var gap: Double { self == .phone ? 12 : 18 }
        var margin: Double { self == .phone || beside ? 12 : 22 }
        var columns: Thresholds<[GridTracks]> {
            guard beside else { return Thresholds([.fill]) }
            return Thresholds([.proportional(32), .proportional(68)]).from(228 / 0.32, [.fixed(228), .fill])
        }
    }

    var body: some View {
        Adaptive { size in
            if size.width >= 580 && size.height <= 470 {
                return Layout.compactLandscape
            }
            return Layout.widths.value(at: size.width)
        } content: { layout in
            page(layout)
        }
        .onChanged(model.searching, policy: .cancelPrevious) { try await model.followSearch() }
        .pageBackground(Paint.page)
        .pageTitle(model.trip.name)
    }

    private func page(_ layout: Layout) -> some View {
        let column = layout.beside ? 1 : 0
        return Grid {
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
            if layout.beside {
                GeometryReader { room in
                    summaryColumn(height: room.size.height)
                }
                .gridRow(1)
            }
            ScrollView {
                content(layout)
            }
            .scrollOffset(model.$offset)
            .samples(\.scrollOffset) { model.displayedOffset = $0 }
            .onFramesChanged(for: Planner.Section.self) { model.sections = $0 }
            .samples(\.layoutFrame[in: .global]) { model.viewport = $0 }
            .gridColumn(column).gridRow(1).accessibilityIdentifier("packing.scroll")
        }
        .columns(byWidth: layout.columns)
        .rows(.automatic, .fill)
    }

    private static let covers = Thresholds(TripCover.Layout.compact).from(260, .summary)

    private func summaryColumn(height: Double) -> some View {
        let cover = Self.covers.value(at: height)
        let compact = cover == .compact
        return ScrollView {
            Grid {
                TripCover(trip: model.trip, layout: cover)
                WeightCard(model: model, layout: .short).gridRow(1)
            }
            .rows(.proportional(compact ? 29 : 36), .proportional(compact ? 71 : 64))
            .rowSpacing(8)
            .padding(start: 12, top: 8, end: 0, bottom: 8)
            .height(max(220, height))
        }
    }

    private func content(_ layout: Layout) -> some View {
        let wide = layout == .wide
        let beside = layout.beside
        return Grid {
            if !beside {
                TripCover(trip: model.trip, layout: layout == .phone ? .narrow : .banner)
                    .gridColumnSpan(wide ? 2 : 1)
                WeightCard(model: model, layout: wide ? .tall : .wide)
                    .gridRow(1).alignment(vertical: .top)
            }
            ZStack {
                PackingTable(model: model, small: beside || layout == .phone)
                    .alignment(vertical: .top)
                    .accessibilityIdentifier("items.panel")
                    .frameKey(Planner.Section.items)
            }
            .gridColumn(wide ? 1 : 0).gridRow(beside ? 0 : wide ? 1 : 2)
            .minimumHeight(model.reservedHeight)
            // Only the scroll offset should animate while the keyboard changes the available room.
            .motionLaw(.none, .height)
            .layoutBody(.none)
            .accessibilityIdentifier("items.region")
            .alignment(vertical: .top)
        }
        .columns(wide ? [.fixed(256), .fill] : [.fill])
        .rows(.automatic(count: beside ? 1 : wide ? 2 : 3))
        .rowSpacing(layout.gap).columnSpacing(layout.gap)
        .padding(horizontal: layout.margin, vertical: beside ? 10 : layout.gap)
        .maximumWidth(1100)
    }
}
