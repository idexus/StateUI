<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextAndIconElement

What an element showing words and a picture has - a button, a bar's item: which of them show.

```swift
@State var shown = TextAndIconShown.iconOnly
@State var deleted = false

Button {
    deleted = true
} label: {
    Label("Delete", icon: "trash.png")
}
.shows($shown)
```

## Words, picture, or both

| `.shows(_:)` | Shows |
| --- | --- |
| `.automatic`, unless said | both on a page; the picture alone on a bar |
| `.textAndIcon` | both |
| `.iconOnly` | the picture |
| `.textOnly` | the words |

```swift
struct Editor: View {
    @State private var saves = 0
    @State private var wide = true

    private var save: Button {
        Button {
            saves += 1
        } label: {
            Label("Save", icon: .save)
        }
    }

    var body: some View {
        VStack {
            save.shows(wide ? .textAndIcon : .iconOnly).tooltip("Save the note")
            Toggle("Show words", isOn: $wide)
            Text("Saved \(saves) times")
        }
        .spacing(8)
        .toolbar { save.shows(.textAndIcon) }
    }
}
```

Words out of sight still name the control to a screen reader, so write them as you would to be read. A button of
words alone, with nothing in its picture's place, is what you see when the label's `icon:` is nil: there is nothing
else to show. On a switch or a check box `.iconOnly` leaves the control alone, its words said and unseen.

## Where platforms differ

- On a bar an iPhone and an iPad show the picture or the words, never both, and so does a segment of a picker. A
  Mac's user decides for the whole toolbar, and an upright Android phone keeps the picture.
- A browser's picker holds words alone.

## Its members

Worn by: [Button](../Button.md) · [Picker](../Picker.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextAndIconElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `shows` | `.shows(_:)` | `TextAndIconShown`: `.automatic`, `.iconOnly`, `.textAndIcon`, `.textOnly` | Which of its words and picture show; words left out still name it to assistive technology. An element with no picture shows its words whatever this says. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
