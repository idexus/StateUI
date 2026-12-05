<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# VisualElement

What every drawn element has: its size and its bounds, how it is shown and turned, whether it answers input, the control states it enters, and what a screen reader says about it. The keyboard's focus is a control's that wears `FocusElementContract`.

```swift
@State var busy = false

Button("Send")
    .isEnabled(!busy)
    .opacity(busy ? 0.5 : 1)
    .width(120)
    .accessibilityHint("Sends the message")
```

Wears: [AutomationElement](AutomationElement.md) · [EnabledElement](EnabledElement.md) · [BackgroundElement](BackgroundElement.md) · [StyledElement](StyledElement.md) · [LanguageElement](LanguageElement.md)

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [CheckBox](../CheckBox.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Line](../Line.md) · [Link](../Link.md) · [Map](../Map.md) · [MotionLayout](../MotionLayout.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [SplitWorkspace](../SplitWorkspace.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Switch](../Switch.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/VisualElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `accessibilityActionPerformed` | event | `String` | native |
| `accessibilityActions` | property | `[String]` | structure |
| `onAccessibilityAdjusted` (`accessibilityAdjusted`) | event | `AccessibilityAdjustment` | native |
| `accessibilityHeading` | property | `AccessibilityHeadingLevel` | native |
| `accessibilityHint` | property | `String` | native |
| `accessibilityLabel` | property | `String` | native |
| `accessibilityPresence` | property | `AccessibilityPresence` | native |
| `accessibilityRole` | property | `AccessibilityRole` | native |
| `accessibilityValue` | property | `String` | native |
| `layoutFrame` | property | `Rect` | structure |
| `presentationFrame` | property | `Rect` | structure |
| `height` | property | `Double` | native |
| `ignoresInput` | property | `Bool` | native |
| `isVisible` | property | `Bool` | native |
| `layoutDirection` | property | `LayoutDirection` | native |
| `maximumHeight` | property | `Double` | native |
| `maximumWidth` | property | `Double` | native |
| `minimumHeight` | property | `Double` | native |
| `minimumWidth` | property | `Double` | native |
| `opacity` | property | `Double` | native |
| `pivotX` | property | `Double` | native |
| `pivotY` | property | `Double` | native |
| `rotation` | property | `Double` | native |
| `rotationX` | property | `Double` | native |
| `rotationY` | property | `Double` | native |
| `scale` | property | `Double` | native |
| `scaleX` | property | `Double` | native |
| `scaleY` | property | `Double` | native |
| `tooltip` | property | `String` | native |
| `translationX` | property | `Double` | native |
| `translationY` | property | `Double` | native |
| `width` | property | `Double` | native |
| `zIndex` | property | `Int` | native |
