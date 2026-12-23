import StateUI

/// A time of day in a picker - bound, and one-way with the write back by hand.
struct TimePickerSample: SampleContent, ExampleContent {
    // listing: TimePickerSample
    @State private var alarm = LocalTime(hour: 7, minute: 30)
    @State private var picks = 0
    // listing: end

    static let id = "timePicker"
    static let title = "TimePicker"
    static let summary = "A time of day chosen from a clock, in no time zone."

    // listing: TimePickerSample
    var body: some View {
        VStack {
            // `alarm` is printed below, so picking a time builds this closure;
            // the picker itself is handed the state.
            DebugInfoLabel()

            TimePicker($alarm)
                .accessibilityIdentifier("timePicker.alarm")
                .accessibilityLabel("Alarm")
                .format(.short)

            Text("Alarm at \(alarm.text)")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            HStack {
                Button("Morning") { alarm = LocalTime(hour: 7, minute: 30) }

                Button("Lunch") { alarm = LocalTime(hour: 12, minute: 0) }

                Button("Evening") { alarm = LocalTime(hour: 21, minute: 5) }
            }
            .spacing(10)
            .wraps(true)
            .alignment(horizontal: .center)

            SectionTitle("One-way, written back by hand")

            // The same time, one-way: the plain value is what puts it in the
            // field, and the write back is by hand.
            TimePicker(alarm)
                .accessibilityIdentifier("timePicker.alarm.oneWay")
                .accessibilityLabel("Alarm, written back by hand")
                .format(.short)
                .onTimeChanged { time in
                    alarm = time
                    picks += 1
                }

            Text(picks == 0
                ? "onTimeChanged has not fired"
                : "onTimeChanged: \(alarm.text), \(picks) so far")
                .font(.size(13))
                .textAlignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("A `LocalTime` is a time of day and no moment: an alarm at half past seven rings "
                + "at half past seven wherever the device goes. Whether the user sees 21:05 or "
                + "9:05 PM is the host's to decide, from the user's locale and the `.format`.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`TimePicker(alarm)` takes the time as a plain value, so it only shows "
                + "it, and nothing comes back on its own: the `alarm = time` in "
                + "`onTimeChanged` is exactly the write `TimePicker($alarm)` above makes "
                + "for you, which is why both fields move together.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The count answers the USER: the three buttons write `alarm` from the "
                + "tree, both fields follow, and no event fires.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
