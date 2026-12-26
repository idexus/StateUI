<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ToggleElement

What a control turned on and off holds and reports: a check box, a switch, a menu's and a toolbar's toggle.

```swift
@State var wifi = true

Toggle("Wi-Fi", isOn: $wifi)
    .onToggled { on in print("Wi-Fi \(on)") }
```

## On and off

What a [Toggle](../Toggle.md) shares wherever it is: on a page, in a [menu](../MenuToggle.md), on a
[bar](../ToolbarToggle.md). Its position is the state it is given, and `.onToggled` hears the user turn it:

```swift
struct Editor: View {
    @State private var locked = false
    @State private var turns = 0

    private var lock: Toggle {
        Toggle(isOn: $locked) { Label("Lock", icon: locked ? .lock : .unlock) }
            .onToggled { _ in turns += 1 }
    }

    var body: some View {
        VStack {
            lock.kind(.button)
            Text("Turned \(turns) times")
        }
        .toolbar { lock }
        .contextMenu { lock }
    }
}
```

The state holds the new position before the handler runs, so do not write it again there. A label that reads the state
says a picture for each.

## Where platforms differ

- A switch and a check box on a page show their words and no picture, on every platform.
- Android's and GNOME's menus show no pictures. Android's bar shows the state by its picture alone, so give
  each state its own there.

## Its members

Worn by: [MenuToggle](../MenuToggle.md) · [Toggle](../Toggle.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ToggleElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `isOn` | in the initializer | `Bool` | Whether it is on. |
| `toggled` | `.onToggled` | `Bool` | The user turned it, to the position it carries. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
