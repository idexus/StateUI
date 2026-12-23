// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// listing: MomentPickersSample
// `Date`'s own module, without the calendars and languages a Web module would carry with it.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
// `Appointment` is a package's that has never heard of an interface: `var startsAt: Date`.
import GalleryModels
import StateUI
// listing: end

/// One `Date` in a day's picker and a time's: each edits its part of the one moment.
struct MomentPickersSample: SampleContent, ExampleContent {
    // listing: MomentPickersSample
    @Environment(\.locale) private var locale
    // 1 June 2026, 07:15:42.237 in UTC.
    @State private var appointment = Appointment(startsAt: Date(timeIntervalSince1970: 1_780_298_142.237))
    @State private var said = "Nothing picked yet"
    // listing: end

    static let id = "momentPickers"
    static let title = "One moment, two pickers"
    static let summary = "A day and a time picked for one Date, in the device's zone."

    // listing: MomentPickersSample
    var body: some View {
        VStack {
            DebugInfoLabel()

            HStack {
                DatePicker($appointment.startsAt)
                    .format(.long)
                    .accessibilityIdentifier("moment.day")
                    .accessibilityLabel("Day")
                    .onDateChanged { said = "Day picked: \($0.text)" }

                TimePicker($appointment.startsAt)
                    .accessibilityIdentifier("moment.time")
                    .accessibilityLabel("Time")
                    .onTimeChanged { said = "Time picked: \($0.text)" }
            }
            .spacing(12)
            .wraps(true)
            .alignment(horizontal: .center)

            Text("\(seconds) seconds since 1970")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            Text("\(said), in \(locale.timeZone?.identifier ?? "the device's zone")")
                .font(.size(13))
                .textAlignment(horizontal: .center)

            HStack {
                Button("An hour later") { appointment.startsAt.addTimeInterval(3_600) }

                Button("A week later") { appointment.startsAt.addTimeInterval(7 * 86_400) }
            }
            .spacing(10)
            .wraps(true)
            .alignment(horizontal: .center)
        }
        .spacing(12)
    }

    /// The moment itself, to the millisecond: what no picker shows stands as it stood.
    private var seconds: String {
        let milliseconds = Int64((appointment.startsAt.timeIntervalSince1970 * 1_000).rounded())
        let part = String(1_000 + milliseconds % 1_000).dropFirst()
        return "\(milliseconds / 1_000).\(part)"
    }
    // listing: end

    var notes: (any View)? {
        Text("Pick a day, then a time: both write the one moment, and .237 stays. The buttons move it from the program, "
            + "and no pick is said.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
