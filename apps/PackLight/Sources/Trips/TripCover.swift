// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct TripCover: View {
    let trip: Trip
    enum Layout { case banner, narrow, summary, compact }
    let layout: Layout

    private var small: Bool { layout == .narrow }
    private var condensed: Bool { layout == .summary || layout == .compact }

    var body: some View {
        let packed = trip.packed.count
        let count = trip.items.count
        let share = count > 0 ? Double(packed) / Double(count) : 0
        ZStack {
            if !condensed {
                Image("summit.png").contentMode(.fill).height(small ? 122 : 154)
                Rectangle().fill(Color(light: Paint.clear, dark: Color(hex: 0x041c1a, opacity: 0.26)))
            }
            VStack {
                if layout == .compact {
                    HStack {
                        percentage(share)
                        Spacer()
                        Text("\(packed) / \(count) packed")
                            .font(.size(12).weight(.semibold)).textColor(.white)
                            .alignment(vertical: .center)
                            .accessibilityIdentifier("trip.progress")
                    }
                    progress(share)
                } else {
                    if condensed {
                        percentage(share)
                    } else {
                        Text("PACKING PROGRESS").font(.size(11).weight(.bold)).textColor(Color(hex: 0xa2dfbd))
                    }
                    Text("\(packed) of \(count) items packed")
                        .font(.size(condensed ? 13 : small ? 19 : 26).weight(.bold)).textColor(.white)
                        .accessibilityIdentifier("trip.progress")
                    if condensed {
                        progress(share)
                    } else {
                        progress(share).width(small ? 142 : 200).alignment(horizontal: .start)
                    }
                }
            }
            .spacing(condensed ? 4 : small ? 8 : 13)
            .padding(layout == .compact ? 10 : condensed ? 12 : small ? 17 : 28)
            .alignment(vertical: .center)
        }
        .minimumHeight(condensed ? 0 : small ? 122 : 154)
        .accessibilityLabel(trip.name).accessibilityIdentifier("trip.cover")
        .shape(.roundedRectangle(18)).clipsContent(true)
        .background(Color(hex: 0x113f37))
    }

    private func percentage(_ share: Double) -> some View {
        Text("\(Int((share * 100).rounded()))%")
            .font(.size(layout == .compact ? 18 : 21).weight(.bold)).textColor(.white)
            .accessibilityIdentifier("trip.percentage")
    }

    private func progress(_ share: Double) -> some View {
        Canvas(value: share) { size, progress in
            Draw.fillColor(Color.white.opacity(0.23))
            Draw.fillRoundedRectangle(x: 0, y: 0, width: size.width, height: 6, cornerRadius: 3)
            if progress > 0 {
                Draw.fillColor(Color(hex: 0xabe7b6))
                Draw.fillRoundedRectangle(x: 0, y: 0, width: size.width * progress, height: 6, cornerRadius: 3)
            }
        }
        .height(6).accessibilityIdentifier("trip.bar")
        .motionLaw(.eased(.milliseconds(300)))
    }
}
