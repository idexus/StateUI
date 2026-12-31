// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct HourCard: View {
    let model: WeatherDesk
    let report: Forecast
    let band: ForecastWidth
    private var title: String {
        if model.day == 0 {
            if model.comparisonHour != nil { return "Today" }
            return band.small ? "Hourly" : "Hourly forecast"
        }
        if band.small || model.playing {
            return dateLabel(report.daily.time[model.day], dayOnly: true)
        }
        return dateLabel(report.daily.time[model.day])
    }
    private func arrow(_ step: Int) -> some View {
        Button(step > 0 ? "Next hours" : "Previous hours") {
            model.move(step, count: band.hours)
        } content: {
            Glyph(mark: step > 0 ? .right : .left, size: 18, color: Ink.light)
        }
        .width(35).height(34)
        .accessibilityIdentifier(step > 0 ? "hours.next" : "hours.prev")
        .isEnabled(model.canMove(step, count: band.hours))
    }

    private static let playSymbol = PathGeometry(from: Point(x: 3, y: 1)) { path in
        path.quadratic(to: Point(x: 2, y: 2), control: Point(x: 2, y: 0.5))
        path.line(to: Point(x: 2, y: 13))
        path.quadratic(to: Point(x: 3, y: 14), control: Point(x: 2, y: 14.5))
        path.line(to: Point(x: 14, y: 8))
        path.quadratic(to: Point(x: 14, y: 7), control: Point(x: 15, y: 7.5))
        path.close()
    }

    private var playback: some View {
        Button(model.playing ? "Pause weekly forecast" : "Play seven-day forecast") {
            model.togglePlayback(in: report, count: band.hours)
        } content: {
            HStack {
                Canvas {
                    Draw.fillColor(Ink.lilac)
                    if model.playing {
                        Draw.fillRoundedRectangle(x: 2, y: 1, width: 4, height: 13, cornerRadius: 1)
                        Draw.fillRoundedRectangle(x: 9, y: 1, width: 4, height: 13, cornerRadius: 1)
                    } else {
                        Draw.fillPath(Self.playSymbol)
                    }
                }.width(16).height(16).alignment(vertical: .center)
                if !band.small {
                    Text(model.playing ? "Pause" : "Play")
                        .font(.size(13).weight(.semibold))
                        .textColor(Ink.lilac).alignment(vertical: .center)
                }
            }.spacing(6).alignment(horizontal: .center, vertical: .center)
        }
        .background(Color(hex: 0x332f54)).width(band.small ? 36 : 98).height(34)
        .accessibilityIdentifier("hours.play")
    }

    var body: some View {
        VStack {
            HStack {
                Glyph(mark: .clock, size: 21, color: Ink.lilac).alignment(vertical: .center)
                Text(title).maximumLines(1).font(.size(band.small ? 15 : 18).weight(.semibold)).alignment(
                    vertical: .center)
                Spacer()
                playback
                arrow(-1)
                arrow(1)
            }.spacing(8)
            ZStack {
                VStack {
                    HoursPlot(
                        values: model.plottedHours(in: report, count: band.hours), domain: report.temperatureRange,
                        small: band.small, fahrenheit: model.fahrenheit)
                }
                // Compare positions across days while keeping the same set of hours.
                .id("\(model.city.key)-\(band.hours)")
                .transition(.symmetric(.opacity.combined(with: .translation(x: 12))))
                .motionLaw(Ink.fade)
            }.clipsContent(true)
        }
        .spacing(17)
        .padding(horizontal: band.small ? 12 : 20, vertical: 19)
        .background(Ink.card).shape(.roundedRectangle(20))
    }
}

struct HoursPlot: View {
    let values: [Forecast.Entry]
    let domain: ClosedRange<Double>
    let small: Bool
    let fahrenheit: Bool
    var body: some View {
        VStack {
            Grid {
                ForEach(Array(values.indices)) { i in
                    let point = values[i]
                    VStack {
                        Text(point.title).font(.size(small ? 11 : 13))
                            .textColor(point.title == "Now" ? Ink.lilac : Ink.subtle)
                            .textAlignment(horizontal: .center)
                        WeatherIcon(kind: point.conditions.symbol, size: small ? 27 : 31).alignment(horizontal: .center)
                        Text(degrees(point.temperature, fahrenheit)).font(.size(small ? 16 : 18).weight(.semibold))
                            .textAlignment(horizontal: .center)
                    }.spacing(9).gridColumn(i)
                }
            }.columns(.fill(count: values.count)).rows(.automatic)
            TemperaturePlot(values: values.map(\.temperature), domain: domain)
                .height(small ? 78 : 88)
            Grid {
                ForEach(Array(values.indices)) { i in
                    HStack {
                        Glyph(mark: .drop, size: small ? 10 : 12, color: Ink.blue).alignment(vertical: .center)
                        Text(values[i].rain.map { "\($0)%" } ?? "–")
                            .font(.size(small ? 10 : 12)).textColor(Ink.blue)
                    }
                    .spacing(2).alignment(horizontal: .center).gridColumn(i)
                }
            }.columns(.fill(count: values.count)).rows(.automatic)
        }.spacing(6).layoutDirection(.leftToRight)
    }
}
