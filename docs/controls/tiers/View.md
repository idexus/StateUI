<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# View

What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.

```swift
@State var taps = 0

Text("Tapped \(taps) times")
    .margin(horizontal: 16, vertical: 8)
    .alignment(horizontal: .center)
    .onTapped { taps += 1 }
```

## Find it here

| You want | Write |
| --- | --- |
| the view at the end, in the middle, filling its room | [`.alignment`](#its-place) |
| room around it | [`.margin`](#its-place) |
| a cell of a grid, a part of a `ZStack`, a panel's length | [`.gridRow`, `.area`, `.splitLength`](#its-place) |
| to hear a tap, a long press, a swipe | [`.onTapped`](#the-users-hand) and the rest |
| the hand to move it | [`.interaction`](#the-users-hand) |
| to drag it onto another, to take a file | [`.dragText`, `.onDropped`](#drag-and-drop) |
| its commands on the other mouse button | [`.contextMenu`](../ContextMenu.md) |
| it to come and go with a movement | [`.transition`](#coming-and-going) |
| how large it came out | [`.samples(\.layoutFrame)`](#where-it-came-out) |
| its size, its opacity, words for a screen reader | [VisualElement](VisualElement.md) |

## Its place

`.alignment` says how a view uses the room its layout gives it: `.fill`, unless said, or at one side with only the
size it asks for. `.margin` keeps its neighbors away:

```swift
VStack {
    Text("Fills the width").background(.lightGray)
    Text("As wide as its words")
        .background(.lightGray)
        .alignment(horizontal: .end)
        .margin(horizontal: 0, vertical: 12)
}
.width(240)
```

Horizontal sides are `.start`, `.center` and `.end`, which follow the writing direction; vertical ones `.top`,
`.center`, `.bottom` and, in a row, `.firstBaseline`, which rests words of different sizes on one line. A view with
a `.width` keeps it in a room that would fill it. Words inside a wider element are `.textAlignment`'s
([TextAlignmentElement](TextAlignmentElement.md)).

Some places belong to the layout around the view, and say nothing in any other:

| In a | A child says |
| --- | --- |
| [Grid](../Grid.md) | `.gridRow(1)`, `.gridColumn(0)`, `.gridRowSpan(2)`, `.gridColumnSpan(2)`, counted from 0 |
| [ZStack](../ZStack.md) | `.area(.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)))`, or `.absolute` in points |
| [SplitView](../SplitView.md) | `.splitLength(.fixed(240))`, `.proportional(2)` or `.automatic` |

Two children of a grid that name no cell are both in its first, one over the other: that is what a missing
`.gridRow` looks like.

## The user's hand

Any view hears a gesture. One that hears a tap is a button to a screen reader, so it needs words of its own:

```swift
struct Photo: View {
    @State private var liked = false
    @State private var zoomed = false

    var body: some View {
        VStack {
            Image("photo.jpg")
                .height(zoomed ? 240 : 120)
                .onTapped { zoomed.toggle() }
                .onLongPressed { liked = true }
                .accessibilityLabel(zoomed ? "Photo, large" : "Photo")
            Text(liked ? "Liked" : "Hold the photo to like it")
        }
        .spacing(8)
    }
}
```

| Hears | Handler |
| --- | --- |
| a tap, or several in a row | `.onTapped`, `.onTapped(count: 2)` |
| a press held still | `.onLongPressed` |
| a quick stroke | `.onSwiped(directions: [.left, .right])` |
| a drag, two fingers spread or turned | `.onPanUpdated`, `.onPinchUpdated`, `.onRotationUpdated` |
| a mouse or a pen | `.onPointerEntered`, `.onPointerExited`, `.onPointerMoved`, `.onPointerPressed`, `.onPointerReleased` |

One view hears taps of one count: with two written the last one counts, and the log says so. A command is better a
[Button](../Button.md), which has a look, a key and a focus of its own.

To have the hand move the view, write no handler: `.interaction(.value($x, gesture: .translation(.horizontal)))`
gives it a state, and `.interaction(.drag(.vertical))` the view itself. [Gestures, drag and
drop](../../interface/gestures.md) has each of them.

## Drag and drop

A view with a `.dragText` can be dragged to another view, and to another application but on Android, where a drag
stays in its window. One with `.onDropped` takes words, or files:

```swift
struct Board: View {
    @State private var done: [String] = []
    @State private var over = false

    var body: some View {
        HStack {
            Text("Buy milk").padding(12).dragText("Buy milk")
            VStack {
                Text("Done")
                ForEach(0..<done.count) { Text(done[$0]) }
            }
            .padding(12)
            .background(over ? .gold : .lightGray)
            .onDragEntered { over = true }
            .onDragExited { over = false }
            .onDropped { text in
                over = false
                done.append(text)
            }
        }
        .spacing(12)
    }
}
```

A drop is no exit, so the highlight goes in `.onDropped` too. Files are `.onDropped(files:)`, and a value of yours
moved within the application is `.dragValue` ([drag and drop](../../interface/gestures.md#drag-and-drop)).

## Coming and going

A view an `if` adds fades in, and one it takes away is gone at once. `.transition` says otherwise:

```swift
struct Details: View {
    @State private var shown = false

    var body: some View {
        VStack {
            Button(shown ? "Less" : "More") { shown.toggle() }
            if shown {
                Text("The rest of the story")
                    .transition(.symmetric(.opacity.combined(with: .translation(y: 12))))
            }
        }
        .spacing(8)
    }
}
```

`.transitionID(_:)` draws a view that leaves and one that comes as one: a thumbnail growing into a picture ([a
shared presentation](../../concepts/motion-and-channels.md#a-shared-presentation)). A view that should keep its
state while unseen is hidden by `.isVisible(false)` instead.

## Where it came out

A size is known once the layout has given it. Read it into a state of your own:

```swift
struct Columns: View {
    @State private var frame = Rect.zero

    var body: some View {
        VStack {
            Text(frame.width > 500 ? "Two columns" : "One column")
        }
        .samples(\.layoutFrame, into: $frame)
    }
}
```

[Frame readings](../../interface/frame-readings.md) has the other rectangles, and content built from its own size.
What it says of the page it is on - a title, a bar, a sheet - is on [Page](../Page.md).

## Where platforms differ

- Android and Windows keep the system's own time of a long press, whatever `minimum:` says, and Windows hears one of
  a finger or a pen, not of a mouse button.
- On Android a slider, a stepper, a scroller, a list and a canvas take their own presses and tell of no long press.
- A web view on Windows and a browser's picker keep the hand to themselves.

## Its members

Wears: [VisualElement](VisualElement.md) · [HoverElement](HoverElement.md)

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/ViewContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `allowsDrop` | `.onDropped(_:)` `.onDropped(policy:_:)` | `Bool` | Whether the view accepts what is dropped on it. |
| `area` | `.area(_:)` | `Area`: `.absolute(_:)`, `.proportional(_:)` | The part of the enclosing ZStack's room the view stands in. |
| `dragEntered` | `.onDragEntered` |  | A drag came over the view, not yet let go. |
| `dragExited` | `.onDragExited` |  | A drag left the view without being let go. |
| `dragStarting` | `.onDragStarting` |  | A drag of the view is starting. |
| `dragText` | `.dragText(_:)` | `String` | The text a drag of the view carries, where it carries no local value. |
| `textDropped` | `.onDropped` | `String` | Something was dropped on the view, with the text it carried. |
| `droppedFileTypes` | `.onDropped(files:_:)` | `[FileType]` | The kinds of file the view takes when the user drops files on it from the system - any file where it lists none; it takes no files where it says nothing. |
| `dragEnded` | `.onDragEnded` |  | A drag that started on the view ended, wherever it ended. |
| `dismissed` | `.onDismissed` | `(ScreenDirection, Point)` | The user threw the view away and it has left the room that holds it: the way it went, and how fast the hand let it go, in points a second. |
| `filesDropped` | `.onDropped` | `[ChosenFile]` | Files the user dropped on the view, those of the kinds it takes. |
| `heldChanged` |  | `Bool` | The hand took the view by its own drag - `true` - or let it go: lifted, taken away, thrown, or the drag gone from the view - `false`. What `ControlState.dragging` follows. |
| `gridColumn` | `.gridColumn(_:)` `.gridColumn(byWidth:)` | `Thresholds<Int>` | Which column of a Grid the view sits in. |
| `gridColumnSpan` | `.gridColumnSpan(_:)` `.gridColumnSpan(byWidth:)` | `Thresholds<Int>` | How many columns of a Grid the view spans. |
| `gridRow` | `.gridRow(_:)` `.gridRow(byWidth:)` | `Thresholds<Int>` | Which row of a Grid the view sits in. |
| `gridRowSpan` | `.gridRowSpan(_:)` `.gridRowSpan(byWidth:)` | `Thresholds<Int>` | How many rows of a Grid the view spans. |
| `longPressed` | `.onLongPressed` |  | A long press: the user held the view down - pressed and kept still - as long as the view waits for one. |
| `longPressDuration` | `.onLongPressed(minimum:_:)` | `Double` | How long a press stands still before it is a long press, in milliseconds; unwritten, the platform's own. |
| `horizontalAlignment` | `.alignment(horizontal:)` `.alignment(horizontal:vertical:)` | `HorizontalAlignment`: `.center`, `.end`, `.fill`, `.start` | How the view uses the width its layout offers. |
| `interaction` | `.interaction(_:)` |  | What the user's hand moves on the view, and how: numbers of states the host holds under the hand, moves and lets go by. |
| `isDraggable` | `.isDraggable(_:)` | `Bool` | Whether a drag of the view's text or local value can begin - true unless said. |
| `localDragScope` | `.dragValue(_:in:)` | `Int` | The number of the local area this view offers a private drag value to. |
| `margin` | `.margin(_:)` | `Insets` | The space kept outside the view, between it and its neighbors. |
| `panTouchCount` | `.onPanUpdated(touchCount:_:)` | `Int` | How many pointers a pan must have. |
| `panUpdated` | `.onPanUpdated` | `(GesturePhase, Point, Point, Point)` | The view is being dragged: the phase, how far across and down since the pan began, how fast, a second, and where the press is now, in the view's own points. |
| `layoutBody` | `.layoutBody(_:)` | `LayoutBody` | How the view comes onto the place its layout gives it; where it says none, as the layout says for every child (`LayoutElementContract.layoutBodies`). |
| `layoutFrame` | read as `\.layoutFrame` | `[Double]` | Where the view's layout puts it, read by its key, `\.layoutFrame`: its destination, whether or not it has come there. Eight numbers - x, y, width, height, the window's x and y, and the safe area's x and y - of which the key takes its space's. |
| `pinchUpdated` | `.onPinchUpdated` | `(GesturePhase, Double, Point, Double)` | Two fingers moved apart or together: the phase, the scale since the pinch began, the pinch's center as a fraction of the view, and how fast the scale changes, a second. |
| `pointerMoved` | `.onPointerMoved` | `Point?` | A pointer moved over the view, where the platform says where. |
| `pointerPressed` | `.onPointerPressed` | `Point?` | A pointer button went down over the view, where the platform says where. |
| `pointerReleased` | `.onPointerReleased` | `Point?` | A pointer button came up over the view, where the platform says where. |
| `presentationFrame` | read as `\.presentationFrame` | `[Double]` | The rectangle around what is drawn of the view, read by its key, `\.presentationFrame`: on its way to its place, and under its own transform. The same eight numbers. |
| `presentationSample` | `handle.presentationSample()` | `() -> PresentationSample` | How the view stands on the page now: its layout's rectangle, the drawn one, and how it is drawn. |
| `rotationUpdated` | `.onRotationUpdated` | `(GesturePhase, Double, Double)` | Two fingers turned: the phase, how far since they began, in degrees clockwise, and how fast, in degrees a second. |
| `swipeDirections` | `.onSwiped(directions:threshold:_:)` | `ScreenDirections` | Which ways a swipe on the view is listened for. |
| `swipeThreshold` | `.onSwiped(directions:threshold:_:)` | `Double` | How far a swipe must travel to count, in device units. |
| `swiped` | `.onSwiped` | `ScreenDirection`: `.down`, `.left`, `.right`, `.up` | The view was swiped, the one dominant direction it went. |
| `splitLength` | `.splitLength(_:)` | `GridLength`: `.automatic`, `.fixed(_:)`, `.proportional(_:)` | The room this child asks of its split view along the split's axis; one share when absent. |
| `takesOneTapPerRun` |  | `Bool` | A quick run of taps on the view is one tap, its first: the rest of the run is no tap - an item a layout opens, opened once by a double-click. |
| `tapCount` | `.onTapped(count:_:)` | `Int` | How many taps in a row a tap on the view takes. |
| `tapped` | `.onTapped` |  | The view was tapped. |
| `transition` | `.transition(_:)` | `Transition` | How the view comes and goes as the tree gains and drops it: the effect its entry comes from and the one its exit goes to. |
| `transitionID` | `.transitionID(_:)` | `Int` | What the view's presentation is shared by on its page: the number its `transitionID(_:)` crosses as. A view leaving and a view entering of one such number, in one scope, are drawn as one. |
| `transitionScope` | `.transitionScope(_:)` | `Int` | Where the view's transition id meets another: the number its `transitionScope(_:)` crosses as; none, its whole page. |
| `verticalAlignment` | `.alignment(vertical:)` `.alignment(horizontal:vertical:)` | `VerticalAlignment`: `.bottom`, `.center`, `.fill`, `.firstBaseline`, `.top` | How the view uses the height its layout offers. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
