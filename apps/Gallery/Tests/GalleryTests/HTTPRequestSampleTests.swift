// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor final class HTTPRequestSampleTests: XCTestCase {
    func testWeatherReadingLinksToItsSourceAndLicense() async throws {
        var replies = TestResponses()
        replies.send { _ in
            let reply = #"{"current":{"temperature_2m":6,"wind_speed_10m":9}}"#
            return HTTPResponse(status: 200, body: Array(reply.utf8))
        }
        let window = try await TestWindow(configuration: .init(responses: replies)) { HTTPRequestSample() }
        try await window.element("httpRequest.weather").perform(.activate)
        try window.element("httpRequest.said").expect(TextElementContract.text, "6 °C, wind 9 km/h")
        try window.element("httpRequest.source").expect(TextElementContract.text, "Weather by Open-Meteo")
        try window.element("httpRequest.source").expect(ButtonContract.address, "https://open-meteo.com/")
        try window.element("httpRequest.license").expect(TextElementContract.text, "CC BY 4.0")
        try window.element("httpRequest.license").expect(ButtonContract.address, "https://creativecommons.org/licenses/by/4.0/")
        try await window.close()
    }
}
