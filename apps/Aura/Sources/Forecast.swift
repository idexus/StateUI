// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

struct City: Hashable {
    static let warsaw = City(name: "Warsaw", lat: 52.2297, lon: 21.0122, region: "Poland")

    let name: String
    let lat: Double
    let lon: Double
    let region: String
    var key: String { "\(lat):\(lon)" }
    var url: String {
        "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,pressure_msl,wind_speed_10m"
            + "&hourly=temperature_2m,weather_code,precipitation_probability,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"
            + "&timezone=auto&forecast_days=7"
    }
}

struct SearchAnswer: Decodable {
    struct Hit: Decodable {
        let name: String
        let latitude, longitude: Double
        let admin1, country: String?
        var city: City {
            City(
                name: name, lat: latitude, lon: longitude,
                region: [admin1, country].compactMap { $0 }.joined(separator: ", "))
        }
    }
    let results: [Hit]?
    static func address(_ query: String) -> String {
        let escaped = query.utf8.map { byte -> String in
            switch byte {
            case 48...57, 65...90, 97...122, 45, 46, 95: return String(Unicode.Scalar(byte))
            default: return "%" + (byte < 16 ? "0" : "") + String(byte, radix: 16, uppercase: true)
            }
        }.joined()
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(escaped)&count=8&language=en&format=json"
    }
}

enum SkyKind: Equatable { case sun, moon, partlySunny, partlyCloudy, cloud, fog, rain, snow, thunder }

struct Conditions {
    let caption: String
    let symbol: SkyKind
    init(_ wmo: Int, daylight: Bool) {
        (caption, symbol) =
            switch wmo {
            case 0: (daylight ? "Sunny" : "Clear", daylight ? .sun : .moon)
            case 1: ("Mostly clear", daylight ? .partlySunny : .partlyCloudy)
            case 2: ("Partly cloudy", daylight ? .partlySunny : .partlyCloudy)
            case 3: ("Overcast", .cloud)
            case 45, 48: ("Fog", .fog)
            case 51...55: ("Drizzle", .rain)
            case 56, 57, 66, 67: ("Freezing rain", .rain)
            case 61, 80: ("Light rain", .rain)
            case 63, 81: ("Rain", .rain)
            case 65, 82: ("Heavy rain", .rain)
            case 71...77, 85, 86: ("Snow", .snow)
            case 95...99: ("Thunderstorms", .thunder)
            default: ("Cloudy", .cloud)
            }
    }
}

func degrees(_ t: Double, _ fahrenheit: Bool) -> String {
    let n = Int((fahrenheit ? t * 1.8 + 32 : t).rounded())
    return (n < 0 ? "−" : "") + String(abs(n)) + "°"
}
func clockHour(_ t: String) -> Int { Int(t.dropFirst(11).prefix(2)) ?? 0 }
func dateLabel(_ iso: String, weekday: Bool = false, dayOnly: Bool = false) -> String {
    let a = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
    guard a.count == 3, (1...12).contains(a[1]), (1...31).contains(a[2]), a[0] > 1, a[0] < 10000 else { return "–" }
    let months = [
        "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November",
        "December",
    ]
    let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    let y = a[1] < 3 ? a[0] - 1 : a[0]
    let m = a[1] - 1
    let w = (y + y / 4 - y / 100 + y / 400 + [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4][m] + a[2]) % 7
    if dayOnly { return names[w] }
    return (weekday ? names[w] + ", " : "") + months[m] + " " + String(a[2])
}

struct Forecast: Decodable {
    struct Now: Decodable {
        let time: String
        let temperature_2m, apparent_temperature, relative_humidity_2m, wind_speed_10m, pressure_msl: Double
        let weather_code, is_day: Int
        var style: Conditions { Conditions(weather_code, daylight: is_day == 1) }
    }
    struct Days: Decodable {
        let time: [String]
        let weather_code: [Int]
        let temperature_2m_min, temperature_2m_max: [Double]
        let sunrise, sunset: [String]
        func name(_ i: Int) -> String {
            switch i {
            case 0: "Today"
            case 1: "Tomorrow"
            default: dateLabel(time[i], dayOnly: true)
            }
        }
    }
    struct Hours: Decodable {
        let time: [String]
        let temperature_2m: [Double]
        let is_day, weather_code: [Int]
        let precipitation_probability: [Int?]
    }
    let current: Now
    let hourly: Hours
    let daily: Days
    var timestamp: String { dateLabel(current.time) + " · " + current.time.dropFirst(11).prefix(5) }
    static func load(_ string: String) -> Forecast? {
        guard let f = try? JSONDecoder().decode(Self.self, from: Data(string.utf8)) else { return nil }
        let d = f.daily
        let h = f.hourly
        let c = f.current
        guard
            [
                d.time.count, d.weather_code.count, d.temperature_2m_min.count, d.temperature_2m_max.count,
                d.sunrise.count, d.sunset.count,
            ].allSatisfy({ $0 >= 7 }),
            [
                h.time.count, h.weather_code.count, h.temperature_2m.count, h.precipitation_probability.count,
                h.is_day.count,
            ].allSatisfy({ $0 >= 168 }),
            (0...23).contains(clockHour(c.time)), c.time.count >= 16,
            [c.temperature_2m, c.apparent_temperature, c.relative_humidity_2m, c.pressure_msl, c.wind_speed_10m]
                .allSatisfy({ abs($0) < 10000 }),
            d.temperature_2m_max.allSatisfy({ abs($0) < 200 }), d.temperature_2m_min.allSatisfy({ abs($0) < 200 }),
            h.temperature_2m.allSatisfy({ abs($0) < 200 })
        else { return nil }
        return f
    }
    struct Entry {
        let title: String, temperature: Double, rain: Int?, conditions: Conditions
    }
    func entries(_ day: Int, _ page: Int, count: Int, startingAt hour: Int? = nil) -> [Entry] {
        let now = clockHour(current.time)
        let first = hour.map { day * 24 + $0 } ?? ((day == 0 ? now : day * 24) + page * count)
        return (first..<(first + count)).compactMap { i in
            guard i >= 0, i < 168 else { return nil }
            let t = String(hourly.time[i].dropFirst(11).prefix(5))
            let style = Conditions(hourly.weather_code[i], daylight: hourly.is_day[i] == 1)
            return Entry(
                title: i == now ? "Now" : t,
                temperature: i == now ? current.temperature_2m : hourly.temperature_2m[i],
                rain: hourly.precipitation_probability[i], conditions: i == now ? current.style : style)
        }
    }
}
