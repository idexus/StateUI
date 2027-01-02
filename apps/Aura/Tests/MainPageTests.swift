// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@testable import AuraUI

@MainActor
final class MainPageTests: XCTestCase {
    func testForecastCreditsItsSourcesAndLicenseAtEveryWidth() async throws {
        var replies = TestResponses()
        replies.send { _ in HTTPResponse(status: 200, body: Array(ForecastFixture.response.utf8)) }
        let room = TestLayout(size: Size(width: 375, height: 900))
        let window = try await TestWindow(configuration: .init(layout: room, responses: replies), motionLaw: .none) {
            MainPage()
        }
        try window.element("weather.city").expect(TextElementContract.text, "Warsaw")
        for width in [320.0, 640, 910, 375] {
            try await window.resize(to: Size(width: width, height: 900))
            let page = try window.element("forecast.scroll")
            try page.element("source.weather").expect(TextElementContract.text, "Weather by Open-Meteo")
            try page.element("source.weather").expect(ButtonContract.address, "https://open-meteo.com/")
            try page.element("source.cities").expect(TextElementContract.text, "Cities by GeoNames")
            try page.element("source.cities").expect(ButtonContract.address, "https://www.geonames.org/")
            try page.element("source.license").expect(TextElementContract.text, "CC BY 4.0")
            try page.element("source.license").expect(ButtonContract.address, "https://creativecommons.org/licenses/by/4.0/")
        }
        try await window.close()
    }

    func testReflowKeepsTheSameEightHourChartAndScrollAnchor() async throws {
        let model = WeatherDesk()
        let report = try ForecastFixture.report()
        let room = TestLayout(size: Size(width: 909, height: 1100))
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            Adaptive(byWidth: ForecastWidth.rule) { band in
                ScrollView {
                    VStack {
                        Text("Forecast").height(80)
                        ForecastCards(model: model, report: report, band: band)
                    }
                    .spacing(band.gap)
                    .padding(horizontal: 26, vertical: 22)
                }
                .onFramesChanged(for: WeatherDesk.Section.self) { model.sections = $0 }
            }
        }
        let chart = try window.element("hours.curve")
        let generation = try chart.presentation().generation
        let first = try chart.frame()
        let anchor = try XCTUnwrap(model.sections?[.chart]?.y)
        XCTAssertGreaterThan(anchor, 80)
        model.showHours(1, scrollToChart: true)
        XCTAssertEqual(model.offset, .zero)
        XCTAssertGreaterThan(try window.element("day.0").frame().y, first.y + first.height)

        try await window.resize(to: Size(width: 910, height: 1100))
        let sideBySide = try chart.frame()
        XCTAssertLessThan(sideBySide.width, first.width)
        XCTAssertGreaterThan(try window.element("day.0").frame().x, sideBySide.x + sideBySide.width)
        XCTAssertEqual(try chart.presentation().generation, generation)
        XCTAssertEqual(model.plottedHours(in: report, count: 8).count, 8)

        try await window.resize(to: Size(width: 909, height: 1100))
        XCTAssertEqual(try chart.presentation().generation, generation)
        XCTAssertEqual(try chart.frame(), first)
        XCTAssertEqual(model.sections?[.chart]?.y, anchor)
        model.offset = Point(x: 0, y: anchor + 100)
        model.showHours(2, scrollToChart: true)
        XCTAssertEqual(model.offset.y, anchor - 8)
        try await window.close()
    }

    func testNarrowWideNarrowKeepsTheSelectedHour() throws {
        let model = WeatherDesk()
        let report = try ForecastFixture.report()
        model.selectDay(1)
        let narrow = ForecastWidth.rule.value(at: 480).hours
        let wide = ForecastWidth.rule.value(at: 700).hours
        model.move(1, count: narrow)
        model.move(1, count: narrow)
        let first = model.plottedHours(in: report, count: narrow).first?.title
        XCTAssertEqual(model.plottedHours(in: report, count: wide)[4].title, first)
        XCTAssertEqual(model.plottedHours(in: report, count: narrow).first?.title, first)
        XCTAssertEqual(ForecastWidth.rule.value(at: 639).hours, 6)
        XCTAssertEqual(ForecastWidth.rule.value(at: 640).hours, 8)
    }

    func testSearchStaysMountedAcrossBothBreakpointsAndRequestsOnlyTheLastQuery() async throws {
        var replies = TestResponses()
        replies.send { _ in HTTPResponse(status: 200, body: Array(ForecastFixture.response.utf8)) }
        var lookups: [String] = []
        replies.send { request in
            lookups.append(request.address)
            return HTTPResponse(status: 200, body: Array(ForecastFixture.places.utf8))
        }
        let room = TestLayout(size: Size(width: 639, height: 1100))
        let clock = TestClock()
        let window = try await TestWindow(configuration: .init(layout: room, responses: replies), motionLaw: .none, clock: clock) {
            MainPage()
        }
        let field = try window.element("city.search")
        let generation = try field.presentation().generation
        let forecast = try window.element("forecast.scroll")
        XCTAssertEqual(try forecast.count("city.search"), 0)
        XCTAssertEqual(try forecast.count("day.0"), 1)
        for word in ["L", "Lo", "Lon"] { try field.send(.type(word)) }
        try await window.flush()
        for width in [640.0, 909, 910, 640, 639] {
            try await window.resize(to: Size(width: width, height: 1100))
            XCTAssertEqual(try window.element("city.search").presentation().generation, generation)
            XCTAssertEqual(try forecast.count("city.search"), 0)
        }
        try await clock.advance(by: .milliseconds(299), step: .milliseconds(299))
        XCTAssertTrue(lookups.isEmpty)
        try await clock.advance(by: .milliseconds(1))
        XCTAssertEqual(lookups, [SearchAnswer.address("Lon")])
        try await window.close()
    }

    func testPlaybackStartsImmediatelyAndManualInputStopsTheClock() async throws {
        let clock = TestClock()
        let model = WeatherDesk()
        let report = try ForecastFixture.report()
        let window = try await TestWindow(motionLaw: .none, clock: clock) {
            HourCard(model: model, report: report, band: .regular)
        }
        let play = try window.element("hours.play")
        try play.send(.activate)
        try await clock.advance(by: .milliseconds(1849), step: .seconds(2))
        XCTAssertEqual(model.day, 1)
        try await clock.advance(by: .milliseconds(1))
        XCTAssertEqual(model.day, 2)
        model.selectDay(4)
        try await clock.advance(by: .seconds(2), step: .seconds(2))
        XCTAssertEqual(model.day, 4)
        try play.send(.activate)
        try await clock.advance(by: .milliseconds(11100), step: .seconds(12))
        XCTAssertEqual(model.day, 4)
        XCTAssertFalse(model.playing)
        try await window.close()
    }

    func testFreshnessExpiresAtFifteenMinutes() async throws {
        let clock = TestClock()
        let start = ContinuousClock.now
        let model = WeatherDesk { start + clock.now }
        var replies = TestResponses()
        replies.send { _ in HTTPResponse(status: 200, body: Array(ForecastFixture.response.utf8)) }
        let window = try await TestWindow(configuration: .init(responses: replies), clock: clock) {
            LoadForecast(model: model)
        }
        try window.element("load").send(.activate)
        try await window.flush()
        XCTAssertFalse(model.working)
        try await clock.advance(by: .seconds(899), step: .seconds(900))
        model.updateIfNeeded()
        XCTAssertEqual(model.ticket, 1)
        try await clock.advance(by: .seconds(1), step: .seconds(1))
        model.updateIfNeeded()
        XCTAssertEqual(model.ticket, 2)
        try await window.close()
    }

    func testDayHoursAndUnit() async throws {
        let model = WeatherDesk()
        let report = try ForecastFixture.report()
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                UnitSwitch(model: model)
                HourCard(model: model, report: report, band: .regular)
                WeekCard(model: model, report: report, band: .regular)
            }
        }
        try await window.element("hours.next").perform(.activate)
        XCTAssertEqual(model.hourOffset, 8)
        try await window.element("day.6").perform(.activate)
        XCTAssertEqual(model.day, 6)
        XCTAssertEqual(model.hourOffset, 0)
        try await window.element("unit.f").perform(.activate)
        XCTAssertTrue(model.fahrenheit)
        try await window.element("unit.c").perform(.activate)
        XCTAssertFalse(model.fahrenheit)
        try await window.close()
    }

    func testFailureOffersRetryWithoutShowingAnotherForecast() async throws {
        enum TransportFailure: Error { case unavailable }
        var replies = TestResponses()
        replies.send { _ in HTTPResponse(status: 503) }
        replies.send { request in
            XCTAssertEqual(request.address, City.warsaw.url)
            return HTTPResponse(status: 200, body: Array(ForecastFixture.response.utf8))
        }
        replies.send { _ in HTTPResponse(status: 200, body: Array("{}".utf8)) }
        replies.send { _ in throw TransportFailure.unavailable }
        let room = TestLayout(size: Size(width: 720, height: 900))
        let window = try await TestWindow(configuration: .init(layout: room, responses: replies), motionLaw: .none) {
            MainPage()
        }
        let page = try window.element("forecast.scroll")
        XCTAssertEqual(try page.count("hours.curve"), 0)
        try window.element("weather.reason").expect(TextElementContract.text, "The weather service returned HTTP 503.")
        try await window.element("weather.retry").perform(.activate)
        try window.element("weather.city").expect(TextElementContract.text, "Warsaw")
        XCTAssertEqual(try page.count("weather.reason"), 0)
        XCTAssertEqual(try page.count("day.0"), 1)
        try await window.element("weather.refresh").perform(.activate)
        XCTAssertEqual(try page.count("hours.curve"), 0)
        XCTAssertEqual(try page.count("weather.error"), 1)
        try window.element("weather.reason").expect(TextElementContract.text, "The forecast data is incomplete or unreadable.")
        try await window.element("weather.retry").perform(.activate)
        try window.element("weather.reason").expect(TextElementContract.text, "Couldn’t reach the weather service.")
        try await window.close()
    }

    func testSearchAndCitySelectionUseLiveRequests() async throws {
        var replies = TestResponses()
        replies.send { _ in HTTPResponse(status: 200, body: Array(ForecastFixture.response.utf8)) }
        replies.send { request in
            XCTAssertEqual(request.address, SearchAnswer.address("London"))
            XCTAssertTrue(request.address.contains("language=en"))
            return HTTPResponse(status: 200, body: Array(ForecastFixture.places.utf8))
        }
        replies.send { request in
            XCTAssertTrue(request.address.contains("latitude=51.51"))
            return HTTPResponse(status: 503)
        }
        let room = TestLayout(size: Size(width: 420, height: 900))
        let window = try await TestWindow(configuration: .init(layout: room, responses: replies), motionLaw: .none) {
            MainPage()
        }
        let page = try window.element("forecast.scroll")
        let search = try window.element("city.search")
        try await search.perform(.type("L"))
        XCTAssertEqual(try page.count("city.0"), 0)
        try await search.perform(.type("London"))
        try window.element("city.0").expect(VisualElementContract.accessibilityLabel, "London, United Kingdom")
        try await window.element("city.0").perform(.activate)
        try window.element("weather.error").expect(TextElementContract.text, "Couldn’t load the forecast for London.")
        XCTAssertEqual(try page.count("weather.city"), 0)
        XCTAssertEqual(try page.count("hours.curve"), 0)
        try await window.close()
    }

    func testForecastAndEnglishPresentation() throws {
        let forecast = try ForecastFixture.report()
        for count in [6, 8] {
            for day in 0..<7 {
                for page in 0..<(24 / count) {
                    XCTAssertEqual(forecast.entries(day, page, count: count).count, count)
                }
            }
        }
        XCTAssertEqual(forecast.daily.name(0), "Today")
        XCTAssertEqual(forecast.daily.name(1), "Tomorrow")
        XCTAssertEqual(forecast.daily.name(2), "Tuesday")
        XCTAssertEqual(forecast.timestamp, "March 1 · 04:00")
        XCTAssertNil(Forecast.load("{}"))
        XCTAssertEqual(degrees(0, true), "32°")
        XCTAssertEqual(degrees(-5.4, false), "−5°")
        XCTAssertTrue(SearchAnswer.address("São Paulo").contains("S%C3%A3o%20Paulo"))
    }
}

private struct LoadForecast: View {
    @Environment(\.application) private var app
    let model: WeatherDesk

    var body: some View {
        Button("Load", policy: .ignoreWhileRunning) {
            model.request(.warsaw)
            await model.load(using: app)
        }.accessibilityIdentifier("load")
    }
}
