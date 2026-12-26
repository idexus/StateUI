<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# IconPlacementElement

Where an element's picture stands beside its words, and how large: the side, the gap and the square it stands in.

```swift
@State var surprised = false

Button {
    surprised = true
} label: {
    Label("Surprise me", icon: "nav_surprise.png").iconSide(.top).iconSpacing(6).iconSize(24)
}
```

## Where the picture stands

The [Label](../Label.md) of a button, a toggle, a link or a menu in content says on which side of the words its picture is, how far
from them and how large. A style, [installed](../../interface/styles-and-drawing.md#style-sheets) once, says it for
all of them:

```swift
@MainActor
enum Tools {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Button>()
                .iconSize(18)
                .iconSpacing(6)
        }
    }
}

struct Bar: View {
    @State private var said = ""

    var body: some View {
        HStack {
            Button {
                said = "Copied"
            } label: {
                Label("Copy", icon: .copy)
            }
            Button {
                said = "Shared"
            } label: {
                Label("Share", icon: .share).iconSide(.top).iconSize(28)
            }
        }
        .spacing(8)
    }
}
```

Sides are `.start` and `.end`, which follow the writing direction, `.top` and `.bottom`; `.automatic`, unless said,
is before the words. `.iconSize(18)` puts the picture in a square of 18 points. Say it for a row of tools: unsaid,
each platform sizes the picture by itself.

A menu's entry and a bar's item place the picture their own way, whatever is said here.

## Where platforms differ

- A Mac's button keeps its own gap between the picture and the words.
- A switch and a check box have no picture to place: this is for a toggle of `.kind(.button)`.

## Its members

Worn by: [Button](../Button.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/IconPlacementElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `iconSide` | `.iconSide(_:)` | `IconSide`: `.automatic`, `.bottom`, `.end`, `.start`, `.top` | Which side of the words the picture stands on. |
| `iconSpacing` | `.iconSpacing(_:)` | `Double` | The gap between the picture and the words, in device units. |
| `iconSize` | `.iconSize(_:)` | `Double` | The side of the square the picture stands in, in points: a platform's glyph drawn to fit it, a picture fitted in it as its content mode says; the platform's own size unless set. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
