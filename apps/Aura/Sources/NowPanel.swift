// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct NowPanel: View {
    let model: WeatherDesk
    let report: Forecast
    let small: Bool
    private var current: Forecast.Now { report.current }
    private var unit: String { model.fahrenheit ? "F" : "C" }
    private func temp(_ amount: Double) -> String { degrees(amount, model.fahrenheit) }
    var body: some View {
        ZStack {
            Landscape(light: current.is_day == 1, sky: current.style.symbol)
            VStack {
                HStack {
                    Glyph(mark: .location, size: small ? 20 : 24, color: Ink.light).alignment(vertical: .center)
                    Text(model.city.name).accessibilityIdentifier("weather.city").font(
                        .size(small ? 24 : 30).weight(.bold)
                    ).maximumLines(1)
                }.spacing(8)
                Text(dateLabel(current.time, weekday: true) + " · " + current.time.dropFirst(11).prefix(5))
                    .font(.size(small ? 13 : 15)).textColor(Color(hex: 0xe7e5ff))
                Stack(small ? .vertical : .horizontal) {
                    Text(temp(current.temperature_2m))
                        .font(.size(small ? 64 : 92).weight(.semibold))
                        .id("now-\(temp(current.temperature_2m))")
                        .transition(.symmetric(.opacity.combined(with: .translation(y: 9))))
                        .motionLaw(Ink.ripple)
                    VStack {
                        Text(current.style.caption).font(.size(small ? 19 : 23).weight(.semibold))
                        Text("Feels like \(temp(current.apparent_temperature))\(unit)")
                            .font(.size(small ? 14 : 16)).textColor(Color(hex: 0xe7e5ff))
                    }.spacing(4).alignment(vertical: .center)
                }.spacing(small ? 0 : 20)
                HStack {
                    Text("↑ \(temp(report.daily.temperature_2m_max[0]))")
                        .font(.size(16).weight(.semibold))
                    Text("↓ \(temp(report.daily.temperature_2m_min[0]))")
                        .font(.size(16).weight(.semibold))
                    if !small {
                        Glyph(mark: .sunrise, size: 20, color: Ink.glow).alignment(vertical: .center)
                        Text(String(report.daily.sunrise[0].suffix(5))).font(.size(15))
                        Glyph(mark: .sunset, size: 20, color: Ink.glow).alignment(vertical: .center)
                        Text(String(report.daily.sunset[0].suffix(5))).font(.size(15))
                    }
                }.spacing(13)
            }
            .spacing(small ? 6 : 8).padding(horizontal: small ? 20 : 36, vertical: 12)
            .alignment(vertical: .center)
        }
        .height(small ? 274 : 264).shape(.roundedRectangle(25)).clipsContent(true)
        .background(Color(hex: 0x29285b))
    }
}

struct Metrics: View {
    let report: Forecast
    let small: Bool
    private var now: Forecast.Now { report.current }
    private func metric(_ symbol: Mark, _ label: String, _ amount: Double, _ unit: String, _ color: Color) -> some View
    {
        VStack {
            HStack {
                Glyph(mark: symbol, size: small ? 16 : 21, color: color).alignment(vertical: .center)
                Text(label).font(.size(small ? 11 : 14)).textColor(Ink.subtle).alignment(vertical: .center)
            }.spacing(small ? 4 : 7)
            HStack {
                Text(String(Int(amount.rounded()))).font(.size(small ? 21 : 27).weight(.semibold))
                Text(unit).font(.size(small ? 11 : 15)).textColor(Ink.subtle).alignment(vertical: .center)
            }.spacing(4)
        }
        .spacing(10).padding(horizontal: small ? 8 : 17, vertical: small ? 14 : 19)
        .background(Ink.card).shape(.roundedRectangle(19))
    }
    var body: some View {
        Grid {
            metric(.wind, "Wind", now.wind_speed_10m, "km/h", Ink.green)
            metric(.humidity, "Humidity", now.relative_humidity_2m, "%", Ink.blue).gridColumn(1)
            metric(.pressure, "Pressure", now.pressure_msl, "hPa", Ink.lilac).gridColumn(2)
        }.columns(.fill, .fill, .fill).rows(.automatic).columnSpacing(small ? 7 : 12)
    }
}
