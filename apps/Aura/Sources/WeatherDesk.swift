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
        case failed(String)
    }

    @State(persistentKey: PersistentKey<Bool>("aura.fahrenheit.v2")) var fahrenheit = false
    @State private(set) var phase = Phase.loading
    @State private(set) var city = City.warsaw
    @State private(set) var ticket = 0
    @State private(set) var dial = 0.0
    @State var day = 0
    @State private(set) var hourOffset = 0
    private let playback = Ticker(every: .milliseconds(1850), limit: 6)
    var playing: Bool { playback.isRunning }
    @State private(set) var comparisonHour: Int? = nil
    @State var offset = Point.zero
    enum Section { case chart }
    var sections: FrameSet<Section>?

    @State var query = ""
    @State var active = false
    @State var cursor = 0
    @State private(set) var results: [City] = []
    @State private(set) var lookupMessage = ""
    private var lastUpdate: ContinuousClock.Instant?
    private let now: () -> ContinuousClock.Instant

    init(now: @escaping () -> ContinuousClock.Instant = { .now }) {
        self.now = now
        playback.onTick = { [weak self] in self?.nextDay() }
    }

    var working: Bool {
        if case .loading = phase { return true }
        return false
    }

    func selectDay(_ index: Int) {
        pause()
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
        pause()
        if let hour = comparisonStart(count: count) {
            comparisonHour = max(0, min(24 - count, hour + step * count))
        } else {
            hourOffset = max(0, min(24 - count, (hourOffset / count + step) * count))
        }
    }

    func togglePlayback(in report: Forecast, count: Int) {
        if playing { return pause() }
        if comparisonHour == nil {
            let first = (day == 0 ? clockHour(report.current.time) : 0) + (hourOffset / count) * count
            comparisonHour = min(first % 24, 24 - count)
        }
        nextDay()
        playback.reset()
        playback.start()
    }

    private func nextDay() { day = (day + 1) % 7 }

    func pause() { playback.stop() }

    func showHours(_ index: Int, scrollToChart: Bool) {
        selectDay(index)
        if scrollToChart, let target = sections?.scrollOffset(for: .chart, alignment: .start, inset: 8),
           offset.y > target.y {
            offset = target
        }
    }

    func updateIfNeeded() {
        guard ticket > 0, !working else { return }
        if let lastUpdate, lastUpdate.duration(to: now()) < .seconds(900) { return }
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
            var request = HTTPRequest(city.url)
            #if WINUI
            // WinRT fails on this endpoint when it also advertises deflate.
            request.headers["Accept-Encoding"] = "gzip"
            #endif
            let response = try await app.send(request)
            guard ticket == observing, !Task.isCancelled else { return }
            guard response.status == 200 else {
                phase = .failed("The weather service returned HTTP \(response.status).")
                return
            }
            guard let report = Forecast.load(response.text) else {
                phase = .failed("The forecast data is incomplete or unreadable.")
                return
            }
            phase = .ready(report)
            lastUpdate = now()
        } catch {
            if observing == ticket, !Task.isCancelled { phase = .failed("Couldn’t reach the weather service.") }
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
