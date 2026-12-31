// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// listing: LocalDateTimeSample
// `Visit` is a package's that has never heard of an interface: `var startsAt: LocalDateTime`, `var timeZone: TimeZoneName`.
import GalleryModels
import StateUI

extension SceneKey where Value == Visit {
    static let visit = SceneKey("gallery.visit")
}
// listing: end

/// A day and a time of day in one value, each half in its own picker, kept with the scene.
struct LocalDateTimeSample: SampleContent, ExampleContent {
    // listing: LocalDateTimeSample
    @State(sceneKey: .visit) private var visit = Self.christmasEve

    /// Half past two in the afternoon, 15 seconds and 237 milliseconds.
    private static let christmasEve = Visit(
        startsAt: LocalDateTime(
            date: LocalDate(year: 2026, month: 12, day: 24),
            time: LocalTime(hour: 14, minute: 30, second: 15, millisecond: 237)),
        timeZone: "Europe/Warsaw")
    // listing: end

    static let id = "localDateTime"
    static let title = "LocalDateTime"
    static let summary = "A day and a time of day in one value, with no time zone."

    // listing: LocalDateTimeSample
    var body: some View {
        VStack {
            DebugInfoLabel()

            HStack {
                DatePicker($visit.startsAt.date)
                    .accessibilityIdentifier("visit.day")
                    .accessibilityLabel("Day of the visit")

                TimePicker($visit.startsAt.time)
                    .accessibilityIdentifier("visit.time")
                    .accessibilityLabel("Time of the visit")
            }
            .spacing(12)
            .wraps(true)
            .alignment(horizontal: .center)

            Text("\(visit.startsAt.date.text) at \(visit.startsAt.time.text), "
                + "\(visit.startsAt.time.millisecond) ms, \(visit.timeZone)")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            Button("Christmas Eve") { visit = Self.christmasEve }
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Change the device's time zone: the visit still says what it said. Pick a day: where the platform brings "
            + "a window back with the application, it comes back with it, to the millisecond.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
