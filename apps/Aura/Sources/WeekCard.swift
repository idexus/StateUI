// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct WeekCard: View {
    let model: WeatherDesk
    let report: Forecast
    let band: ForecastWidth
    private var days: Forecast.Days { report.daily }
    var body: some View {
        VStack {
            HStack {
                Glyph(mark: .calendar, size: 21, color: Ink.lilac).alignment(vertical: .center)
                Text("7-day forecast").font(.size(18).weight(.semibold))
            }.spacing(9).padding(horizontal: 8, vertical: 6)
            VStack {
                ForEach(0..<7) { i in
                    dayButton(i)
                }
            }.spacing(3)
        }.spacing(11).padding(horizontal: band.small ? 9 : 13, vertical: 16)
            .shape(.roundedRectangle(20)).background(Ink.card)
    }

    private func dayButton(_ i: Int) -> some View {
        let low = days.temperature_2m_min[i]
        let high = days.temperature_2m_max[i]
        let active = model.day == i
        let minC = days.temperature_2m_min.min() ?? low
        let maxC = days.temperature_2m_max.max() ?? high
        let span = max(1, maxC - minC)
        let minT = degrees(low, model.fahrenheit)
        let maxT = degrees(high, model.fahrenheit)
        let condition = Conditions(days.weather_code[i], daylight: true)
        return Button("\(days.name(i)), \(condition.caption), from \(minT) to \(maxT)") {
            model.showHours(i, scrollToChart: band != .wide)
        } content: {
            Grid {
                Text(days.name(i)).font(.size(band.small ? 13 : 14).weight(.semibold))
                    .textColor(active ? Ink.lilac : Ink.light).maximumLines(1).alignment(vertical: .center)
                WeatherIcon(kind: condition.symbol, size: 25).gridColumn(1)
                Text(minT).font(.size(14)).textColor(Ink.subtle).textAlignment(horizontal: .end).alignment(
                    vertical: .center
                ).gridColumn(2)
                Canvas { size in
                    let unit = max(0, size.width - 6) / span
                    Draw.fillColor(Ink.edge)
                    Draw.fillRoundedRectangle(x: 0, y: 1, width: size.width, height: 6, cornerRadius: 3)
                    Draw.fillColor(active ? Ink.glow : Ink.accent)
                    Draw.fillRoundedRectangle(
                        x: (low - minC) * unit, y: 1, width: 6 + (high - low) * unit, height: 6, cornerRadius: 3)
                }.height(8).alignment(vertical: .center).gridColumn(3)
                Text(maxT).font(.size(14).weight(.semibold)).textAlignment(horizontal: .end).alignment(
                    vertical: .center
                ).gridColumn(4)
            }
            .columns(.fixed(band.small ? 83 : 102), .fixed(26), .fixed(36), .fill, .fixed(36)).rows(.automatic)
            .columnSpacing(band.small ? 4 : 7)
            .padding(horizontal: 10, vertical: 7)
        }
        .accessibilityIdentifier("day.\(i)")
        .background(active ? Color(hex: 0x332f54) : Ink.card)
        .height(43).motionLaw(Ink.fade)
    }
}
