// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what holds a number, a moment or a color, and what says how far work is.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let valueGuides: [Guide] = [
        (SliderContract.self, #"""
            ## The value and its ends

            A slider moves a `Double` between two ends, 0 and 1 unless said:

            ```swift
            @State var volume = 40.0

            VStack {
                Slider($volume)
                    .minimum(0)
                    .maximum(100)
                    .accessibilityLabel("Volume")
                Text("\(Int(volume)) %")
            }
            ```

            Given a plain value, `Slider(0.4)`, it shows that value and keeps nothing of the user's. Whole steps are the
            application's: keep the slider's own value and round what you show, or use a [Stepper](Stepper.md) for a small number.

            ```swift
            @State var raw = 3.0

            VStack {
                Slider($raw).minimum(1).maximum(5)
                Text("\(Int(raw.rounded())) of 5")
            }
            ```

            ## Driving something with it

            Hand the same state to what should follow. The host moves both, and no body is built again:

            ```swift
            @State var turn = 0.0

            VStack {
                Rectangle()
                    .fill(.cornflowerBlue)
                    .width(80)
                    .height(80)
                    .rotation($turn)
                Slider($turn).maximum(360)
            }
            .spacing(24)
            ```

            ## Hearing the user

            `.onValueChanged` hears each step of the drag, and nothing the application writes. `.onPressed` and `.onReleased` say
            when the user takes the thumb and lets it go, the moment to save:

            ```swift
            @State var level = 0.5
            @State var saved = 0.5

            Slider($level)
                .onReleased { saved = level }
            ```

            ## Moving it from the application

            Writing the state sends the thumb there. `motionChannel` moves it with a motion of its own:

            ```swift
            @State var level = 0.2

            VStack {
                Slider($level)
                Button("Full") {
                    try $level.motionChannel?.move(to: 1, .eased(.milliseconds(400)))
                }
            }
            ```

            ## Where platforms differ

            - GNOME's slider and Windows' say nothing of being held, so `.onPressed` and `.onReleased` are not heard there: save in
              `.onValueChanged`, or from the state.
            """#),

        (StepperContract.self, #"""
            ## The number and its steps

            Two buttons move a number by `.step`, between `.minimum` and `.maximum`. Some platforms' steppers show the number and
            others the buttons alone, so write it beside:

            ```swift
            @State var guests = 2.0

            HStack {
                Text("\(Int(guests)) guests")
                Spacer()
                Stepper($guests)
                    .minimum(1)
                    .maximum(12)
                    .step(1)
                    .accessibilityLabel("Guests")
            }
            ```

            The value is a `Double`; a step can be a half:

            ```swift
            @State var hours = 1.5

            VStack {
                Text("\(hours) h")
                Stepper($hours).minimum(0.5).maximum(8).step(0.5)
            }
            ```

            ## Hearing the user

            `.onValueChanged` hears a press, after the state is written; the application's write is heard by nobody:

            ```swift
            @State var copies = 1.0
            @State var note = ""

            Stepper($copies)
                .minimum(1)
                .maximum(20)
                .onValueChanged { value in note = value > 10 ? "That is a lot of paper" : "" }
            ```

            A state moved over a distance travels underneath, and the stepper shows its steps on the way, never a number between
            two.

            A wide range is quicker with a [Slider](Slider.md), an exact number typed with a [TextField](TextField.md) of
            `.inputPurpose(.numeric)`.
            """#),

        (ProgressBarContract.self, #"""
            ## Work with a known length

            `progress` is a fraction from 0 to 1. Work counted in steps divides by their number:

            ```swift
            @State var copied = 3
            let files = 8

            VStack {
                ProgressBar(Double(copied) / Double(files))
                Text("\(copied) of \(files)")
                Button("Next") { copied = min(copied + 1, files) }
            }
            .spacing(8)
            ```

            Given a state, the bar travels to each new value by itself:

            ```swift
            @State var done = 0.0

            VStack {
                ProgressBar($done)
                Button("Download", policy: .ignoreWhileRunning) {
                    for step in 1...4 {
                        try await Task.sleep(for: .milliseconds(400))
                        done = Double(step) / 4
                    }
                }
            }
            ```

            A value past either end is shown at that end. The user changes nothing here, so nothing is reported.

            Work whose length nobody knows is a [Spinner](Spinner.md); a place in a short sequence is `PositionDots(count:position:)`.

            ## Where platforms differ

            - A Mac draws the bar in the accent color the user chose: `.tint` changes nothing there.
            """#),

        (SpinnerContract.self, #"""
            ## Work with no known length

            A spinner turns while a `Bool` says so. Still, it shows nothing and keeps its room, so nothing around it moves:

            ```swift
            @State var loading = false
            @State var rows = 0

            HStack {
                Button("Load", policy: .ignoreWhileRunning) {
                    loading = true
                    defer { loading = false }
                    try await Task.sleep(for: .seconds(1))
                    rows += 20
                }
                Spinner($loading)
                Text("\(rows) rows")
            }
            .spacing(12)
            ```

            To give the room back, show it only while the work runs:

            ```swift
            @State var loading = true

            VStack {
                if loading {
                    Spinner(true)
                } else {
                    Text("Ready")
                }
            }
            ```

            `.width` and `.height` size it, `.tint` colors it, and `.accessibilityLabel("Loading the inbox")` says what it waits
            for. Work whose length is known is a [ProgressBar](ProgressBar.md).

            ## Where platforms differ

            - A Mac draws it in its own color: `.tint` changes nothing there.
            """#),

        (DatePickerContract.self, #"""
            ## Which type to keep

            | Your value | Write |
            | --- | --- |
            | a calendar day - a birthday, a due day | `LocalDate`, `DatePicker($day)` |
            | a day and a time of day with no zone | `LocalDateTime`, `DatePicker($visit.startsAt.date)` beside a [TimePicker](TimePicker.md) |
            | one moment for everybody - a meeting | Foundation's `Date`, given to both pickers |

            ```swift
            @State var due = LocalDate(year: 2026, month: 9, day: 30)

            VStack {
                DatePicker($due).accessibilityLabel("Due")
                Text("Due \(due.text)")
            }
            ```

            With a `Date` each picker writes its own half and leaves the other, down to the fraction of a second. What happens as the
            clocks change, or the device's zone does, is [one moment in two
            pickers](../concepts/dates-and-time.md#one-moment-in-two-pickers):

            ```swift
            import Foundation
            import StateUI

            struct Meeting: View {
                @State private var startsAt = Date()

                var body: some View {
                    HStack {
                        DatePicker($startsAt)
                        TimePicker($startsAt)
                    }
                    .spacing(12)
                }
            }
            ```

            ## The days offered

            `.minimum` and `.maximum` take a `LocalDate`. A day outside them shows at the nearer end, and the state keeps what was
            written until the user chooses:

            ```swift
            @State var arrival = LocalDate(year: 2026, month: 7, day: 1)
            @State var departure = LocalDate(year: 2026, month: 7, day: 8)

            HStack {
                DatePicker($arrival)
                    .maximum(departure)
                DatePicker($departure)
                    .minimum(arrival)
            }
            .spacing(12)
            ```

            `.format(.short)`, `.medium` and `.long` say how much of the day is written, in the user's own order and language.

            ## Hearing the user

            `.onDateChanged` hands on the day the user chose, after the state is written:

            ```swift
            @State var day = LocalDate(year: 2026, month: 7, day: 1)
            @State var changes = 0

            DatePicker($day)
                .onDateChanged { _ in changes += 1 }
            ```

            `.isOpen($choosing)`, `.onOpened` and `.onClosed` follow the calendar, where the platform tells of it. Ask first when a
            button opens it:

            ```swift
            struct DueDay: View {
                @Environment(\.device) private var device
                @State private var day = LocalDate(year: 2026, month: 7, day: 1)
                @State private var choosing = false

                var body: some View {
                    HStack {
                        DatePicker($day).isOpen($choosing)
                        if device.honors(PopupElementContract.isOpen, on: DatePickerContract.self) {
                            Button("Choose") { choosing = true }
                        }
                    }
                }
            }
            ```

            ## Where platforms differ

            - A Mac and a browser open the calendar at the user's press alone and say nothing of it.
            - A Mac writes the day in the user's own way, whatever form is asked. GTK and Windows write `.medium` as `.short`.
            - An iPhone and an iPad draw the words in their own font and color.
            - GTK's calendar offers every day; one chosen past the range becomes its end.
            """#),

        (TimePickerContract.self, #"""
            ## A time of day

            `LocalTime` is an hour and a minute on the wall, in no time zone - an alarm, an opening hour:

            ```swift
            @State var alarm = LocalTime(hour: 7, minute: 30)

            HStack {
                TimePicker($alarm).accessibilityLabel("Alarm")
                Text("Rings at \(alarm.text)")
            }
            .spacing(12)
            ```

            The clock is the user's own, of 12 hours or 24. `.format(.medium)` writes the seconds too, where the platform's field
            has them.

            A time beside a day in one value is a `LocalDateTime`: each picker writes its half.

            ```swift
            @State var visit = LocalDateTime(
                date: LocalDate(year: 2026, month: 5, day: 4),
                time: LocalTime(hour: 9, minute: 0))

            HStack {
                DatePicker($visit.date)
                TimePicker($visit.time)
            }
            .spacing(12)
            ```

            One moment for everybody, whatever their zone, is Foundation's `Date` ([DatePicker](DatePicker.md)). A time the clock
            skips that day is refused: the picker goes back and no event is called.

            ## Hearing the user

            ```swift
            @State var opens = LocalTime(hour: 9, minute: 0)
            @State var closes = LocalTime(hour: 17, minute: 0)

            HStack {
                TimePicker($opens)
                    .onTimeChanged { time in
                        if closes.hour <= time.hour { closes = LocalTime(hour: min(time.hour + 1, 23), minute: 0) }
                    }
                TimePicker($closes)
            }
            .spacing(12)
            ```

            The state is written before `.onTimeChanged` runs, and the application's write is heard by nobody.

            ## Where platforms differ

            - A Mac, Windows and a browser give an application no way to open the clock, nor say that the user did: `.isOpen`,
              `.onOpened` and `.onClosed` do nothing there.
            - A Mac writes the time in the user's own way, whatever form is asked, and Windows shows no seconds.
            - An iPhone and an iPad draw the words in their own font and color.
            """#),

        (ColorPickerContract.self, #"""
            ## The color

            The well shows a color and opens the platform's own picker. One state takes what the user chooses and paints whatever
            wears it, with nothing built again:

            ```swift
            @State var accent = Color.steelBlue

            VStack {
                ColorPicker($accent)
                    .accessibilityLabel("Accent")
                Rectangle()
                    .fill($accent)
                    .cornerRadius(8)
                    .height(60)
            }
            .spacing(12)
            ```

            `.choosesOpacity(true)` lets the user choose how clear it is; without it every color is opaque.

            ## Hearing the user

            `.onColorChanged` hears each change made in the picker, as a slider's drag is heard, and nothing the application writes:

            ```swift
            @State var ink = Color.black
            @State var recent: [Color] = []

            VStack {
                ColorPicker($ink)
                    .onColorChanged { color in recent = Array(([color] + recent).prefix(5)) }
                HStack {
                    ForEach(0..<recent.count) { index in
                        Rectangle().fill(recent[index]).width(24).height(24)
                    }
                }
                .spacing(4)
            }
            ```

            ## Where platforms differ

            - Android has no color picker: a `ColorPicker` shows *Android: unsupported ColorPicker* in red there. Offer named
              colors instead, on Android or everywhere:

            ```swift
            enum Ink: String, CaseIterable {
                case black = "Black", blue = "Blue", red = "Red"

                var color: Color {
                    switch self {
                    case .black: .black
                    case .blue: .steelBlue
                    case .red: .firebrick
                    }
                }
            }

            @State var ink = Ink.black

            HStack {
                Picker(Ink.allCases, selection: $ink) { $0.rawValue }
                Rectangle().fill(ink.color).width(24).height(24)
            }
            .spacing(8)
            ```

            - A browser's picker chooses no opacity: every color is opaque there.
            """#),
    ]
}
