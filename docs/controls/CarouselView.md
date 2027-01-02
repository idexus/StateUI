<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# CarouselView

Cards the hand turns, with one in front: a wheel, a fan, a row or a deck.

```swift
struct Albums: View {
    private let albums = ["Blue", "Horses", "Kind of Blue", "Pet Sounds"]
    @State private var shown = 0
    @State private var opened = "Tap the card in front"

    var body: some View {
        Grid {
            CarouselView(albums) { album in
                ZStack { Text(album).alignment(horizontal: .center, vertical: .center) }
                    .background(.gold)
                    .shape(.roundedRectangle(14))
            }
            .layout(.fan)
            .position($shown)
            .onItemActivated { album in opened = album }

            Text("\(opened), card \(shown + 1) of \(albums.count)")
                .alignment(horizontal: .center)
                .gridRow(1)
        }
        .rows(.fill, .automatic)
    }
}
```

## The cards

Each item makes one card, and is known by itself. Where two items may be equal, or an item is not `Hashable`, name
what tells them apart: `CarouselView(chapters, id: \.number) { … }`.

Give the carousel a room that ends: a `.fill` row of a [Grid](Grid.md), as above, or a `.height`. The cards are
fitted to it, each at most half its width. `.itemSize(width: 200, height: 280)` says their proportions, 176 by 248
unless said.

## The shapes

| `.layout(_:)`, a `CarouselLayout` | The cards |
| --- | --- |
| `.wheel`, unless said | the one in front faces the user, the rest turn away behind it |
| `.fan` | a hand of cards, the middle one tallest |
| `.row` | side by side, the middle one largest: a strip to run along |
| `.deck` | a pile, swiped a card at a time, each tucked under the next |

Another shape in a state, `.layout(fanned ? .fan : .row)`, moves the same cards to their new places.

## Which one is in front

`.position($shown)` holds the place of the card in front, counted from 0. A swipe writes it, and writing it moves
the run there. It stops at the first card and the last. Leave it out where nothing else needs to know.

| Handler | Runs | Is given |
| --- | --- | --- |
| `.onPositionChanged` | when another card comes to the front, by a swipe or by your write | its place |
| `.onItemActivated` | when the user taps or clicks the card in front, once for a double-click | its identity |

A tap on a card further back opens nothing. When items go away the state may still point past the last one, so hold
it to the count before you use it as an index.

## Cards with a little weight

The cards go as one piece, each straight to its place. Give them a body and they swing: each lags behind its
place as the hand turns the run, passes it a little where a throw ends, and comes back:

```swift
struct Places: View {
    private let places = ["Mural", "Nebula", "Ridge", "Bloom", "Dune"]
    @State private var front = 2

    var body: some View {
        VStack {
            CarouselView(places) { place in
                ZStack { Text(place).alignment(horizontal: .center, vertical: .center) }
                    .background(.gold)
                    .shape(.roundedRectangle(14))
            }
            .itemSize(width: 300, height: 220)
            .layout(.fan)
            .position($front)
            .release(.projected(.spring(response: .milliseconds(500), damping: 0.8)))
            .layoutBodies(.followsLayout(response: .milliseconds(380), damping: 0.62))
            .height(260)

            PositionDots(count: places.count, position: $front)
            Text("\(places[front]) is in front")
            Button("Next") { front = min(front + 1, places.count - 1) }
        }
        .spacing(12)
    }
}
```

| Say | And it decides |
| --- | --- |
| `.release(_:)` | where a throw ends, and how the run gets there |
| `.layoutBodies(.followsLayout(response:damping:))` | how far each card falls behind its place, `response`, and how much it swings, `damping`: at 1 it stops at its place, under 1 it passes it and comes back |

Throw the cards, then press **Next**: both end with the same swing, and the words name the card in front at once.

## Depth, and the hand

```swift
struct Covers: View {
    private let covers = ["One", "Two", "Three", "Four", "Five"]
    @State private var locked = false

    var body: some View {
        VStack {
            CarouselView(covers) { cover in
                ZStack { Text(cover).alignment(horizontal: .center, vertical: .center) }
                    .background(.steelBlue)
                    .shape(.roundedRectangle(14))
            }
            .shade(amount: 0.6) {
                Rectangle().fill(.black).cornerRadius(14)
            }
            .isSwipeEnabled(!locked)
            .release(.projected(.spring(response: .milliseconds(500), damping: 0.8)))
            .emptyView { Text("No covers yet") }
            .height(280)
            Toggle("Locked", isOn: $locked)
        }
        .spacing(12)
    }
}
```

- Cards at the back fade, and what is behind them shows through. `.shade` darkens them, and they fade a quarter as
  much: give it the corners of the card. `.fade(0)` beside it turns the fading off, so nothing shows through.
- `.release(_:)` says how the run goes on once the hand lets go ([letting
  go](../interface/gestures.md#the-hand-moving-a-state)).
- `.isSwipeEnabled(false)` stops the hand and not your writes to the position.

Dots under it are [PositionDots](PositionDots.md) of the same state. Rows of data are an [ItemsView](ItemsView.md),
pages of an application a [TabView](TabView.md), and a shape none of the four has a [Layout](Layout.md).

## Its own modifiers

StateUI composes it of other views, so it looks and behaves the same on every platform and has no table of marks. What every view takes is on [View](tiers/View.md) and [VisualElement](tiers/VisualElement.md).

| Modifier | What it does |
| --- | --- |
| `.layout` | Which shape the cards stand in - a wheel unless said. |
| `.position` | Which card is in the middle, counting from 0, two-way: a swipe writes the card it settled on. |
| `.onPositionChanged` | Runs when another card comes to the middle, swiped or assigned, with its index. |
| `.onItemActivated` | Hears the user open the card in front, handed its identity. |
| `.itemSize` | How big a card is, in device units - 176 by 248 unless said. |
| `.release` | How the run goes on when the user lets go of it: thrown on, onto the nearest card, or left where it is. |
| `.layoutBodies` | How each card moves as a body of the carousel's world: a body following its place lags behind it as the carousel turns, and settles back onto it - every card's, unless the card says its own (`layoutBody(_:)`), as `layoutBodies(_:)` gives every child of a layout; `layoutBody(_:)` on the carousel is the carousel's own. |
| `.isSwipeEnabled` | Whether the user may swipe at all. |
| `.emptyView` | What the carousel shows while it has no items at all. |
| `.shade` | What to draw over a card to send it into the background, and how far. |
| `.fade` | How far the cards away from the middle fade, from 0 (not at all) to 1 (as far as the shape says): all of it unless a `shade(amount:_:)` is given, and then a quarter. |
