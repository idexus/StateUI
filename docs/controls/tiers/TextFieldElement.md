<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextFieldElement

What a field of one line holds beside its words, a text field and a search field alike: the button that empties it.

```swift
@State var password = ""
@State var hidden = true

TextField($password)
    .isPassword($hidden)
    .showsClearButton(false)
```

## The button that empties it

A search field shows one by itself on most platforms, a plain field on few. `.showsClearButton(_:)` says it where
the platform's field can follow. Where it cannot, put a button beside the field:

```swift
@State var city = "Gdynia"

HStack {
    TextField($city)
        .placeholder("City")
        .width(200)
    Button("Clear") { city = "" }
        .isEnabled(!city.isEmpty)
}
.spacing(8)
```

## Its width

A field in a row is at least as wide as twenty digits, and as its placeholder, in its own font. A `.width`, a
`.fill` column of a [Grid](../Grid.md) or a room given by the layout takes their place.

## Where platforms differ

| Platform | Follows `.showsClearButton` |
| --- | --- |
| iPhone, iPad | in both fields |
| Mac, Web | in a search field; a text field has no such button |
| Android | in neither: it has no such button |
| GNOME | in neither: a search field always shows its own, a text field has none |
| Windows | in neither: a search field always shows its own |

## Its members

Worn by: [SearchField](../SearchField.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextFieldElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `showsClearButton` | `.showsClearButton(_:)` | `Bool` | Whether the field shows the native button that empties it. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
