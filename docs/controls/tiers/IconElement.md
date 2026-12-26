<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# IconElement

The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.

```swift
@State var shared = false

Button {
    shared = true
} label: {
    Label("Share", icon: .share)
}
```

## Which picture

The picture beside words is a file of yours, `"inbox.png"`, or one of the platform's own icons, `.save`
([Image](../Image.md) lists them). Where it is written follows from what it belongs to:

| Of | Write |
| --- | --- |
| a button, a toggle, a link, a [menu](../Menu.md), a picker's value | `Label("Save", icon: .save)` in its `label:` ([Label](../Label.md)) |
| a toggle, another one while it is off | `Label("Lock", icon: locked ? .lock : .unlock)` |
| a page: its tab, its mark in a sidebar | `.pageIcon("notes.png")` |
| every link of the application | `Style<Link>().icon(.link)` |

```swift
struct Note: View {
    @State private var said = "A note"

    var body: some View {
        VStack {
            Text(said)
            Button {
                said = "Saved"
            } label: {
                Label("Save", icon: .save)
            }
            Menu {
                Button("Rename") { said = "Renamed" }
                Button("Archive") { said = "Archived" }
            } label: {
                Label("More", icon: .more)
            }
        }
        .spacing(8)
        .pageIcon(.edit)
    }
}
```

The words are said even where the picture is alone, by [`.shows(.iconOnly)`](TextAndIconElement.md): a screen
reader reads them, and a menu shows them.

## Where platforms differ

- Android's and GNOME's menus show words alone.
- A switch and a check box show no picture on any platform: a toggle's is on its button, in a menu and on a bar.

## Its members

Worn by: [Button](../Button.md) · [Menu](../Menu.md) · [MenuItem](../MenuItem.md) · [MenuToggle](../MenuToggle.md) · [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [TabView](../TabView.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/IconElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `icon` | `Label(_:icon:)` for a control, `.icon(_:)` on a style, `.pageIcon(_:)` on a page | `ImageSource` | The picture beside its words, or for them. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
