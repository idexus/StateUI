<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# BarElement

What an arrangement declares of the bar while it stands on the visible path: its look.

```swift
struct MainPage: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Inbox")
        } destination: { message in
            Text("Message \(message)")
        }
        .barBackground(.cornflowerBlue)
        .barForegroundColor(.white)
    }
}
```

Worn by: [NavigationStack](../NavigationStack.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md) · [Toolbar](../Toolbar.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BarElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `barBackground` | property | `Material` | adaptive |
| `barForegroundColor` | property | `Color` | adaptive |
| `barButtonStyle` | property | `BarButtonStyle` | adaptive |
| `barGroupSpacing` | property | `Double` | adaptive |
