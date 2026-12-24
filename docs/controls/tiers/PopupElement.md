<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PopupElement

What a control whose choices open over the page holds and reports - a picker, a date's and a time's: whether they show, and their opening and closing.

```swift
@State var due = LocalDate(year: 2026, month: 11, day: 7)
@State var choosing = false

DatePicker($due)
    .isOpen($choosing)
    .onDateChanged { day in print("due \(day)") }
    .onClosed { print("closed") }
```

## The list, the calendar, the clock

A [Picker](../Picker.md) of the menu kind, a [DatePicker](../DatePicker.md) and a [TimePicker](../TimePicker.md)
open their choices over the page at the user's press. `.isOpen(_:)` opens them from the application and follows the
user; `.onOpened` and `.onClosed` hear the user alone.

Not every platform lets an application do it, and there the words change nothing. So ask before you show a button
that opens it:

```swift
struct DueDay: View {
    @Environment(\.device) private var device
    @State private var day = LocalDate(year: 2026, month: 7, day: 1)
    @State private var choosing = false

    var body: some View {
        HStack {
            DatePicker($day).isOpen($choosing)
            if device.honors(PopupElementContract.isOpen, on: DatePickerContract.self) {
                Button("Choose a day") { choosing = true }
            }
        }
        .spacing(8)
    }
}
```

Closing is not choosing: the user may close it and keep the value. Hear a new value by the control's own event,
`.onDateChanged`, `.onTimeChanged` or `.onSelectionChanged`.

## Where platforms differ

| Platform | Opens and tells of |
| --- | --- |
| Android | all three; it opens a picker's list and leaves closing it to the user |
| GNOME | the calendar and the clock, not a picker's list |
| Windows | a picker's list and the calendar, not the clock |
| Mac | a picker's list alone |
| iPhone, iPad, Web | none: they open at the user's press |

## Its members

Worn by: [DatePicker](../DatePicker.md) · [Picker](../Picker.md) · [TimePicker](../TimePicker.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PopupElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `isOpen` | `.isOpen(_:)` | `Bool` | Whether its choices are showing. |
| `opened` | `.onOpened` |  | Its choices have opened. |
| `closed` | `.onClosed` |  | Its choices have closed - by a choice, a tap outside, or the platform. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
