<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextInput

What every field a user types into has: the text's limits and selection, the keyboard it asks for, and the placeholder shown while it is empty.

```swift
@State var email = ""
@State var selected = 0

TextField($email)
    .placeholder("name@example.com")
    .inputPurpose(.email)
    .maximumLength(80)
    .onSelectionChanged { selected = $0.count }
```

## What every field has

[TextField](../TextField.md) is one line, [TextEditor](../TextEditor.md) several, [SearchField](../SearchField.md)
the platform's search field. Each shows a state holding a `String` and writes back what the user types. This page is
what the three share; what the return key does is [SubmitElement](SubmitElement.md).

```swift
@State var note = ""
@State var edits = 0

VStack {
    TextField($note)
        .placeholder("A note")
        .maximumLength(80)
        .onTextChanged { _ in edits += 1 }
    Text("\(note.count) of 80, \(edits) edits")
}
.spacing(8)
```

`.onTextChanged` hears the user alone, after the state is written. A write of the application's shows in the field
and is heard by nobody. `.maximumLength` stops the typing there.

## What the text is for

`.inputPurpose(_:)` picks the keyboard on the screen, the checking, and what the platform offers to fill in:

| Purpose | For |
| --- | --- |
| `.automatic`, unless said | the platform's own keyboard, correction and capitals |
| `.text` | sentences: a capital at each start, checked and predicted |
| `.chat` | a conversation: emoji, no correction in the way |
| `.plain` | a code or a name: no correction, capitals or suggestions |
| `.email`, `.url` | an address, its signs at hand |
| `.numeric`, `.telephone` | digits, a phone's keypad |
| `.username` | the name to sign in with, offered from those the platform keeps |
| `.newPassword` | a password being made, on a field of `.isPassword(true)`: the platform offers a strong one and keeps it |
| `.oneTimeCode` | a code received by message |

```swift
@State var name = ""
@State var password = ""

VStack {
    TextField($name).placeholder("Name").inputPurpose(.username)
    TextField($password).placeholder("New password").isPassword(true).inputPurpose(.newPassword)
}
.spacing(8)
```

A purpose is no check. On most platforms a `.numeric` field still takes letters that are pasted into it, so read the
text as a number before you trust it: `Int(text)` is nil for anything else.

`.isSpellCheckEnabled(false)` and `.isTextPredictionEnabled(false)` turn off the marks and the suggested words for
what is not prose. `.isReadOnly(true)` lets the user select and copy and change nothing, where `.isEnabled(false)`
takes the field out of use.

## The caret and the selection

A `TextSelection` says where the selection starts and how many characters it holds; none is the caret alone. Both
count characters as a reader sees them, so one emoji is one. `.selection($range)` carries it both ways:

```swift
struct NotePage: View {
    @State private var draft = "A note"
    @State private var range = TextSelection()

    var body: some View {
        VStack {
            TextEditor($draft)
                .selection($range)
                .height(120)
            Text("\(range.count) selected from \(range.start)")
            Button("Select all") { range = TextSelection(start: 0, count: .max) }
            Button("Go to the end") { range = TextSelection(start: draft.count) }
        }
        .spacing(8)
    }
}
```

A selection past the end is held to the text, so `count: .max` reaches it. With a plain value,
`.selection(TextSelection(start: 0, count: .max))` selects once: a name filled in for the user to replace.

To hear the user alone, with a state or without one, write `.onSelectionChanged`. It is handed the range, after the
text it belongs to is written:

```swift
@State var draft = "Read the draft twice."
@State var selected = 0

VStack {
    TextEditor($draft)
        .onSelectionChanged { range in selected = range.count }
        .height(120)
    Text("\(selected) selected")
}
```

[Show a selection and count user changes](../../authoring/review-desk.md) takes it to a passing test.

## Undo

Undo takes back what the user typed, and the state follows as it follows typing. It never takes back the
application's words: after a write of yours the field has nothing of the typing before it to undo.

## Where platforms differ

- A Mac has no keyboard on the screen: a purpose sets the checking and what is filled in there.
- Windows and GNOME fill in no names, passwords or codes.
- Android turns the spelling marks off with the suggestions, `.isTextPredictionEnabled(false)`, never alone.
- Windows' search field offers no caret and no selection. A search on a page's bar has neither on any platform: put
  the field in the page where they matter.
- Safari keeps the steps to undo from before a write of the application's.

## Its members

Wears: [View](View.md) · [FocusElement](FocusElement.md) · [KeyboardElement](KeyboardElement.md) · [PlaceholderElement](PlaceholderElement.md)

Worn by: [SearchField](../SearchField.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/TextInputContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `inputPurpose` | `.inputPurpose(_:)` | `InputPurpose`: `.automatic`, `.chat`, `.email`, `.newPassword`, `.numeric`, `.oneTimeCode`, `.plain`, `.telephone`, `.text`, `.url`, `.username` | What the text is for, which picks the on-screen keyboard. |
| `isReadOnly` | `.isReadOnly(_:)` | `Bool` | Whether the text can be selected and copied but not changed. |
| `isSpellCheckEnabled` | `.isSpellCheckEnabled(_:)` | `Bool` | Whether the platform's spellcheck marks the text. |
| `isTextPredictionEnabled` | `.isTextPredictionEnabled(_:)` | `Bool` | Whether the platform suggests the next word. |
| `maximumLength` | `.maximumLength(_:)` | `Int` | The most characters the field holds. |
| `placeholderColor` | `.placeholderColor(_:)` | `Color` | The placeholder's color. |
| `selection` | `.selection(_:)` | `TextSelection` | The part of the text that is selected: where it starts and how many characters it holds, the caret alone where it holds none. |
| `selectionChanged` | `.onSelectionChanged` | `TextSelection` | The user moved the selection, with the one the field holds. |
| `textChanged` | `.onTextChanged` | `String` | The user changed the text, with the text the field holds. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
