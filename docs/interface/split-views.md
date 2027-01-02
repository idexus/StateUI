# Panels

Use [`SplitView`](../controls/SplitView.md) when the user should be able
to drag a divider between panels. Nest one split inside another for an
editor with a file list to its left and output below.

| You want | Write |
| --- | --- |
| panels whose sizes the user sets | [`SplitView`](../controls/SplitView.md), one in another for rows of columns |
| a list of places beside the page they open, over it on a phone | [`SidebarView`](../controls/SidebarView.md) |
| two columns of sizes you set | a [`Grid`](../controls/Grid.md), `.columns(.fixed(240), .fill)` |
| a strip along an edge that the content scrolls under | [`.safeAreaInset(edge: .start)`](layout.md#insets-and-scroll-edges) |
| a window for each document | [a window for a value](application-and-sessions.md#a-window-for-a-value) |
| panels of tabs the user docks where they like | your own view of these parts: [Studio](../../apps/Studio) is one |

## A window of panels

Give each split its own `SplitViewLayout` and each panel a stable `.id`.
Here `columns` tracks the file list and workspace. Inside the workspace,
`rows` tracks the editor and output.

```swift
import StateUI

extension SceneKey where Value == SplitViewLayout {
    static var workbenchColumns: Self { Self("workbenchColumns") }
    static var workbenchRows: Self { Self("workbenchRows") }
}

struct Workbench: View {
    @State(sceneKey: .workbenchColumns) private var columns = SplitViewLayout()
    @State(sceneKey: .workbenchRows) private var rows = SplitViewLayout()
    @State private var open = "Notes"
    @State private var notes = "# Notes"
    @State private var plan = "# Trip plan"

    private var draft: Binding<String> { open == "Notes" ? $notes : $plan }

    var body: some View {
        SplitView(.horizontal, layout: $columns) {
            VStack {
                ForEach(["Notes", "Plan"]) { file in
                    Button(file) { open = file }
                }
            }
            .spacing(4)
            .padding(8)
            .minimumWidth(120)
            .id("files")

            SplitView(.vertical, layout: $rows) {
                TextEditor(draft)
                    .minimumHeight(80)
                    .splitLength(.proportional(3))
                    .id("editor")
                ScrollView { Text("\(open): \(draft.wrappedValue.count) characters") }
                    .minimumHeight(40)
                    .id("output")
            }
            .minimumWidth(240)
            .splitLength(.proportional(3))
            .id("work")
        }
        .dividerLook(.capsule)
    }
}
```

Edit **Notes**, switch to **Plan**, then return to **Notes**. Each draft
keeps its text for the lifetime of the view. Drag either divider to change
the sizes of its two neighbors. When the window is too small to fit their
minimum sizes the split scrolls.

The two `sceneKey:` declarations let windows in the same scene share
panel sizes and restore them at the next launch. For independent sizes
in each window, use plain `@State` in its view as below.

## A panel with its own bar

Use `.toolbar` for actions on the page's bar. Place a
[`Toolbar`](../controls/Toolbar.md) inside a panel for actions that belong
to that panel.

```swift
import StateUI

struct ReviewDesk: View {
    @State private var sizes = SplitViewLayout()
    @State private var draft = "First draft"
    @State private var saved = ""
    @State private var locked = false

    var body: some View {
        SplitView(.horizontal, layout: $sizes) {
            Grid {
                Toolbar {
                    Button("Save") { saved = draft }
                    Toggle("Lock", isOn: $locked)
                }
                TextEditor($draft).isReadOnly(locked).gridRow(1)
            }
            .rows(.automatic, .fill)
            .splitLength(.proportional(2))
            .id("editor")

            ScrollView { Text(saved) }.id("preview")
        }
        .toolbar {
            Button("Reset sizes") { sizes = SplitViewLayout() }
        }
    }
}
```

*Save* copies the draft into the preview, *Lock* makes the editor read-only,
and *Reset sizes*, on the page's own bar, gives the editor its two shares back.

## The panel the user works in

`.onFocusWithinChanged` reports focus entering or leaving a panel.
Moving between two fields inside the panel doesn't change that state.
Remember the last panel that gained focus so a toolbar action can use it.

```swift
struct TwoNotes: View {
    @State private var left = "Left note"
    @State private var right = "Right note"
    @State private var active = 0

    var body: some View {
        SplitView(.horizontal) {
            note($left, 0).id("left")
            note($right, 1).id("right")
        }
        .toolbar {
            Button("Clear") {
                if active == 0 { left = "" } else { right = "" }
            }
        }
    }

    private func note(_ text: Binding<String>, _ index: Int) -> some View {
        Grid {
            Text(active == index ? "Active" : " ").font(.caption)
            TextEditor(text).gridRow(1)
        }
        .rows(.automatic, .fill)
        .onFocusWithinChanged { inside in
            if inside { active = index }
        }
    }
}
```

Dragging a divider leaves the keyboard where it was.

## In a narrow window

Below 600 points, stack the panels vertically. Hide the preview while
the on-screen keyboard is visible in that narrow layout. Both axes keep
their sizes in the same `SplitViewLayout`.

```swift
struct EditorAndPreview: View {
    @Environment(\.window) private var window
    @State private var sizes = SplitViewLayout()
    @State private var narrow = false
    @State private var draft = "# Title"

    var body: some View {
        SplitView(narrow ? .vertical : .horizontal, layout: $sizes) {
            TextEditor($draft).id("editor")
            if !(narrow && window.isOnScreenKeyboardVisible) {
                ScrollView { Text(draft) }.id("preview")
            }
        }
        .samples(\.layoutFrame.width) { width in
            let next = width < 600
            if narrow != next { narrow = next }
        }
    }
}
```

The editor is the same view throughout, so its caret and the keyboard stay
([As the room changes](layout.md#as-the-room-changes)).

## A document that changes panels

Give the editor one `.id` in both places, and reserve it on the split that
holds them, `.identityScope(keeping: ["draft"])`. It then moves with its
caret, its selection and its state. For tabs, reserve the ID of every open one:
[Identity across layouts](composition-and-identity.md#identity-across-layouts).

A panel that takes another's place may take its size too. The sizes are a
value, so that is an assignment:

```swift
func handOver(_ sizes: inout SplitViewLayout, from old: Int, to new: Int) {
    guard old != new else { return }
    let size = sizes[panel: .number(old), along: .horizontal]
    sizes[panel: .number(new), along: .horizontal] = size
    sizes[panel: .number(old), along: .horizontal] = nil
}
```

## Sizes from code

`sizes[panel: key, along: axis]` is one panel's size on one axis, a
`SplitPanelAdjustment`, or `nil` while it has the length you declared.

| `SplitPanelKey` | Names the panel |
| --- | --- |
| `.text("files")` | with `.id("files")`, or an enum case whose raw value is that text |
| `.number(7)` | with `.id(7)`, or a case whose raw value is that number |
| `.position(0)` | with no such `.id`, by its place from 0: another panel's as soon as one is put before it |

Give each panel a key of its own. The text `"files"` and an enum case whose raw
value is `"files"` are one key: the split says so, and remembers both panels by
their places.

A `SplitPanelAdjustment(declared:value:)` pairs the panel's own `.splitLength`
with the one to show, and is `nil` where the panel cannot take it:

| `declared:` | `value:` may be |
| --- | --- |
| `.fill`, `.proportional(2)` | another `.proportional`. A share of 0 shrinks the panel to its minimum width in a row or minimum height in a column, otherwise to zero. |
| `.automatic` | `.fixed` points, or a `.proportional` share |
| `.fixed(200)` | nothing: a fixed panel stays as it is |

A panel with a least size is hidden by an `if` around it, as in *In a narrow
window*.

`sizes[slackAlong: .horizontal] = 1` leaves one share free after the last
panel, until the user next moves a divider. `sizes = SplitViewLayout()` clears
both axes. Kept under a `sceneKey:` or a `persistentKey:` the value is text,
and text that is no layout gives the declared lengths.

## When a panel does not do what you meant

| You see | Because | Write |
| --- | --- | --- |
| a divider that does not move | a neighbor is `.fixed`, or both are at a bound | a share or `.automatic`, with `.minimumWidth` and `.maximumWidth` |
| sizes that go to the wrong panel when one is added | panels without an `.id` are known by their place | an `.id` on each |
| a size set in code that does not show | `declared:` is not the panel's `.splitLength` | the same length in both |
| a split one line tall | in a `VStack` it is as tall as its panels' content | a `.height`, a `.fill` row of a `Grid`, or the page itself |
| a split that scrolls sideways | the least sizes need more than the window has | smaller ones, or on a desktop a least width, [`window.minimumWidth`](../controls/Window.md#the-window-a-view-is-in) |
| the platform's line where you drew nothing | an empty `.divider { }` is no drawing | a clear `Surface()` in it |

A [test window](testing.md) does not divide a split's room, so test what is
yours: the value. After an action that folds *files*,
`sizes[panel: .text("files"), along: .horizontal]?.value` is
`.proportional(0)`. The Gallery's *Layout, SplitView* and *Layout, Moving an
editor* show the rest under the hand.
