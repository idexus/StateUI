<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# RangeElement

What a control choosing a number in a range holds and reports: a slider, a stepper.

```swift
@State var volume = 5.0

Slider($volume)
    .minimum(0)
    .maximum(11)
    .onValueChanged { print($0) }
```

## A number between two ends

A [Slider](../Slider.md) is for a value set roughly, by hand, and a [Stepper](../Stepper.md) for a small number set
exactly. Both hold a `Double` between `.minimum`, 0 unless said, and `.maximum`:

```swift
@State var guests = 2.0
@State var volume = 40.0

VStack {
    Text("\(Int(guests)) guests, volume \(Int(volume))")
    Stepper($guests).minimum(1).maximum(12)
    Slider($volume).maximum(100)
}
.spacing(8)
```

A slider ends at 1 unless told otherwise and a stepper at 100, so a slider of a percentage that never leaves its end
is missing `.maximum(100)`. An end may come from a state, `.maximum($seats)`.

`.onValueChanged` runs after each user change updates the binding. For expensive work,
[wait for a pause](../../interface/composition-and-identity.md#waiting-for-a-pause) with
`.onChanged(volume, debounce: .milliseconds(300), policy: .cancelPrevious)`. This also handles changes
from your code and works where sliders do not report [`.onReleased`](PressElement.md).

## Its members

Worn by: [Slider](../Slider.md) · [Stepper](../Stepper.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/RangeElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `value` | read as `\.value` | `Double` | Where it stands, between the minimum and the maximum. |
| `valueChanged` | `.onValueChanged` | `Double` | The user changed it, to the value it carries. |
| `minimum` | `.minimum(_:)` | `Double` | The least value it takes. |
| `maximum` | `.maximum(_:)` | `Double` | The greatest value it takes. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
