import StateUI

/// A request through the platform's own networking: the weather in Kraków now, from Open-Meteo, which asks no key.
struct HTTPRequestSample: SampleContent, ExampleContent {
    // listing: HTTPRequestSample
    @Environment(\.application) private var application
    @State private var said = "Ask for the weather"
    // listing: end

    static let id = "httpRequest"
    static let title = "HTTP request"
    static let summary = "A request through the platform's own networking - the weather in Kraków, from Open-Meteo."

    // listing: HTTPRequestSample
    var body: some View {
        VStack {
            // What came back is read here, so an answer builds this closure.
            DebugInfoLabel()

            Button("Weather in Kraków", policy: .cancelPrevious, action: askTheWeather)
                .accessibilityIdentifier("httpRequest.weather")
                .alignment(horizontal: .center)

            Text(said)
                .accessibilityIdentifier("httpRequest.said")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            VStack {
                Link("Weather by Open-Meteo", address: "https://open-meteo.com/")
                    .accessibilityIdentifier("httpRequest.source")
                    .font(.size(12))
                Link("CC BY 4.0", address: "https://creativecommons.org/licenses/by/4.0/")
                    .accessibilityIdentifier("httpRequest.license")
                    .font(.size(12))
            }
            .spacing(4)
            .alignment(horizontal: .center)
        }
        .spacing(12)
    }

    private func askTheWeather() async throws {
        said = "Asking…"
        do {
            var request = HTTPRequest(
                "https://api.open-meteo.com/v1/forecast?latitude=50.06&longitude=19.94"
                    + "&current=temperature_2m,wind_speed_10m")
            #if WINUI
            // This endpoint can fail with WinRT's default compression negotiation.
            request.headers["Accept-Encoding"] = "gzip"
            #endif
            let response = try await application.send(request)
            // Any status is an answer: only no answer at all throws.
            guard response.status == 200 else {
                said = "The server answered \(response.status)"
                return
            }
            let temperature = Self.number("temperature_2m", in: response.text)
            let wind = Self.number("wind_speed_10m", in: response.text)
            said = "\(temperature) °C, wind \(wind) km/h"
        } catch StateUIError.notPerformed(_, let reason) {
            said = "No answer: \(reason)"
        }
    }

    /// The number after `"name":` in the answer's `current` part - as much of JSON as two numbers need.
    private static func number(_ name: String, in json: String) -> String {
        let current = json.split(separator: "\"current\":").last ?? ""
        guard let found = current.firstRange(of: "\"\(name)\":") else { return "?" }
        return String(current[found.upperBound...].prefix { "-.0123456789".contains($0) })
    }
    // listing: end

    var notes: (any View)? {
        Text("The request goes through the platform's own networking - its certificates, proxy and cookies. "
            + "Open-Meteo answers without a key.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
