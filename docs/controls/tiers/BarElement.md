<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# BarElement

Sets the appearance of the bars on the visible pages of a navigation stack, tab view or sidebar.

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

## The look of a bar

Add [toolbar actions](../Toolbar.md) to each page. Set the bar's appearance once on the navigation stack,
tab view or sidebar view that contains those pages.

```swift
struct Shop: View {
    @State private var path: [Int] = []
    @State private var color = Color.indigo

    var body: some View {
        NavigationStack($path) {
            VStack {
                Button("Open product 1") { path.append(1) }
                Button("A warmer bar") { color = .tomato }
            }
            .spacing(8)
            .pageTitle("Shop")
        } destination: { product in
            Text("Product \(product)").pageTitle("Product \(product)")
        }
        .barBackground($color)
        .barForegroundColor(.white)
    }
}
```

| Modifier | Controls | Default |
| --- | --- | --- |
| `.barBackground` | a color, a gradient, a blur or glass | the platform's own material |
| `.barForegroundColor` | the title, the way back and the actions | the platform's color; on a dark ground of yours, light |
| `.barItemLook` | `.plain`, `.rounded` or `.glass`, of all its items at once: buttons, toggles, menus, a search field | the platform's look. On the Web `.plain`, but on a touch screen glass at a page's foot and in a `Toolbar` |
| `.barGroupSpacing` | the room between groups of items | the platform's |

The default material follows the system theme. If you choose a background, check that the foreground
stays legible in both light and dark themes.

`.barBackground` and `.barForegroundColor` apply to the top bar. `.barItemLook` and `.barGroupSpacing`
apply to both bars unless you specify [an edge with `at:`](BottomBarElement.md).

These modifiers do not compile on an ordinary page view. The nearest enclosing
[stack, tabs or sidebar](../../interface/toolbars-and-menus.md#the-bars-look) that sets a value supplies it.
An inline [Toolbar](../Toolbar.md) also accepts all four modifiers or a `Style<Toolbar>`.

## Where platforms differ

| Modifier | Platform support |
| --- | --- |
| `.barBackground` | All platforms support color. iPhone and iPad support blur and glass. Windows and the Web use blur for glass. Mac, Android and GNOME use the material's fallback color. |
| `.barForegroundColor` | iPhone, iPad, Windows, GNOME and the Web apply the color throughout. A Mac uses it for the title. Android uses it to choose light or dark action text. |
| `.barItemLook` | The Web supports all looks. An inline `Toolbar` supports all looks on Mac and offers `.plain` and `.glass` on iPhone and iPad. |
| `.barGroupSpacing` | Web only. |

## Its members

Worn by: [NavigationStack](../NavigationStack.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md) · [Toolbar](../Toolbar.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BarElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `barBackground` | `.barBackground(_:)` | `Material` | What the bar is made of - a color, a gradient, a blur or glass; unwritten, the platform's own material. |
| `barForegroundColor` | `.barForegroundColor(_:)` | `Color` | The color of what stands on the bar: the title and the native affordances. |
| `barItemLook` | `.barItemLook(_:)` `.barItemLook(_:at:)` | `BarItemLook`: `.automatic`, `.glass`, `.plain`, `.rounded` | How the bar's items stand, where the host draws them itself. |
| `barGroupSpacing` | `.barGroupSpacing(_:)` `.barGroupSpacing(_:at:)` | `Double` | The room between the bar's groups and its own buttons, where the host draws the bar itself. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
