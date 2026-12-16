import StateUI

/// The user's language, region, zone and calendar habits - the HOST's
/// answer, which is the point: Swift's own `Locale.current` is a fallback
/// `en_001` on Android, and a Windows app's Foundation has no zones at all.
struct UserLocaleSample: SampleContent, ExampleContent {
    // listing: UserLocaleSample
    /// The locale, as the host reports it.
    @Environment(\.locale) var locale
    // listing: end

    static let id = "locale"
    static let title = "Locale"
    static let summary = "Language, region, time zone and calendar habits - "
        + "the host's answer, on every platform."

    // listing: UserLocaleSample
    var body: some View {
        VStack {
            // The locale is read here, so a change to it builds this
            // closure.
            DebugInfoLabel()

            Text(locale.language?.identifier ?? "the host has not said")
                .font(.size(28).weight(.bold))
                .textAlignment(horizontal: .center)

            Text("language · \(locale.language?.language ?? "not said")")
                .font(.size(15))
            Text("region · \(locale.language?.region ?? "none")")
                .font(.size(15))
            // The user's languages, most wanted first - what a
            // localization following the system chooses from.
            Text("languages · \(locale.languages.map(\.identifier).joined(separator: ", "))")
                .font(.size(15))
            Text("zone · \(locale.timeZone?.identifier ?? "not said")")
                .font(.size(15))
            Text("clock · \(locale.uses24HourClock ? "24-hour" : "12-hour")")
                .font(.size(15))
            Text("week starts · \(locale.firstDayOfWeek)")
                .font(.size(15))
            Text(locale.isMetric ? "metric" : "not metric")
                .font(.size(15))
        }
        .spacing(10)
    }
    // listing: end

    var notes: (any View)? {
        Text("This is the host's answer on every platform, the zone an "
            + "IANA name everywhere. It is for LOGIC - a first weekday, a "
            + "24-hour clock, a unit - not for formatting.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
