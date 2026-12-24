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
struct Player: View {
    @State private var playing = false
    @State private var turns = 0

    private var play: Toggle {
        Toggle(isOn: $playing) { Label("Play", icon: .pause) }
            .offIcon(.play)
            .onToggled { _ in turns += 1 }
    }

    var body: some View {
        VStack {
            play.kind(.button)
            Text("Turned \(turns) times")
        }
        .toolbar { play }
        .contextMenu { play }
    }
}
```

The state holds the new position before the handler runs, so do not write it again there. `.offIcon` is the picture
while off, in place of the label's own; a toggle whose label has no picture is told so in the log.

## Where platforms differ

- A switch and a check box on a page show their words and no picture, on every platform.
- Android's and GNOME's menus show no pictures. Android's bar shows the state by its picture alone, so write
  `.offIcon`.

## Its members

Worn by: [MenuToggle](../MenuToggle.md) · [Toggle](../Toggle.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ToggleElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `isOn` | in the initializer | `Bool` | Whether it is on. |
| `toggled` | `.onToggled` | `Bool` | The user turned it, to the position it carries. |
| `offIcon` | `.offIcon(_:)` | `ImageSource` | The picture it shows while off, in place of its icon - the picture it shows while on; unwritten, its icon both ways. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
