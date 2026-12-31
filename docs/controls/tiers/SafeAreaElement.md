<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SafeAreaElement

An element that may run under what stands over its page, as a page's own content: a layout, a scroller, a list.

```swift
ScrollView {
    VStack { ForEach(1..<41) { Text("Line \($0)") } }
}
.ignoresSafeArea(.all)
```

## Under the bars

Some things lie over a page: a phone's clock and notch, the page's bars, the keyboard, an [inset](../SafeAreaInset.md)
of yours. A page's content keeps clear of them by itself. `.ignoresSafeArea(_:)` names the edges where it runs under
them:

| Written | The content |
| --- | --- |
| nothing, or `[]` | keeps clear on every side |
| `.all` | goes from edge to edge |
| `.top`, `[.start, .top]` | runs under what is on those sides |
| `.vertical`, `.horizontal` | runs under both of them |

A list or a scroller is the ordinary case. Its rows pass under the bars as they move, and its first and last still
stop clear, so nothing is hidden:

```swift
struct Messages: View {
    @State private var opened = "Nothing open"

    var body: some View {
        ItemsView(1...60) { Text("Message \($0)").padding(12) }
            .onItemActivated { opened = "Message \($0)" }
            .ignoresSafeArea(.all)
            .safeAreaInset(edge: .bottom) {
                Text(opened).padding(12)
            }
    }
}
```

For one color behind the whole page write no edge at all: `.pageBackground(.steelBlue)` is under the bars already,
and the words stay where they were ([Page](../Page.md)). A colored header up to the top edge, and the order in which
bars and insets are, is [a page's safe area](../../interface/layout.md#a-pages-safe-area).

## What goes wrong

- Written on a view further in, it changes nothing: only the page's own content, or the view an inset is written on,
  has something standing over it.
- Written after `.safeAreaInset`, it does not compile: the inset answers a plain view. Write it first, as above.
- Words gone under the clock are a layout with `.all` and no padding.
- A gap between the rows and the bar is a scroller that does not say `.ignoresSafeArea`.

How rows look as they pass under a bar is a [ScrollEdge](../ScrollEdge.md). On a desktop little is over a page,
so try it on a phone. From a state, `.ignoresSafeArea($edges)`, it changes with no view built again.

## Its members

Worn by: [Grid](../Grid.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [ScrollView](../ScrollView.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/SafeAreaElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `ignoresSafeArea` | `.ignoresSafeArea(_:)` | `SafeAreaEdges` | The edges the element runs under what stands over its page on. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
