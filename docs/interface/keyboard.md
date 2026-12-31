# The keyboard

A shortcut for a command, the window's main action on Return, and the keys a
field hears while the user types.

| You want | Write |
| --- | --- |
| a key for a command, Command or Control with a letter | [`.keyboardShortcut("s")`](#a-shortcut) |
| Return for the main action, Escape for the way out | [`.role(.primary)`, `.role(.cancel)`](#a-buttons-role) |
| arrows moving a list of suggestions while the user types | [`.onKeyPressed([.upArrow, .downArrow])`](#a-fields-keys) |
| Return going on to the next field | [`.submitLabel(.next)`](../controls/tiers/SubmitElement.md) |
| the keyboard put on a field | [the field's handle](handles.md), `focus()` |

A field has the keyboard while the user types in it, and a list, a button or a
toggle where the platform gives it one ([who can have it](../controls/tiers/FocusElement.md)).
A `Text`, a shape, a `Canvas` and a layout never do, so they hear no keys. Give what
is drawn a control of its own to work it by, a `Slider` or two `Button`s with
shortcuts, or [a native control](extending.md) that takes the keyboard.

## A shortcut

A button presses from the keyboard while its window is in front:

```swift
struct Editor: View {
    @State private var saved = 0

    var body: some View {
        HStack {
            Button("Save") { saved += 1 }
                .keyboardShortcut("s")
            Button("Send") { saved += 1 }
                .keyboardShortcut(.return, modifiers: [])
        }
    }
}
```

A shortcut is a `Key` - a character, `"s"`, or one of `.return`, `.escape`,
`.delete`, the arrows and `.f1` to `.f12` - with the keys held with it, or with
none: `keyboardShortcut("1", modifiers: [])` presses a button on the key `1`
alone, except while a field is being typed into, where the `1` is written -
a bare `.space` writes a space, Delete edits the text and Return ends what was
typed. Shift alone keeps these keys in the field. Give a shortcut for deleting
a record a modifier such as `.primary` if it should also act while typing.
`.primary` alone is held unless the shortcut says otherwise: Command on Apple's
platforms, Control on Windows, Linux and Android, so one `keyboardShortcut("s")`
is ⌘S on the Mac and Ctrl+S elsewhere; `.shift` and `.alt` add Shift and
Option or Alt. A disabled button's shortcut presses nothing, and a button on
a page out of sight - beneath a stack's top, behind another tab - takes none, nor
does an item no bar shows now, such as one hidden with the sidebar.

Two controls in one window may state the same shortcut: the one nearest the
keyboard takes it. Two panels each saving their own words with ⌘S save the
panel being typed in, neither knowing of the other:

```swift
struct Panels: View {
    @State private var left = ""
    @State private var right = ""
    @State private var saved: [String] = []

    var body: some View {
        HStack {
            VStack {
                TextEditor($left)
                Button("Save") { saved.append(left) }
                    .keyboardShortcut("s")
            }
            VStack {
                TextEditor($right)
                Button("Save") { saved.append(right) }
                    .keyboardShortcut("s")
            }
        }
    }
}
```

Nearest is the fewest steps from the view holding the keyboard to a view
holding both. The nearest one disabled presses nothing - not the other
panel's; with the keyboard in no view, the first enabled one in reading order takes it.
Two as near the keyboard are said in debug as the key is pressed: which of
them acts is then not yours to choose.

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

A context menu's entry only shows its shortcut, telling the user the keys of
the command it repeats; pressing them chooses the menu bar's entry, never the
context menu's.

## A button's role

A role says what a button stands for in its window, and gives it a key:

```swift
struct Rename: View {
    @State private var name = ""
    @State private var renamed = false

    var body: some View {
        VStack {
            TextField($name)
                .onSubmitted { renamed = true }
            HStack {
                Button("Cancel") { name = "" }
                    .role(.cancel)
                Button("Rename") { renamed = true }
                    .role(.primary)
            }
        }
    }
}
```

`.normal`, what a button saying no role is, is an ordinary action: the
platform's plain button, with no key of its own - so `.role(main ? .primary :
.normal)` changes what the button stands for in one spelling. `.primary` is
the window's main action: filled in the platform's accent and pressed by
Return. `.cancel` is the way out, pressed by Escape, and is as
the platform's plain button. `.destructive` marks an action that destroys
something: its words are in the platform's color for one - the red its
alerts and menus give such an action. A fill or a color of words the button
is given, by a style or itself, takes the place of its role's, and
`Style<Button>(role:)` styles a role in an application's own look. A
shortcut the button states takes the place of its role's key. Return belongs
to a field being typed into - it ends the words there, and `.onSubmitted`
hears it - so the main action takes Return while no field holds the keyboard
and nothing holding it takes the key first. A focused button presses itself on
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
