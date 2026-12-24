<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ActionElement

What an item that acts has - a menu's entry, a toolbar's button: what choosing it does, and how the platform marks it.

```swift
@State var deleted = false

Text(deleted ? "Deleted" : "Report.pdf")
    .contextMenu {
        Button("Delete") { deleted = true }
            .role(.destructive)
    }
```

## A command in a menu, on a bar

A [Button](../Button.md) written in a menu or on a bar is a command there. `.role(.destructive)` marks one that
loses something, in the color the platform warns in:

```swift
struct Attachment: View {
    @Environment(\.window) private var window
    @State private var name: String? = "Report.pdf"

    var body: some View {
        Text(name ?? "Nothing attached")
            .contextMenu {
                Button("Rename") { name = "Summary.pdf" }
                Button("Remove", policy: .ignoreWhileRunning, action: remove)
                    .role(.destructive)
            }
    }

    private func remove() async throws {
        if try await window.confirm("Remove the file?", accept: "Remove") { name = nil }
    }
}
```

The role is a look and asks nothing: the question is yours, as above. A role that names the window's main button,
`.primary` or `.cancel`, belongs to a button on a page ([its role](../../interface/keyboard.md#a-buttons-role)).

## Where platforms differ

- GNOME's menus mark no entry.

## Its members

Wears: [AutomationElement](AutomationElement.md) · [ClickElement](ClickElement.md)

Worn by: [MenuItem](../MenuItem.md) · [ToolbarButton](../ToolbarButton.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ActionElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `role` | `.role(_:)` | `ActionRole`: `.destructive`, `.normal` | What choosing the item does beyond its words: an ordinary action, or one that destroys something, which the platform marks. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
