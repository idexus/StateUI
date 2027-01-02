<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# KeyboardElement

Reports specific keys pressed while the element has keyboard focus. A text field can use the arrow keys to select a suggestion.

```swift
@State var query = ""
@State var lastKey = "Press an arrow key"

VStack {
    TextField($query)
        .onKeyPressed([.upArrow, .downArrow]) { press in
            lastKey = press.key == .upArrow ? "Up" : "Down"
        }
    Text($lastKey)
}
```

## Keys while the user types

Use `.onKeyPressed` to handle specific keys while a field has focus. In this example the arrows move
through suggestions, Return accepts the highlighted city and Escape clears the text.

```swift
struct Lookup: View {
    private let cities = ["Gdańsk", "Gdynia", "Sopot"]
    @State private var query = ""
    @State private var row = 0

    var body: some View {
        VStack {
            TextField($query)
                .placeholder("City")
                .isTextPredictionEnabled(false)
                .onKeyPressed([.upArrow, .downArrow, .escape]) { press in
                    switch press.key {
                    case .escape: query = ""
                    case .upArrow: row = max(0, row - 1)
                    default: row = min(cities.count - 1, row + 1)
                    }
                }
                .onSubmitted { query = cities[row] }
            ForEach(0..<cities.count) { index in
                Text(cities[index]).font(.weight(index == row ? .bold : .regular))
            }
        }
        .spacing(4)
    }
}
```

The field takes a key it names before it types it or moves the caret, and before a shortcut stating the same key.
Every other key goes on as before. `press.modifiers.contains(.shift)` tells Shift-Tab from Tab. The keys are letters
and digits, written as `"a"`, and `.return`, `.escape`, `.delete`, `.tab`, `.space`, the arrows, `.home`, `.end`,
`.pageUp`, `.pageDown` and `.f1` to `.f12`.

## What it does not hear

| You want | Write |
| --- | --- |
| a key with Command, Control or Alt | a [shortcut](ShortcutElement.md) |
| a key while no field has the keyboard | a shortcut of a bare key, `.keyboardShortcut(.escape, modifiers: [])` |
| Return, to send | `.onSubmitted` ([SubmitElement](SubmitElement.md)) |
| each change of the words | `.onTextChanged`: a phone's keyboard on the screen has few such keys |

Say `.isTextPredictionEnabled(false)` beside the arrows and Escape, as above: a word the platform suggests in the
field takes them first. A `SearchField` written with `.onKeyPressed` is in the page alone and on no bar. [A
field's keys](../../interface/keyboard.md#a-fields-keys) has the rest: what a Japanese or a Chinese input method
takes, and what an on-screen keyboard sends.

[Split dividers](../SplitDivider.md) also respond to keys. The split handles them automatically.
Use `divider.isFocused` to draw a focus indicator in your custom divider.

## Its members

Worn by: [SearchField](../SearchField.md) · [SplitDivider](../SplitDivider.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/KeyboardElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `keyPressed` | `.onKeyPressed` | `(Key, KeyModifiers)` | A key listed in `keysTaken` and the modifiers held when the user pressed it. |
| `keysTaken` | `.onKeyPressed(_:_:)` | `[Key]` | The keys the element takes as they are pressed, in StateUI's order. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
