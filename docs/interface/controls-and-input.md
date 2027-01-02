# Controls and input

Choose a control by what the user needs to do. Then decide [how it
gets its value](#a-value-or-a-state) and [which changes should trigger
your code](#who-hears-a-change).

| You want | Write |
| --- | --- |
| words | [`Text`](../controls/Text.md) |
| words with a picture | [`Label`](../controls/Label.md) |
| a picture or an icon | [`Image`](../controls/Image.md) |
| an action | [`Button`](../controls/Button.md) |
| several actions behind one button | [`Menu`](../controls/ButtonMenu.md) |
| an address opened | [`Link`](../controls/Link.md) |
| a setting, on or off | [`Toggle`](../controls/Toggle.md) |
| one of several values | [`Picker`](../controls/Picker.md) |
| a number, roughly, between two ends | [`Slider`](../controls/Slider.md) |
| a small number, by steps | [`Stepper`](../controls/Stepper.md) |
| one line typed | [`TextField`](../controls/TextField.md) |
| several lines typed | [`TextEditor`](../controls/TextEditor.md) |
| words to look for | [`SearchField`](../controls/SearchField.md) |
| a day, a time of day | [`DatePicker`](../controls/DatePicker.md), [`TimePicker`](../controls/TimePicker.md) |
| a color | [`ColorPicker`](../controls/ColorPicker.md) |
| work of unknown length, of known length | [`Spinner`](../controls/Spinner.md), [`ProgressBar`](../controls/ProgressBar.md) |
| a place in a short sequence | [`PositionDots`](../controls/PositionDots.md) |
| many rows | [`ItemsView`](../controls/ItemsView.md) |
| cards the hand turns, one in front | [`CarouselView`](../controls/CarouselView.md) |
| a web page, a map | [`WebView`](../controls/WebView.md), [`Map`](../controls/Map.md) |

What many controls can do is on a page of its own too: a
[font](../controls/tiers/FontElement.md), what
[every field has](../controls/tiers/TextInput.md), the
[keyboard's focus](../controls/tiers/FocusElement.md), and what
[every view has](../controls/tiers/View.md).

## How a control is written

What a control cannot be without goes into its initializer: its words, its
value, what pressing it does. Everything else is a modifier after it, and may
be left out:

```swift
struct Profile: View {
    @State private var name = ""
    @State private var visible = true
    @State private var saved = ""

    var body: some View {
        VStack {
            TextField($name)
                .placeholder("Your name")
                .maximumLength(40)
            Toggle("Others can see me", isOn: $visible)
            Button("Save", action: save)
                .isEnabled(!name.isEmpty)
            Text(saved)
        }
        .spacing(12)
        .padding(16)
    }

    private func save() {
        saved = visible ? "\(name), seen by others" : "\(name), hidden"
    }
}
```

- An action of one line goes into the button, `Button("Clear") { name = "" }`.
  A longer one, with modifiers after it, reads better as a function, as `save`
  does: then the modifiers are plainly the button's.
- An action that awaits says what a second press does meanwhile,
  `Button("Load", policy: .ignoreWhileRunning)`. Without a policy it does not
  compile ([when the event comes
  again](concurrency.md#when-the-event-comes-again)).
- A modifier a control cannot honor is not offered on it. When the compiler
  finds no `.padding` on a `Slider`, put the slider in a stack that has one.
- Of two modifiers saying the same thing the later wins.

A look used more than once is a [style](styles-and-drawing.md#style-sheets),
not a row of modifiers copied from control to control.

## A value or a state

Many properties accept either a value or a binding. Here the user can
drag the volume slider or disable it. Each action illustrates one
of the two layers of reactivity.

```swift
struct Volume: View {
    @State private var volume = 0.5
    @State private var muted = false

    var body: some View {
        VStack {
            Slider($volume)
                .isEnabled(!muted)
            Rectangle()
                .fill(.cornflowerBlue)
                .height(8)
                .scaleX($volume)
            Button(muted ? "Unmute" : "Mute") { muted.toggle() }
        }
        .spacing(12)
    }
}
```

| Action | What changes |
| --- | --- |
| Press **Mute** | The stack reads `muted` for the slider's availability and the button's title. Its content runs again to disable the slider and show **Unmute**. |
| Drag the slider while sound is on | The slider writes through `$volume` and the rectangle follows the binding. The stack's content doesn't run again. |

Both controls receive the same binding. Only the slider edits the value.
See [how to choose a reactive path](../concepts/state-and-reactivity.md#selecting-a-reactive-path).

**If a text field seems to forget what you typed, check the `$`.**

| Expression | What happens when you type |
| --- | --- |
| `TextField($name)` | The field writes each edit to `name`. |
| `TextField(name)` | The field reports edits to its event handler. The variable keeps its old value unless your code updates it. |
| `Text($name)` next to the field | The label displays changes to `name` directly. It never writes to `name`. |

`TextEditor`, `SearchField`, `Toggle`, `Slider`, `Stepper`, `DatePicker`,
`TimePicker` and `ColorPicker` also accept a value or a binding. Selection
in a `Picker`, `TabView` or `ItemsView` requires a binding.

The label `into:` means the platform reports a value to your state.
For example, setting `focused = true` yourself won't give a field focus.
Use [`focus()` on its handle](handles.md) for that.

| Written | The state then says |
| --- | --- |
| `.isFocused(into: $focused)` | whether the control has the keyboard |
| `.canGoBack(into: $back)` | whether a web view has a page behind |
| `.sidebarOverlays(into: $over)` | whether the sidebar lies over the page |
| `.samples(\.layoutFrame, into: $frame)` | [where a view ended up](frame-readings.md) |

## Who hears a change

When the user changes a bound control, the binding updates before the
event handler runs. You can already read the new value inside the handler.

```swift
struct Sync: View {
    @State private var enabled = false
    @State private var log = "No user changes yet"

    var body: some View {
        VStack {
            Toggle("Sync", isOn: $enabled)
                .accessibilityIdentifier("sync")
                .onToggled { on in log = on ? "The user turned it on" : "The user turned it off" }
            Button("Turn off from here") { enabled = false }
            Text($log)
        }
        .spacing(8)
    }
}
```

1. Turn **Sync** on. The label reads **The user turned it on**.
2. Press **Turn off from here**. The switch turns off. The label still
   reports the last user action because assigning `false` skips `.onToggled`.

To respond to changes from code too, use
[`.onChanged(enabled)`](composition-and-identity.md#reacting-to-a-changed-value).
It reads `enabled` while building and compares the result with the previous
build. A change that reverses before the next build won't trigger it.
Some events report a result regardless of its source, such as a carousel's
`.onPositionChanged`. Each control's page identifies these events.

| Control | Hears the user by | The handler is given |
| --- | --- | --- |
| `TextField`, `SearchField`, `TextEditor` | `.onTextChanged`, `.onSelectionChanged` | the text, the `TextSelection` |
| `TextField`, `SearchField` | `.onSubmitted` | nothing |
| `Toggle` | `.onToggled` | the `Bool` |
| `Slider`, `Stepper` | `.onValueChanged` | the `Double` |
| `Slider`, `Button`, `Link` | `.onPressed`, `.onReleased` | nothing |
| `DatePicker`, `TimePicker` | `.onDateChanged`, `.onTimeChanged` | a `LocalDate`, a `LocalTime` |
| `ColorPicker` | `.onColorChanged` | the `Color` |
| `Picker`, `TabView`, `ItemsView` | `.onSelectionChanged` | nothing: read the state |
| `ItemsView`, `CarouselView` | `.onItemActivated` | the item's identity |
| `Link` | `.onClicked` | nothing |

A handler may put another value back, and the control follows at once. A value
that is wrong only while it is being typed is better left alone, and said
beside the field ([focus the first invalid
field](../authoring/validated-form.md)).

In a test, act as the user does, `try await window.element("sync").perform(.toggle)`,
and read what the page shows then ([acting](testing.md#acting)).

## Turned off, or out of the way

| You want | Write | The touch |
| --- | --- | --- |
| a control in its place that cannot be used now | `.isEnabled(false)` | stops there and does nothing |
| a decoration that never answers | `.ignoresInput(true)` | goes to what is behind it |
| a layer whose buttons answer and whose empty area does not | `.letsInputThrough(true)` on the layout | goes behind where the layer is empty |
| hide a view and keep its state | `.isVisible(false)` | goes to the view now in that spot |
| remove a view and [end its lifetime](composition-and-identity.md#element-lifetime) | leave it out with an `if` | goes to the view now in that spot |

`.isEnabled(false)` on a layout turns off all that is in it, the bar's actions
and the menu entries declared there included
([EnabledElement](../controls/tiers/EnabledElement.md)). On Android write
`.ignoresInput(true)` on a layout, a `ZStack` around the decoration: a shape or a
text alone does not pass the touch on. A page that seems dead
under a message is a layer with neither `.ignoresInput` nor `.letsInputThrough`
([LayoutElement](../controls/tiers/LayoutElement.md#over-a-page)).

## A picker or tabs

A picker of the kind `.tabBar` looks like the bar of a tabbed view and means
something else:

| | `Picker` of `.kind(.tabBar)` | `TabView` |
| --- | --- | --- |
| Selects | a value of yours | one of its pages |
| Shows pages | none: the page around it reads the state | one for each tab, each kept as it was left |
| Holds navigation | none | a stack and a path in each tab |
| Goes | in any layout, at any size | as a page, or as the whole window |

Filter or switch what one page shows with a [picker](../controls/Picker.md).
Give the parts of an application a [`TabView`](../controls/TabView.md).
