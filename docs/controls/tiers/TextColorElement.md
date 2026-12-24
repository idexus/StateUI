<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextColorElement

The color of text, wherever it is drawn.

```swift
Text("Overdue")
    .textColor(.firebrick)
```

## The color of words

Unsaid, words wear the platform's own color, which is readable in the light theme and in the dark one. A color of
yours has to be readable in both, so say a pair, or one of the colors that follow the theme:

```swift
@State var overdue = true

VStack {
    Text("Report").textColor(.text)
    Text("Edited yesterday").textColor(.text.opacity(0.6))
    Text("Due today")
        .textColor(overdue ? Color(light: .firebrick, dark: .tomato) : .text)
    Button("Done") { overdue = false }.textColor(.accent)
}
.spacing(4)
```

`.text` is what the platform writes in, `.accent` the accent in force. `.textColor(.black)` is the likely mistake:
on a dark page nothing is seen.

From a state, `.textColor($color)`, the color animates to each new value. A platform's icon beside the words takes
their color; a picture of yours keeps its own. On a button the color replaces the one its
[role](../../interface/keyboard.md#a-buttons-role) gives.

## Where platforms differ

- An iPhone's and an iPad's date and time fields keep the platform's own color.
- A page's bar keeps the platform's color for its items, but on the Web.

## Its members

Worn by: [Button](../Button.md) · [DatePicker](../DatePicker.md) · [Picker](../Picker.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextColorElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `textColor` | `.textColor(_:)` | `Color` | The color the text is drawn in. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
