<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PlaceholderElement

The words an element shows while it holds nothing: a field while it is empty, a picker while nothing is selected.

```swift
@State var city = ""

TextField($city)
    .placeholder("City")
```

## Words while there is nothing

A placeholder says what belongs there: in a field while it is empty, in a [Picker](../Picker.md) while nothing is
selected.

```swift
@State var city = ""
@State var plan: String? = nil

VStack {
    TextField($city)
        .placeholder("Gdynia")
        .accessibilityLabel("City")
    Picker(["Free", "Team"], selection: $plan)
        .placeholder("Choose a plan")
}
.spacing(8)
```

It is no label: it goes as the user types, and with it the only word saying what the field is. Name the field in
words beside it, or for a screen reader as above. It may come from a state, `.placeholder($hint)`, and in a field it
takes a color of its own, `.placeholderColor(.gray)`.

## Where platforms differ

- GNOME's picker shows nothing while nothing is selected.

## Its members

Worn by: [Picker](../Picker.md) · [SearchField](../SearchField.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [ToolbarSearchField](../ToolbarSearchField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PlaceholderElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `placeholder` | `.placeholder(_:)` | `String` | The words it shows while it holds nothing. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
