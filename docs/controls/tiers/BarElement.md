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

## The look of a bar

What goes on a bar, each page says ([Toolbar](../Toolbar.md)). How the bar looks is said once, on what holds the
pages - a stack, tabs, a sidebar view - so it is the same on all of them:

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

| Modifier | Says | Unless said |
| --- | --- | --- |
| `.barBackground` | a color, a gradient, a blur or glass | the platform's own material |
| `.barForegroundColor` | the title, the way back and the actions | the platform's color; on a dark ground of yours, light |
| `.barItemLook` | `.plain`, `.rounded` or `.glass`, of all its items at once: buttons, toggles, menus, a search field | the platform's look. On the Web `.plain`, but on a touch screen glass at a page's foot and in a `Toolbar` |
| `.barGroupSpacing` | the room between groups of items | the platform's |

Leave them all unsaid unless the bar carries a brand: the platform's own material follows its theme and its next
look. A color of yours stays the same in the light theme and the dark one, so choose a `.barForegroundColor` with it, or
give both a dark half.

A page has a bar at its foot too, `.toolbar(.bottom)`. `.barItemLook` and `.barGroupSpacing` are said of both, and
`at:` says one ([BottomBarElement](BottomBarElement.md)); the background and the color are the top bar's.

Written on a page's content it does not compile: a page has no bar's look of its own. The nearest arrangement around
the page that says a value gives it ([the bar's look](../../interface/toolbars-and-menus.md#the-bars-look)). A
[Toolbar](../Toolbar.md) among views takes the same four, or a `Style<Toolbar>`.

## Where platforms differ

| Modifier | Is followed |
| --- | --- |
| `.barBackground` | everywhere as a color. A blur is Windows', the iPhone's, the iPad's and the Web's, glass the iPhone's and the iPad's; others show a color for it |
| `.barForegroundColor` | whole on an iPhone, an iPad, Windows, GNOME and the Web. On a Mac by the title alone, and on Android the words of the actions are dark or light by it |
| `.barItemLook` | all looks on the Web and on a Mac's `Toolbar` in content. On iPhone and iPad a `Toolbar` offers `.plain` and `.glass` |
| `.barGroupSpacing` | on the Web |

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
