<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ControlContentElement

What a control standing an author's views in place of its words and picture has - a button's, a toggle's, a link's.

```swift
@State var opened = 0

Button("My account") {
    opened += 1
} content: {
    HStack {
        Text("My account")
        Image(.forward)
            .controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
    }
}
```

## Views of your own in a control

A button, a toggle and a link can show a card in place of their words. The closure comes after what the control is
for, and the words stay as its name:

```swift
@State var opened = 0

Button("My account") {
    opened += 1
} content: {
    HStack {
        VStack {
            Text("My account")
            Text("Opened \(opened) times").font(.caption)
        }
        Spacer()
        Image(.forward)
    }
}
```

Everything about it - what it may hold, how a part follows the press, what a menu and a bar show instead - is on
[its own page](../ControlContent.md). Words with a picture beside them need none of this: they are a
[Label](../Label.md).

## Its members

Worn by: [Button](../Button.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ControlContentElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `showsContent` | `content:` in the initializer | `Bool` | Whether the control stands the content it holds in place of its words and picture; a control is made anew when it changes. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
