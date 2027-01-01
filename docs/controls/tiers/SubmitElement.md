<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SubmitElement

Handles submission from a text field or search field and sets the label on the keyboard's Return key.

```swift
@State var city = ""
@State var saved = "No city saved"

VStack {
    TextField($city)
        .submitLabel(.done)
        .onSubmitted { saved = "Saved: \(city)" }
    Text($saved)
}
```

## What Return does

`.onSubmitted` runs when the user presses Return, or the key in its place on a keyboard on the screen.
`.submitLabel(_:)` says what that key is called and what the keyboard does next:

| Label | The keyboard on the screen |
| --- | --- |
| `.automatic`, unless said, `.done`, `.go`, `.search` | goes down |
| `.next` | goes on to the next field |
| `.send` | stays, for the next message |

```swift
struct Address: View {
    @State private var name = ""
    @State private var street = ""
    @State private var city = ""
    @State private var saved = false

    var body: some View {
        VStack {
            TextField($name).placeholder("Name").submitLabel(.next)
            TextField($street).placeholder("Street").submitLabel(.next)
            TextField($city)
                .placeholder("City")
                .submitLabel(.done)
                .onSubmitted { saved = true }
            Text(saved ? "Saved" : "Not saved")
        }
        .spacing(8)
    }
}
```

Next goes to the field the page reads next: in the order it is written, across a row and then down, past a field
hidden or disabled. A field is a `TextField`, a `SearchField` or a `TextEditor`: a date picker, a toggle and a button
are passed over. After the last one it stays. No handler and no handle is needed for it.

A [TextEditor](../TextEditor.md) has no submission: Return is a new line there. While a field is being typed into,
Return is the field's, so the window's [main button](../../interface/keyboard.md#a-buttons-role) does not take it:
do the same work in `.onSubmitted`.

## Where platforms differ

- A Mac, Windows and GNOME show no word for the key. `.next` hands the keyboard on all the same.
- On a page's bar a search submits, and hands the keyboard to no next field.

## Its members

Worn by: [SearchField](../SearchField.md) · [TextField](../TextField.md) · [ToolbarSearchField](../ToolbarSearchField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/SubmitElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `submitted` | `.onSubmitted` |  | The user submitted it - the return key, the search key. |
| `submitLabel` | `.submitLabel(_:)` | `SubmitLabel`: `.automatic`, `.done`, `.go`, `.next`, `.search`, `.send` | What the keyboard's return key is captioned; Next hands the keyboard on to the next field as it submits. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
