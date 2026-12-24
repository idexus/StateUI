<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ChoiceElement

What one value chosen out of a list holds and reports: a picker's, and a picker's options in a menu.

```swift
@State var size = "M"

Picker(["S", "M", "L"], selection: $size) { Label($0, icon: .home) }
    .onSelectionChanged { print("Size \(size)") }
```

## One of several

What a [Picker](../Picker.md) shares on a page, in a [menu](../MenuPicker.md) and on a bar. You give it values of
your own and the state holding the chosen one. Places in the list are the library's to count:

```swift
enum Order: String, CaseIterable { case name = "Name", date = "Date" }

struct Files: View {
    @State private var order = Order.name
    @State private var changes = 0

    private var sorting: Picker {
        Picker(Order.allCases, selection: $order) { $0.rawValue }
            .onSelectionChanged { changes += 1 }
    }

    var body: some View {
        VStack {
            sorting
            Text("Sorted by \(order.rawValue), changed \(changes) times")
        }
        .contextMenu { sorting }
    }
}
```

`.onSelectionChanged` is handed nothing: the state already holds the choice, so read it there. It hears the user
alone, and says nothing when they choose the value already chosen.

## Where platforms differ

- A browser's list shows words alone; so do Android's and GNOME's menus.

## Its members

Worn by: [MenuPicker](../MenuPicker.md) · [Picker](../Picker.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ChoiceElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Value | What it is |
| --- | --- | --- | --- |
| `icons` | `Picker(_:selection:label:)` | `[ImageSource?]` | The picture each option shows with its words, in the options' order, nothing for one of words alone; none where every one is. |
| `options` | `Picker(_:selection:label:)` | `[String]` | The list to choose from, in the order it is offered. |
| `optionsVersion` |  | `Int` | A number raised each time the values behind the options move, whatever their captions say: a row made under another number stands for nothing. |
| `selectedIndex` | `Picker(_:selection:label:)` | `Int` | Which item is selected, counted from zero; -1 for none. |
| `selectedIndexChanged` | `.onSelectionChanged` | `Int` | The user changed the selection, to the index it carries. |

A member with nothing under *Written* is StateUI's own: another modifier or the initializer writes it.
