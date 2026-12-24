<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PositionDots

A row of dots that says how many there are and which one is current: under a run of cards, over the steps of a short sequence.

```swift
@State var step = 0

VStack {
    PositionDots(count: 4, position: step)
        .currentDotColor(.cornflowerBlue)
    Button("Next") { step = (step + 1) % 4 }
}
.spacing(12)
```

## How many, and which

Both are what it is made of, each a value or a state. Positions count from 0, so the last of four is 3. The dots
show where the user is and hear nothing: a tap on them goes nowhere.

Handed the state a [CarouselView](CarouselView.md) writes, they follow the swipe:

```swift
struct Tour: View {
    private let pages = ["Write", "Share", "Find"]
    @State private var shown = 0

    var body: some View {
        Grid {
            CarouselView(pages) { page in
                ZStack { Text(page).alignment(horizontal: .center, vertical: .center) }
                    .background(.lightGray)
                    .shape(.roundedRectangle(12))
            }
            .layout(.row)
            .position($shown)
            PositionDots(count: pages.count, position: $shown)
                .margin(12)
                .gridRow(1)
        }
        .rows(.fill, .automatic)
    }
}
```

## Marks of your own

Given the items and a closure it shows a mark for each, the current one whole and the others faded:

```swift
@State var shown = 1
let moods: [ImageSource] = [.heart, .star, .home]

VStack {
    PositionDots(moods, position: shown) { mood in
        Image(mood).width(20).height(20)
    }
    .spacing(10)
    Button("Next") { shown = (shown + 1) % moods.count }
}
.spacing(12)
```

## Its look

| Modifier | Unless said |
| --- | --- |
| `.dotColor`, `.currentDotColor` | gray, and nearly the color of words, in both themes |
| `.dotSize` | 7 points |
| `.spacing` | as much as a dot |
| `.dotShape`, a `DotShape` | `.circle`; the other is `.square` |
| `.maximumVisible` | all of them; with a limit, the current one stays among those shown |
| `.hidesForSingleItem` | true: a row of one is not shown |

Each takes a value or a state. It takes no `Style`: a look used twice is a view of yours that returns the dots
dressed. A row that is not there has one item or none. `.hidesForSingleItem(false)` shows the one.

It says nothing to a screen reader of where the user is. Say it on the view the dots belong to:
`.accessibilityValue("Page \(shown + 1) of \(pages.count)")`.

More than a dozen steps are a [ProgressBar](ProgressBar.md), and steps the user may choose a [Picker](Picker.md) of
the kind `.segmented`.

## Its own modifiers

StateUI composes it of other views, so it looks and behaves the same on every platform and has no table of marks. What every view takes is on [View](tiers/View.md) and [VisualElement](tiers/VisualElement.md).

| Modifier | What it does |
| --- | --- |
| `.dotColor` | The color of a dot that is not the current one. |
| `.currentDotColor` | The color of the current dot. |
| `.dotSize` | How big each dot is, in device units - and how far apart the marks stand, until `spacing(_:)` says. |
| `.maximumVisible` | The most dots to draw, however many items there are. |
| `.dotShape` | A dot or a square, for every dot. |
| `.spacing` | How far apart the marks stand, in device units, whatever size the dots are. |
| `.hidesForSingleItem` | Whether the row of a single item is hidden rather than drawn - counted among the items, however few marks `maximumVisible(_:)` lets show. |
