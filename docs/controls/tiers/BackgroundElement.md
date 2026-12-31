<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# BackgroundElement

What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.

```swift
Text("On a colored ground")
    .padding(12)
    .background(.cornflowerBlue)
```

## What it stands on

A background is a color, a gradient, a blur of what lies behind, or the platform's glass, cut to the element's
[shape](BorderElement.md):

```swift
VStack {
    Text("Saved")
        .padding(12)
        .background(Color(light: .gold, dark: .indigo))
    VStack { Text("Over a photo") }
        .padding(12)
        .background(.blur(.thin))
        .shape(.roundedRectangle(12))
    VStack { Text("Morning") }
        .padding(12)
        .background(.linearGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)]))
        .shape(.capsule)
}
.spacing(8)
```

Give a color a dark half, or take one that follows the theme, `.accent`. From a state, `.background($color)`, it
animates to each new color; a state of a `Material` changes at once. `.background(.transparent)` takes away the
ground a style or the platform gave.

The page's own ground, behind the bars and beside a narrow content, is `.pageBackground` ([Page](../Page.md)); a
window's is `window.background`. A region that is only its material is a [Surface](../Surface.md).

## Where platforms differ

- Put a gradient, a blur or glass on a layout, as above. On a text or a control most platforms show one plain color
  of it.
- On Windows a layout uses in-app acrylic for a blur. Glass uses its fallback blur thickness.
  When Windows cannot draw acrylic, the panel uses the material's fallback color.
- Android and GNOME show the theme's color at the blur's opacity. The Web draws a blur for glass.
- On Windows an [Image](../Image.md) and a shape have no ground around them, and on every platform but the Web the
  items of a page's bar keep the platform's.

## Its members

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [SidebarView](../SidebarView.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [TabView](../TabView.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md) · [WebView](../WebView.md) · [Window](../Window.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BackgroundElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `background` | `.background(_:)` `.pageBackground(_:)` | `Material` | What it is painted on: a color, a gradient, or a blur or glass what is behind shows through. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
