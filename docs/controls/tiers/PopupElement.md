<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# PopupElement

What a control whose choices open over the page holds and reports - a picker, a date's and a time's: whether they show, and their opening and closing.

```swift
@State var due = CalendarDate(year: 2026, month: 11, day: 7)
@State var choosing = false

DatePicker($due)
    .isOpen($choosing)
    .onDateChanged { day in print("due \(day)") }
    .onClosed { print("closed") }
```

Worn by: [DatePicker](../DatePicker.md) · [Picker](../Picker.md) · [TimePicker](../TimePicker.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PopupElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `isOpen` | property | `Bool` | native |
| `onOpened` (`opened`) | event |  | native |
| `onClosed` (`closed`) | event |  | native |
