<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# View

What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.

```swift
@State var taps = 0

Text("Tapped \(taps) times")
    .margin(horizontal: 16, vertical: 8)
    .horizontalAlignment(.center)
    .onTapped { taps += 1 }
```

Wears: [VisualElement](VisualElement.md) · [HoverElement](HoverElement.md)

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [CheckBox](../CheckBox.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Line](../Line.md) · [Link](../Link.md) · [Map](../Map.md) · [MotionLayout](../MotionLayout.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [SplitWorkspace](../SplitWorkspace.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Switch](../Switch.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/ViewContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `allowsDrop` | property | `Bool` | native |
| `area` | property | `Area` | structure |
| `onDragEntered` (`dragEntered`) | event |  | native |
| `onDragExited` (`dragExited`) | event |  | native |
| `onDragStarting` (`dragStarting`) | event |  | native |
| `dragText` | property | `String` | native |
| `onDropped` (`textDropped`) | event | `String` | native |
| `droppedFileTypes` | property | `[FileType]` | native |
| `onDragEnded` (`dragEnded`) | event |  | native |
| `onDismissed` (`dismissed`) | event | `(ScreenDirection, Point)` | stateUI |
| `onDropped` (`filesDropped`) | event | `[ChosenFile]` | native |
| `heldChanged` | event | `Bool` | stateUI |
| `layoutFrameChanged` | event | `[Double]` | native |
| `presentationFrameChanged` | event | `[Double]` | native |
| `gridColumn` | property | `Int` | stateUI |
| `gridColumnSpan` | property | `Int` | stateUI |
| `gridRow` | property | `Int` | stateUI |
| `gridRowSpan` | property | `Int` | stateUI |
| `onLongPressed` (`longPressed`) | event |  | native |
| `longPressDuration` | property | `Double` | structure |
| `horizontalAlignment` | property | `Alignment` | native |
| `interaction` | program |  | stateUI |
| `isDraggable` | property | `Bool` | native |
| `margin` | property | `Insets` | native |
| `panTouchCount` | property | `Int` | structure |
| `onPanUpdated` (`panUpdated`) | event | `(GesturePhase, Point, Point, Point)` | native |
| `layoutBody` | property | `LayoutBody` | stateUI |
| `onPinchUpdated` (`pinchUpdated`) | event | `(GesturePhase, Double, Point, Double)` | native |
| `onPointerMoved` (`pointerMoved`) | event | `Point?` | native |
| `onPointerPressed` (`pointerPressed`) | event | `Point?` | native |
| `onPointerReleased` (`pointerReleased`) | event | `Point?` | native |
| `presentationSample` | act | `() -> PresentationSample` | stateUI |
| `onRotationUpdated` (`rotationUpdated`) | event | `(GesturePhase, Double, Double)` | native |
| `swipeDirections` | property | `ScreenDirections` | structure |
| `swipeThreshold` | property | `Double` | structure |
| `onSwiped` (`swiped`) | event | `ScreenDirection` | native |
| `splitLength` | property | `GridLength` | stateUI |
| `tapCount` | property | `Int` | structure |
| `onTapped` (`tapped`) | event |  | native |
| `transition` | property | `Transition` | stateUI |
| `transitionID` | property | `Int` | stateUI |
| `transitionScope` | property | `Int` | stateUI |
| `verticalAlignment` | property | `Alignment` | native |
