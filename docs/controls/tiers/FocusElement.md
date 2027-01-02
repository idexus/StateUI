<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# FocusElement

An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.

```swift
@State var editing = false

TextField("Name")
    .isFocused(into: $editing)
```

## Who holds the keyboard

The keyboard is on one element of a window at a time. Read it into a state with `.isFocused(into:)`, and move it
through the element's [handle](../../interface/handles.md):

```swift
struct Rename: View {
    @State private var title = "Untitled"
    @State private var field = Control<TextField>()
    @State private var editing = false

    var body: some View {
        VStack {
            TextField($title)
                .control(field)
                .isFocused(into: $editing)
            Button("Rename", policy: .ignoreWhileRunning) { _ = try await field.focus() }
                .isEnabled(!editing)
            Button("Done", policy: .ignoreWhileRunning) { try await field.unfocus() }
                .isEnabled(editing)
        }
        .spacing(8)
    }
}
```

`into:` says which way the value goes: the platform writes the state. Writing `editing = true` yourself moves
nothing, and the next report replaces it.

`focus()` answers `true` when the element took the keyboard and `false` when it refused, as a disabled one does.
Called before the view is shown, or through a handle pinned on nothing, it throws `StateUIError.controlOnNoView`.
[Focus the first invalid field](../../authoring/validated-form.md) uses it in a form, with its test.

## Putting the keyboard away

Where you do not know which field has it, ask the window. It answers `true` when something let the keyboard go:

```swift
struct Form: View {
    @Environment(\.window) private var window
    @State private var name = ""
    @State private var notes = ""

    var body: some View {
        VStack {
            TextField($name).placeholder("Name")
            TextEditor($notes).height(120)
            Button("Close the keyboard", policy: .ignoreWhileRunning, action: closeKeyboard)
        }
        .spacing(8)
    }

    private func closeKeyboard() async throws {
        try await window.hideOnScreenKeyboard()
    }
}
```

## Its look, and the panel around it

`.controlState(.focused) { $0.stroke(.accent) }` says how a control looks while it has the keyboard, on the control
or in its style. A layout tells whether the keyboard is anywhere in it, `.onFocusWithinChanged { inside in … }`:
which of two panels is in use ([LayoutElement](LayoutElement.md)).

## Where platforms differ

- On iPhone, iPad and Android, text fields accept focus. Calling `focus()` on a `Button`, `Toggle`,
  `Slider` or `Picker` returns `false`.
- Only GNOME supports `focus()` on a `ScrollView`. On iPhone and iPad an `ItemsView` itself refuses focus.
  On iPad the user can still move between [rows in a single-selection list](../ItemsView.md#where-platforms-differ)
  with the arrow keys and open one with Return.
- Windows brings the window forward with the focus. A Mac, an iPad and GNOME leave it where it is, its field ready
  for when the user turns to it.

## Its members

Worn by: [Button](../Button.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [ItemsView](../ItemsView.md) · [Picker](../Picker.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Slider](../Slider.md) · [SplitDivider](../SplitDivider.md) · [Stepper](../Stepper.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [ToolbarSearchField](../ToolbarSearchField.md) · [WebView](../WebView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/FocusElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `focus` | `handle.focus()` | `() -> Bool` | Gives the element the keyboard focus in its own window, answering whether it took it; whether a window standing behind comes to the front with it is the platform's. |
| `isFocusedChanged` | `.isFocused(into:)` | `Bool` | The platform moved the focus onto the element, or off it. |
| `unfocus` | `handle.unfocus()` | `() -> Void` | Takes the keyboard focus off the element. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
