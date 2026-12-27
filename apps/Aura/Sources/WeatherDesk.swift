// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// A window requests its own forecasts. Only the temperature unit is kept across launches.
@MainActor final class WeatherDesk {
    enum Phase {
        case loading
        case ready(Forecast)
        case failed
    }

    @State(persistentKey: PersistentKey<Bool>("aura.fahrenheit.v2")) var fahrenheit = false
    @State private(set) var phase = Phase.loading
    @State private(set) var city = City.warsaw
    @State private(set) var ticket = 0
    @State private(set) var dial = 0.0
    @State var day = 0
    @State private(set) var hourOffset = 0
    @State var playing = false
    @State private(set) var comparisonHour: Int? = nil
    @State var offset = Point.zero
    var chartTop = 0.0

    @State var query = ""
    @State var active = false
    @State var cursor = 0
    @State private(set) var results: [City] = []
    @State private(set) var lookupMessage = ""
    private var lastUpdate: ContinuousClock.Instant?

    var working: Bool {
        if case .loading = phase { return true }
        return false
    }

    func selectDay(_ index: Int) {
        playing = false
        comparisonHour = nil
        day = index
        hourOffset = 0
    }

    private func comparisonStart(count: Int) -> Int? {
        comparisonHour.map { min($0, 24 - count) }
    }

    func plottedHours(in report: Forecast, count: Int) -> [Forecast.Entry] {
        report.entries(day, hourOffset / count, count: count, startingAt: comparisonStart(count: count))
    }

    func canMove(_ step: Int, count: Int) -> Bool {
        let start = comparisonStart(count: count) ?? (hourOffset / count) * count
        return step < 0 ? start > 0 : start + count < 24
    }

    func move(_ step: Int, count: Int) {
        playing = false
        if let hour = comparisonStart(count: count) {
            comparisonHour = max(0, min(24 - count, hour + step * count))
        } else {
            hourOffset = max(0, min(24 - count, (hourOffset / count + step) * count))
        }
    }

    func togglePlayback(in report: Forecast, count: Int) {
        if !playing, comparisonHour == nil {
            let first = (day == 0 ? clockHour(report.current.time) : 0) + (hourOffset / count) * count
            comparisonHour = min(first % 24, 24 - count)
        }
        playing.toggle()
    }

    /// The selected day changes once per step. The canvas draws the frames between steps.
    func playWeek() async {
        guard playing else { return }
        for i in 0..<7 {
            if i > 0 {
                do { try await Task.sleep(for: .milliseconds(1850)) } catch { return }
            }
            guard playing, !Task.isCancelled else { return }
            day = (day + 1) % 7
        }
        playing = false
    }
    func showHours(_ index: Int, scrollToChart: Bool) {
        selectDay(index)
        if scrollToChart, chartTop > 0, offset.y > chartTop - 8 {
            offset = Point(x: 0, y: max(0, chartTop - 8))
        }
    }

    func updateIfNeeded() {
        guard ticket > 0, !working else { return }
        if let lastUpdate, lastUpdate.duration(to: .now) < .seconds(900) { return }
        request(city)
    }

    func request(_ place: City) {
        selectDay(0)
        city = place
        phase = .loading
        offset = .zero
        lastUpdate = nil
        ticket += 1
        dial += 360
    }

    func load(using app: ApplicationSession) async {
        let observing = ticket
        do {
            let response = try await app.send(HTTPRequest(city.url))
            guard ticket == observing, !Task.isCancelled else { return }
            guard response.status == 200, let report = Forecast.load(response.text) else {
                phase = .failed
                return
            }
            phase = .ready(report)
            lastUpdate = .now
        } catch {
            if observing == ticket, !Task.isCancelled { phase = .failed }
        }
    }

    var searchText: String {
        active ? query.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ") : ""
    }

    func closeSearch() {
        active = false
        query = ""
        resetResults()
    }

    func selectCity(_ place: City) {
        closeSearch()
        request(place)
    }

    func resetResults() {
        cursor = 0
        results = []
        lookupMessage = searchText.count < 2 ? "Enter at least two characters" : "Searching…"
    }

    func search(using app: ApplicationSession) async {
        let text = searchText
        guard text.count >= 2 else { return }
        do {
            let reply = try await app.send(HTTPRequest(SearchAnswer.address(text)))
            guard !Task.isCancelled, text == searchText else { return }
            guard reply.status == 200 else { throw DataIssue.missing }
            let answer = try JSONDecoder().decode(SearchAnswer.self, from: Data(reply.body))
            var found: [City] = []
            for hit in answer.results ?? [] {
                let city = hit.city
                if !found.contains(where: { $0.key == city.key }) { found.append(city) }
            }
            results = Array(found.prefix(5))
            lookupMessage = results.isEmpty ? "No cities found" : "Search results"
        } catch {
            guard !Task.isCancelled, text == searchText else { return }
            lookupMessage = "Search failed. Check your connection and try again."
        }
    }

    private enum DataIssue: Error { case missing }
}
