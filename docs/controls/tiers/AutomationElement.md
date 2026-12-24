<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# AutomationElement

What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.

```swift
@State var saved = false

Button("Save") { saved = true }
    .accessibilityIdentifier("editor.save")
```

## A name for a test

`.accessibilityIdentifier(_:)` is the name a test finds the element by. It is never shown and never read aloud, so
it stays the same when the words are changed or translated:

```swift
struct Counter: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Text("\(count)").accessibilityIdentifier("counter.value")
            Button("Add one") { count += 1 }
                .accessibilityIdentifier("counter.add")
        }
        .spacing(8)
    }
}
```

A test then writes `window.element("counter.add")` ([finding a view](../../interface/testing.md#finding-a-view)).
A name belongs to one element of a window: a test that finds two fails and names it. In a list give each row its
own, `"mail.\(message.id)"`.

It is not `.id`, which says which view goes on when the views around it change
([identity](../../interface/composition-and-identity.md#identity-which-view-goes-on)), nor `.accessibilityLabel`,
which a screen reader reads.

## Where platforms differ

A test window finds every name. A tool that drives the running application from outside does not:

- GNOME tells such a tool no identifier.
- An entry of an Android menu or bar and an item of a Mac's toolbar hold none: find them by their words.

## Its members

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [MenuItem](../MenuItem.md) · [MenuPicker](../MenuPicker.md) · [MenuToggle](../MenuToggle.md) · [NavigationStack](../NavigationStack.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [SidebarView](../SidebarView.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [TabView](../TabView.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarSearchField](../ToolbarSearchField.md) · [ToolbarToggle](../ToolbarToggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/AutomationElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `accessibilityIdentifier` | `.accessibilityIdentifier(_:)` | `String` | A stable name automation finds the element by. Nothing shows it and no screen reader says it. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
