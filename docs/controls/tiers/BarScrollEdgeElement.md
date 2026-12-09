<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# BarScrollEdgeElement

What an arrangement of pages says of its bar's edge: how what scrolls under the bar shows there.

```swift
struct MainPage: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Inbox")
        } destination: { message in
            Text("Message \(message)")
        }
        .barScrollEdge(.hard)
    }
}
```

Worn by: [NavigationStack](../NavigationStack.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BarScrollEdgeElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `barScrollEdge` | property | `ScrollEdgeTreatment` | adaptive |
