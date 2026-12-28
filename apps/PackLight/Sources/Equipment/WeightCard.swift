// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CapacityKit
import StateUI

struct WeightCard: View {
    enum Layout { case tall, wide, short }
    let model: Planner
    let layout: Layout
    @State private var details = false

    var body: some View {
        let trip = model.trip
        let capacity = Capacity(used: Double(trip.mass), limit: Double(model.limit))
        VStack {
            HStack {
                Text("Pack weight").font(.size(layout == .short ? 14 : 17).weight(.bold))
                    .alignment(vertical: .center)
                Spacer()
                Button(model.pounds ? "lb" : "kg") { model.pounds.toggle() }
                    .width(39).height(30).accessibilityLabel("Switch weight unit")
                    .accessibilityIdentifier("units")
            }
            if layout == .short {
                Spacer()
                weightLine(trip)
                Spacer()
                strip(capacity)
                Spacer()
                status(trip)
                Spacer()
                Grid {
                    limit
                    Button("Details") { details = true }
                        .font(.size(12)).height(32).gridColumn(1)
                        .accessibilityIdentifier("weight.details")
                }.columns(.proportional(1.25), .fill).rows(.automatic).columnSpacing(4)
            } else {
                Grid {
                    CapacityGauge(capacity).accessibilityIdentifier("capacity")
                        .alignment(vertical: .center)
                    VStack {
                        weightLine(trip)
                        status(trip)
                        limit
                    }
                    .spacing(9).alignment(horizontal: .center, vertical: .center)
                    .gridRow(layout == .wide ? 0 : 1).gridColumn(layout == .wide ? 1 : 0)
                }
                .columns(layout == .wide ? [.fill, .fill] : [.fill])
                .rows(.automatic(count: layout == .wide ? 1 : 2))
                .rowSpacing(12).columnSpacing(8)
            }
            if layout == .tall {
                Rectangle().fill(Paint.edge).height(1)
                breakdown
            }
        }
        .spacing(layout == .short ? 0 : layout == .wide ? 8 : 16)
        .padding(layout == .short ? 10 : layout == .wide ? 15 : 21)
        .accessibilityIdentifier("weight.card")
        .background(Paint.card).shape(.roundedRectangle(18))
        .sheet(isPresented: $details) {
            ScrollView {
                VStack {
                    Button("Done") { details = false }.height(36).width(78).alignment(horizontal: .end)
                    CapacityGauge(capacity)
                    breakdown
                }.spacing(14).padding(18)
            }.pageBackground(Paint.card)
        }
    }

    private func weightLine(_ trip: Trip) -> some View {
        let amount = Weight.label(trip.mass, pounds: model.pounds)
        let limit = Weight.label(Int64(model.limit), pounds: model.pounds)
        return Text("\(amount) / \(limit)")
            .textAlignment(horizontal: .center).font(.size(layout == .short ? 14 : 16).weight(.bold))
            .accessibilityIdentifier("weight")
    }

    private func status(_ trip: Trip) -> some View {
        let difference = Int64(model.limit) - trip.mass
        let label = difference == 0 ? "At limit" :
            Weight.label(abs(difference), pounds: model.pounds) + (difference < 0 ? " over limit" : " remaining")
        return Text(label).textColor(difference < 0 ? Paint.rust : Paint.accent)
            .font(.size(13).weight(.semibold)).textAlignment(horizontal: .center)
            .accessibilityIdentifier("status")
    }

    private var limit: some View {
        VStack {
            if model.editor == .limit {
                GramField(model: model)
                    .samples(\.layoutFrame[in: .global]) { model.reveal($0) }
                Validation(model: model)
            } else {
                Button("Edit limit") { model.begin(.limit) }
                    .font(.size(layout == .short ? 12 : 14))
                    .height(layout == .short ? 32 : 34).maximumWidth(105)
                    .isEnabled(model.editor == nil).accessibilityIdentifier("limit")
            }
        }
    }

    private func strip(_ load: Capacity) -> some View {
        Canvas(value: load) { size, reading in
            let fraction = reading.fraction ?? 0
            Draw.fillColor(Paint.edge)
            Draw.fillRoundedRectangle(x: 0, y: 0, width: size.width, height: 6, cornerRadius: 3)
            if fraction > 0 {
                Draw.fillColor(fraction > 1 ? Paint.rust : Paint.accent)
                Draw.fillRoundedRectangle(x: 0, y: 0, width: size.width * min(1, fraction), height: 6, cornerRadius: 3)
            }
        }
        .height(6).motionLaw(.eased(.milliseconds(300)))
    }

    private var breakdown: some View {
        VStack {
            Text("By category").font(.size(15).weight(.bold))
            ForEach(Category.allCases, id: \.self) { category in
                let grams = model.trip.packed.filter { $0.category == category }.reduce(Int64(0)) { $0 + $1.mass }
                HStack {
                    Ellipse().fill(Paint.color(category)).width(8).height(8).alignment(vertical: .center)
                    Text(category.rawValue).textColor(Paint.muted).font(.size(13))
                    Spacer()
                    Text(Weight.label(grams, pounds: model.pounds)).font(.size(13).weight(.semibold))
                }.spacing(8)
            }
        }.spacing(14)
    }
}
