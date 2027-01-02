# The keyboard

Give a command a shortcut, mark the window's primary action, or handle a
key in the field where the user is typing.

| You want | Write |
| --- | --- |
| a key for a command, Command or Control with a letter | [`.keyboardShortcut("s")`](#a-shortcut) |
| Return for the main action, Escape for the way out | [`.role(.primary)`, `.role(.cancel)`](#a-buttons-role) |
| arrows moving a list of suggestions while the user types | [`.onKeyPressed([.upArrow, .downArrow])`](#a-fields-keys) |
| Return going on to the next field | [`.submitLabel(.next)`](../controls/tiers/SubmitElement.md) |
| the keyboard put on a field | [the field's handle](handles.md), `focus()` |

The [controls that can take focus](../controls/tiers/FocusElement.md) vary by
platform. A `Text`, shape, `Canvas` or stack cannot take focus. For example,
let the user adjust a drawing with a `Slider` or two buttons with shortcuts.

## A shortcut

A shortcut activates a button in the front window.

```swift
struct Editor: View {
    @State private var status = "Ready"

    var body: some View {
        VStack {
            Button("Save") { status = "Saved" }
                .keyboardShortcut("s")
            Button("Send") { status = "Sent" }
                .keyboardShortcut(.return, modifiers: [])
            Text(status)
        }
        .spacing(8)
    }
}
```

Press Command-S on an Apple device or Ctrl-S elsewhere to see **Saved**.
With no control using Return, press Return by itself to see **Sent**.

- A shortcut takes a `Key`, such as `"s"`, `.return`, `.escape`, `.delete`,
  an arrow key or `.f1` through `.f12`.
- The default modifier is `.primary` (Command or Control). Add `.shift` or
  `.alt` (Option or Alt) as needed. Use `modifiers: []` for a key by itself.
- While editing text, plain characters and spaces insert text, and Delete
  edits it. Shift alone keeps those keys in the field. Add `.primary` to
  a shortcut for deleting a record if it must work while typing.
- A disabled button, a hidden sidebar item and a button on a different
  tab or underneath the top page of a stack cannot take a shortcut.

Two panels can use the same shortcut. The focused editor determines which
panel saves.

```swift
struct Panels: View {
    @State private var left = ""
    @State private var right = ""
    @State private var saved = "Nothing saved"

    var body: some View {
        VStack {
            Grid {
                VStack {
                    TextEditor($left).height(100)
                    Button("Save") { saved = "Left: \(left)" }
                        .keyboardShortcut("s")
                }
                VStack {
                    TextEditor($right).height(100)
                    Button("Save") { saved = "Right: \(right)" }
                        .keyboardShortcut("s")
                }
                .gridColumn(1)
            }
            .columns(.fill(count: 2))
            .rows(.automatic)
            .columnSpacing(8)
            Text(saved)
        }
    }
}
```

Type in the right editor and use the shortcut. The result starts with
**Right**. StateUI walks up from the focused view to the nearest container
that also contains a matching command. If the nearest command is disabled,
the other panel's command won't run. Without focus, the first enabled
match in reading order wins. A debug build reports equally close matches.
Avoid relying on which one wins a tie.

A toggle takes a shortcut the same way and turns as a click turns it, against
what it shows. A bar's item and an entry of a menu bar or of a button's menu
take one too, and the shortcut chooses them as a click does; a menu shows it
beside the entry's words:

```swift
struct Document: View {
    @State private var exported = 0

    var body: some View {
        Text("Exported \(exported) times")
            .contextMenu {
                Button("Export…") { exported += 1 }
                    .keyboardShortcut("e", modifiers: [.primary, .shift])
            }
            .menuBar {
                Menu("File") {
                    Button("Export…") { exported += 1 }
                        .keyboardShortcut("e", modifiers: [.primary, .shift])
                }
                .joins(.file)
            }
            .toolbar {
                Button("Mark") { exported += 1 }
                    .keyboardShortcut("m")
            }
    }
}
```

A context menu can display a shortcut on platforms that show one. It
doesn't register the shortcut. In this example the menu bar handles it.

## A button's role

Use `.primary` for the main action and `.cancel` for the way out. A field
can submit the same action when it receives Return.

```swift
struct Rename: View {
    @State private var name = "Draft"
    @State private var saved = "Draft"

    var body: some View {
        VStack {
            TextField($name)
                .onSubmitted { saved = name }
            HStack {
                Button("Cancel") { name = saved }
                    .role(.cancel)
                Button("Rename") { saved = name }
                    .role(.primary)
            }
            Text("Saved as \(saved)")
        }
    }
}
```

| Role | Appearance | Default key |
| --- | --- | --- |
| `.normal` (default) | Standard button | None |
| `.primary` | Accent fill | Return |
| `.cancel` | Standard button | Escape |
| `.destructive` | Platform's destructive action color | None |

An explicit shortcut replaces the role's key. A button's own fill or text
color, or a style such as `Style<Button>(role:)`, overrides the role's colors.

Try typing a new name and pressing Return. A `TextField` or `SearchField`
receives Return through [`.onSubmitted`](../controls/tiers/SubmitElement.md).
A `TextEditor` inserts a new line. The primary button gets Return only if
the focused control leaves it available. A focused button presses itself on
Return on Android, Linux, Windows and the Web. A list holding the keyboard
takes Return before the main action on Linux, Windows and the Web - in every
selection, opening the selected item of a list selecting one - and only a
Return the window's shortcuts leave on a Mac, whose window offers them first.

## A field's keys

A field the user types into - `TextField`, `SearchField`, `TextEditor` -
hears the keys it names while it holds the keyboard:

```swift
struct Search: View {
    @State private var query = ""
    @State private var row = 0

    var body: some View {
        VStack {
            TextField($query)
                .isTextPredictionEnabled(false)
                .onKeyPressed([.upArrow, .downArrow, .tab, .escape]) { press in
                    switch press.key {
                    case .escape: query = ""
                    case .tab: row += press.modifiers.contains(.shift) ? -1 : 1
                    default: row += press.key == .upArrow ? -1 : 1
                    }
                }
            Text("Row \(row)")
        }
    }
}
```

The field takes a key it names before it types, moves its caret or ends its
words with it, and before a shortcut stating the same key; every other key goes
on as before. A word suggestion the platform shows in the field takes the
arrows and Escape first - on a Mac, after a word is typed - so a field taking
them while its user types says `.isTextPredictionEnabled(false)`. No view
around the field hears its keys, and while no field holds the keyboard no view
hears a key at all: such a key is a shortcut's. A key of
the whole window - Escape going back, F5 refreshing - is a button's or a menu
entry's shortcut, a bare key too: `.keyboardShortcut(.escape, modifiers: [])`.
The handler is handed the key and the keys held with it (`KeyPress`): Shift,
where it was - Tab and Shift-Tab are one key told apart by it. A key held with
the platform's own key or Alt belongs to shortcuts. Besides letters, digits,
Return, Escape, Delete, the arrows and F1 to F12, a field takes Tab, Space,
Home, End, Page Up and Page Down. `.onKeyPressed([.escape], policy:
.ignoreWhileRunning) { _ in try await close() }` takes a handler that awaits.

The arrows and Escape come from a hardware keyboard: an on-screen keyboard has
few such keys, and on Android its first Escape puts it away. While an input
method composes words in the field - choosing a word for Japanese or Chinese -
every key is the method's on a Mac, an iPhone or iPad, Linux and the Web: the
field hears none of them, and a shortcut acts only held with the platform's
own key - Command on a Mac, an iPhone, an iPad and an Apple device's browser,
Control elsewhere - or Alt (Option). A search field
on a page's bar is the bar's own and takes no keys: written with
`.onKeyPressed`, it is on no bar, which is said in debug - a field that
takes keys is in the page.
