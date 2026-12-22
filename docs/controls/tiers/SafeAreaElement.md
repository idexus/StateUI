<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SafeAreaElement

An element that may run under what stands over its page, as a page's own content: a layout, a scroller, a list.

```swift
ScrollView {
    VStack { ForEach(1..<41) { Text("Line \($0)") } }
}
.ignoresSafeArea(.all)
```

Worn by: [Grid](../Grid.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [ScrollView](../ScrollView.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/SafeAreaElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `ignoresSafeArea` | property | `SafeAreaEdges` | adaptive |
