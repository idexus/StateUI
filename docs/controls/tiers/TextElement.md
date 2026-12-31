<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextElement

The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.

```swift
@State var count = 0

Button("Clicked \(count) times") { count += 1 }
```

## Words stand in the initializer

Every element that says words takes them first, as a `String` or as a state holding one. There is no modifier for
them:

```swift
@State var status = "Synced"
@State var count = 0

VStack {
    Text($status)
    Button("Clicked \(count) times") {
        count += 1
        status = "Changed"
    }
}
```

| Written | When the words change |
| --- | --- |
| `Text("\(count) items")` | the body that read `count` is built again |
| `Text($status)` | the platform's control is told, and nothing is built again |

Use the plain form until something changes many times a second. A field given a plain string, `TextField("Draft")`,
shows it and keeps nothing the user types: hand it the state.

Words an application says in more than one language are a [localization's](../../concepts/localization.md).

## Its members

Worn by: [Button](../Button.md) · [MapMarker](../MapMarker.md) · [Menu](../Menu.md) · [MenuHeading](../MenuHeading.md) · [MenuItem](../MenuItem.md) · [MenuToggle](../MenuToggle.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarSearchField](../ToolbarSearchField.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `text` | in the initializer | `String` | The words it shows. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
