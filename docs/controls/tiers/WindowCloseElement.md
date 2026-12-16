<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# WindowCloseElement

What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.

```swift
@State var draft = ""

TextEditor($draft)
    .onWindowCloseRequested { draft.isEmpty }
```

Worn by: [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/WindowCloseElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `onWindowCloseRequested` (`windowCloseRequested`) | event |  | structure |
