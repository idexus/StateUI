// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@testable import AuraUI

enum ForecastFixture {
    // All 168 hours come from this synthetic HTTP response in the test target only.
    static let response: String = {
        let dates = (1...7).map { "2026-03-0\($0)" }
        let hours = dates.flatMap { date in (0..<24).map { "\(date)T\($0 < 10 ? "0" : "")\($0):00" } }
        let temperatures = (0..<168).map { $0 / 24 + $0 % 12 }
        func list(_ strings: [String]) -> String { strings.map { "\"\($0)\"" }.joined(separator: ",") }
        let codes = Array(repeating: 1, count: 168)
        return """
            {
              "current":{"time":"2026-03-01T04:00","temperature_2m":4,"apparent_temperature":1,
                         "relative_humidity_2m":72,"wind_speed_10m":10,"pressure_msl":1010,"weather_code":1,"is_day":0},
              "hourly":{"time":[\(list(hours))],"temperature_2m":\(temperatures),"weather_code":\(codes),
                        "is_day":\(codes),"precipitation_probability":\(codes)},
              "daily":{"time":[\(list(dates))],"weather_code":[0,1,2,3,61,75,95],
                       "temperature_2m_min":[-2,0,1,3,3,4,4],"temperature_2m_max":[11,12,13,14,15,16,17],
                       "sunrise":[\(list(dates.map { $0 + "T06:00" }))],"sunset":[\(list(dates.map { $0 + "T18:00" }))]}
            }
            """
    }()

    static let places = """
        {"results":[{"name":"London","latitude":51.51,"longitude":-0.13,"country":"United Kingdom"}]}
        """

    static func report() throws -> Forecast {
        try XCTUnwrap(Forecast.load(response))
    }
}
