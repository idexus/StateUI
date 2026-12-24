<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TintElement

A control's one accent color.

```swift
@State var on = true

Toggle($on)
    .tint(.green)
```

## One color of its own

A tint is the color a control draws its own marks in: the track of a switch that is on, the filled part of a slider,
a spinner. Unsaid it is the accent in force, so say one only where it means something:

```swift
@State var level = 0.8
@State var armed = true

VStack {
    Toggle("Alarm", isOn: $armed).kind(.checkbox).tint(.firebrick)
    Slider($level).tint(level > 0.7 ? .firebrick : .accent)
    ProgressBar(level).tint(.green)
    Image(.star).tint(.gold)
}
.spacing(12)
```

On an [Image](../Image.md) it colors the platform's icon; a picture of yours keeps its colors. One color for the
whole application is `application.accentColor` ([theme values](../../interface/styles-and-drawing.md#theme-values)).
A button's color is its `.background`.

## Where platforms differ

- A Mac draws a spinner, a progress bar and a switch in the accent its user chose; a check box and a slider take a
  tint.
- Android tints a check box, and not yet a switch or a toggle's button.
- A picker takes none on GNOME and on the Web.

## Its members

Worn by: [Image](../Image.md) · [Picker](../Picker.md) · [ProgressBar](../ProgressBar.md) · [Slider](../Slider.md) · [Spinner](../Spinner.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TintElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `tint` | `.tint(_:)` | `Color` | The color the control's own marks are drawn in - a switch's track, a slider's filled part, a spinner, the icon of the platform's an image shows; a picture of the application's keeps its own colors. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
