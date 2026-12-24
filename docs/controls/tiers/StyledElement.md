<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# StyledElement

The keyed style an element wears from the application's style sheet: a view's, a bar item's.

```swift
@State var saved = false

Button("Save") { saved = true }
    .style(.platform)
```

## A look with a name

A look used more than once is a style in the application's sheet. `Style<Button>()` dresses every button by itself;
one with a key dresses those that ask for it by `.style(_:)`:

```swift
extension StyleKey where Target == Button {
    static let quiet = StyleKey("Quiet")
}

@MainActor
enum Styles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Button>()
                .shape(.roundedRectangle(8))
            Style<Button>(.quiet)
                .background(.transparent)
                .textColor(.text.opacity(0.6))
                .controlState(.pressed) { $0.opacity(0.5) }
        }
    }
}

struct Offer: View {
    @State private var answer = ""

    var body: some View {
        HStack {
            Button("Accept") { answer = "accepted" }
            Button("Not now") { answer = "refused" }
                .style(.quiet)
        }
        .spacing(8)
    }
}
```

The sheet does nothing until the application installs it, `application.styles = Styles.sheet` ([style
sheets](../../interface/styles-and-drawing.md#style-sheets)). That line is what is missing when a style is not seen.

## What wins

| Written | Wins over |
| --- | --- |
| on the control's [state](../../interface/styles-and-drawing.md#control-states), while it is in it | everything below |
| on the control | every style |
| in the style it asks for by key | the styles of its role and its type, which it then does not wear at all |
| in `Style<Button>(role: .destructive)`, for a button of that role | the style of its type |
| in `Style<Button>()` | the platform's look |

So a keyed style that should keep the type's look says what it shares, or `.basedOn(_:)` another key.
`.style(.platform)` is the platform's own look with nothing of the sheet, and `.style(nil)` the type's style again.

A key is typed by its control: `.style(.quiet)` on a `Toggle` does not compile. A view of yours made of others has
no style; give it a parameter.

## Its members

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/StyledElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `style` | `.style(_:)` | `Name` | The keyed style the element wears, by its key. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
