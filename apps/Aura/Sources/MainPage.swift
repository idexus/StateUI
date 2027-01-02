// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

enum ForecastWidth: Sendable {
    case compact, regular, wide

    static let rule = Thresholds(Self.compact).from(640, .regular).from(910, .wide)
    var small: Bool { self == .compact }
    var hours: Int { small ? 6 : 8 }
    var gap: Double { small ? 13 : 18 }
    var side: Double { small ? 12 : 26 }
    var vertical: Double { small ? 14 : 22 }
}

struct MainPage: View {
    @State private var desk = WeatherDesk()
    @Environment(\.application) private var application

    var body: some View {
        Adaptive(byWidth: ForecastWidth.rule) { band in
            Grid {
                ToolbarView(model: desk, band: band)
                ScrollView { forecast(band) }
                    .scrollOffset(desk.$offset)
                    .onFramesChanged(for: WeatherDesk.Section.self) { desk.sections = $0 }
                    .accessibilityIdentifier("forecast.scroll")
                    .gridRow(1)
            }
            .rows(.automatic, .fill)
        }
        .pageBackground(Ink.page)
        .onCreated { desk.request(desk.city) }
        .onChanged(application.phase) {
            if application.phase == .active { desk.updateIfNeeded() } else { desk.pause() }
        }
        .onDestroying { desk.pause() }
        .onChanged(desk.active) {
            if desk.active {
                desk.pause()
                desk.offset = .zero
            }
        }
        .onChanged(desk.ticket, policy: .cancelPrevious) { await desk.load(using: application) }
        .onChanged(desk.searchText) {
            desk.resetResults()
            if desk.active { desk.offset = .zero }
        }
        .onChanged(desk.searchText, debounce: .milliseconds(300), policy: .cancelPrevious) {
            await desk.search(using: application)
        }
    }

    private func forecast(_ band: ForecastWidth) -> some View {
        VStack {
            if desk.active {
                Places(model: desk)
                    .transition(.symmetric(.opacity.combined(with: .translation(y: -9))))
                    .motionLaw(Ink.fade)
            }
            switch desk.phase {
            case .loading:
                VStack {
                    Spinner(true)
                    Text("Loading the forecast for \(desk.city.name)…")
                        .textColor(Ink.subtle)
                        .accessibilityIdentifier("weather.loading")
                }
                .spacing(12).padding(28)
            case .failed(let reason):
                VStack {
                    Text("Couldn’t load the forecast for \(desk.city.name).")
                        .font(.size(18).weight(.semibold))
                        .accessibilityIdentifier("weather.error")
                    Text(reason).textColor(Ink.subtle).accessibilityIdentifier("weather.reason")
                    Button("Try again") { desk.request(desk.city) }
                        .accessibilityIdentifier("weather.retry")
                        .width(130).height(42)
                        .alignment(horizontal: .center)
                }
                .spacing(14).padding(24)
                .background(Ink.card).shape(.roundedRectangle(20))
            case .ready(let report):
                NowPanel(model: desk, report: report, small: band.small)
                ForecastCards(model: desk, report: report, band: band)
            }
            forecastFooter(band)
        }
        .spacing(band.gap)
        .padding(start: band.side, top: 0, end: band.side, bottom: band.vertical)
        .maximumWidth(1190)
    }

    private func forecastFooter(_ band: ForecastWidth) -> some View {
        let font = Font.size(band.small ? 12 : 13)
        return VStack {
            HStack {
                if case .ready(let report) = desk.phase {
                    Text("Updated · " + report.timestamp)
                        .textColor(Ink.subtle).font(font)
                }
                Spacer()
                Link("CC BY 4.0", address: "https://creativecommons.org/licenses/by/4.0/")
                    .accessibilityIdentifier("source.license")
                    .textColor(Ink.lilac).font(font)
            }
            HStack {
                Link("Weather by Open-Meteo", address: "https://open-meteo.com/")
                    .accessibilityIdentifier("source.weather")
                    .textColor(Ink.lilac).font(font)
                Spacer()
                Link("Cities by GeoNames", address: "https://www.geonames.org/")
                    .accessibilityIdentifier("source.cities")
                    .textColor(Ink.lilac).font(font)
            }
            Text("Aura rounds temperatures and can convert °C to °F.")
                .textColor(Ink.subtle).font(font)
                .alignment(horizontal: .start)
        }
        .spacing(8).padding(horizontal: 4, vertical: 4)
    }
}

struct ForecastCards: View {
    let model: WeatherDesk
    let report: Forecast
    let band: ForecastWidth

    var body: some View {
        let narrow = band != .wide
        let gap = band.gap
        Grid {
            VStack {
                HourCard(model: model, report: report, band: band)
                Metrics(report: report, small: band.small)
            }
            .spacing(gap)
            WeekCard(model: model, report: report, band: band)
                .gridRow(narrow ? 1 : 0)
                .gridColumn(narrow ? 0 : 1)
        }
        .columns(narrow ? [.fill] : [.proportional(3), .proportional(2)])
        .rows(.automatic(count: narrow ? 2 : 1))
        .rowSpacing(gap)
        .columnSpacing(gap)
        .layoutBodies(.none)
        .frameKey(WeatherDesk.Section.chart)
    }
}

struct ToolbarView: View {
    let model: WeatherDesk
    let band: ForecastWidth
    @State private var focused = false

    var body: some View {
        let small = band.small
        Grid {
            HStack {
                Glyph(mark: .logo, size: 40, color: Ink.light)
                Text("Aura").font(.size(28).weight(.bold)).alignment(vertical: .center)
            }.spacing(8).alignment(vertical: .center)
            SearchField(model.$query).placeholder("Search for a city")
                .textColor(Ink.light).font(.size(16))
                .background(Ink.card).shape(.roundedRectangle(22))
                .isFocused(into: $focused)
                .onChanged(focused) { if focused { model.active = true } }
                .onTextChanged { _ in model.active = true }
                .onKeyPressed([.upArrow, .downArrow, .escape]) { key in
                    if key.key == .escape {
                        model.closeSearch()
                        return
                    }
                    model.active = true
                    if !model.results.isEmpty {
                        let n = model.results.count
                        model.cursor = (model.cursor + (key.key == .upArrow ? n - 1 : 1)) % n
                    }
                }
                .onSubmitted {
                    if model.results.indices.contains(model.cursor) {
                        model.selectCity(model.results[model.cursor])
                    }
                }
                .accessibilityLabel("Search for a city").accessibilityIdentifier("city.search")
                .height(44).maximumWidth(440)
                .gridColumn(small ? 0 : 1).gridRow(small ? 1 : 0)
                .gridColumnSpan(small ? 2 : 1)
            HStack {
                Button("Refresh forecast") {
                    model.request(model.city)
                } content: {
                    ZStack { Glyph(mark: .refresh, size: 21, color: Ink.light) }
                        .width(22).height(22)
                        .rotation(model.$dial)
                        .motionLaw(.eased(.milliseconds(650), curve: .cubicOut), for: model.$dial)
                }
                .accessibilityIdentifier("weather.refresh")
                .width(42).height(42).shape(.roundedRectangle(21)).background(Ink.card)
                .isEnabled(!model.working)
                UnitSwitch(model: model)
            }.spacing(10).gridColumn(small ? 1 : 2).alignment(horizontal: .end, vertical: .center)
        }
        .rows(.automatic(count: small ? 2 : 1))
        .columns(small ? [.fill, .automatic] : [.automatic, .fill, .automatic])
        .columnSpacing(12).rowSpacing(12)
        .padding(start: band.side, top: band.vertical, end: band.side, bottom: band.gap)
        .maximumWidth(1190)
    }
}

struct UnitSwitch: View {
    let model: WeatherDesk
    private func option(_ flag: Bool) -> some View {
        Button(flag ? "°F" : "°C") { model.fahrenheit = flag }
            .width(44).height(34)
            .accessibilityLabel(flag ? "Degrees Fahrenheit" : "Degrees Celsius")
            .accessibilityIdentifier(flag ? "unit.f" : "unit.c")
            .textColor(model.fahrenheit == flag ? Ink.page : Ink.subtle)
            .background(Color(hex: 0, opacity: 0))
            .shape(.roundedRectangle(17))
            .motionLaw(Ink.fade)
    }
    var body: some View {
        ZStack {
            ZStack { Rectangle().fill(Ink.lilac).contentMode(.stretch) }.width(44).height(34)
                .shape(.roundedRectangle(17)).clipsContent(true)
                .alignment(horizontal: .center, vertical: .center)
                .translationX(model.fahrenheit ? 22 : -22).motionLaw(Ink.ripple)
            HStack {
                option(false)
                option(true)
            }.spacing(0)
                .alignment(horizontal: .center, vertical: .center)
        }
        .width(96).height(42).background(Ink.card).shape(.roundedRectangle(21))
    }
}

struct Places: View {
    let model: WeatherDesk
    var body: some View {
        VStack {
            HStack {
                Text(model.lookupMessage.isEmpty ? "Enter at least two characters" : model.lookupMessage)
                    .accessibilityIdentifier("city.status")
                    .font(.size(14)).textColor(Ink.subtle).alignment(vertical: .center)
                Spacer()
                Button("Close search") {
                    model.closeSearch()
                } content: {
                    Glyph(mark: .close, size: 18, color: Ink.light)
                }.width(34).height(34)
            }.padding(horizontal: 10, vertical: 2)
            ForEach(Array(model.results.indices)) { i in
                let city = model.results[i]
                Button(city.name) {
                    model.selectCity(city)
                } content: {
                    Grid {
                        Glyph(mark: .location, size: 17, color: Ink.lilac).alignment(vertical: .center)
                        Text(city.name).maximumLines(1).font(.size(16).weight(.semibold)).gridColumn(1)
                        Text(city.region).maximumLines(1).font(.size(13)).textColor(Ink.subtle)
                            .textAlignment(horizontal: .end).gridColumn(2).alignment(vertical: .center)
                    }.columns(.automatic, .fill, .fill).rows(.automatic).columnSpacing(10).padding(10)
                }
                .accessibilityLabel(city.region.isEmpty ? city.name : "\(city.name), \(city.region)")
                .accessibilityIdentifier("city.\(i)")
                .background(i == model.cursor ? Ink.raised : Ink.card)
                .motionLaw(Ink.fade)
            }
        }.spacing(2).padding(10).background(Ink.card).shape(.roundedRectangle(20))
    }
}
