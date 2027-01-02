<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PageElement

What a page shows about itself - a title and a picture where another container presents it as an item, and what it stands on - the links its window is given and whether that window may close. A page and an arrangement that can be presented as an item say them under the same keys, so both wear this tier, and it wears what they stand on, their picture, the links and the close request: an arrangement's background is the ground of its pages that say none.

```swift
@State var path: [String] = []

NavigationStack($path) {
    Text("General")
} destination: { section in
    Text(section)
}
.pageTitle("Settings")
.pageIcon("settings.png")
```

## A page and its name

Set a page's title, icon and background on its outermost view. When a tab contains a
[NavigationStack](../NavigationStack.md), set the tab's title and icon on the stack.
The page inside the stack can have its own title.

```swift
enum Section: CaseIterable { case notes, settings }

struct Main: View {
    @State private var section = Section.notes
    @State private var path: [Int] = []

    var body: some View {
        TabView(Section.allCases) { section in
            switch section {
            case .notes:
                NavigationStack($path) {
                    Button("Open note 1") { path.append(1) }
                        .pageTitle("All notes")
                } destination: { note in
                    Text("Words of note \(note)").pageTitle("Note \(note)")
                }
                .pageTitle("Notes")
                .pageIcon(.edit)
            case .settings:
                Text("Settings")
                    .pageTitle("Settings")
                    .pageIcon(.settings)
            }
        }
        .selection($section)
        .pageBackground(Color(light: .white, dark: .black))
    }
}
```

| Modifier | On a page | On a stack or tab view |
| --- | --- | --- |
| `.pageTitle` | Title of the bar, tab or window | Title of the enclosing tab |
| `.pageIcon` | Tab icon | Icon of the enclosing tab |
| `.pageBackground` | Background of the entire page, including its bars | Default background for pages without their own |

## What goes wrong

| You see | Because |
| --- | --- |
| a tab with no words or picture | the stack in it says none: the titles of its pages are for its bar |
| no title on a phone | a title alone does not create a [top bar](../Page.md#where-platforms-differ). Use a `NavigationStack` to show one |
| nothing at all, and `says something of a page, written on a view no page shows` in the log | it is written on a view inside the page: write it on the outermost |
| a strip of another color round the content | `.background` on the content, where `.pageBackground` was meant |

Use `.pageTitle($title)` to update a title directly or `.pageTitle("Editing \(title)")` to build a string
when `title` changes. See [Page](../Page.md) for the other modifiers and
[page titles](../../interface/navigation-and-presentation.md#what-a-view-says-of-its-page) for where each title appears.

## Its members

Wears: [BackgroundElement](BackgroundElement.md) · [IconElement](IconElement.md) · [OpenedLinkElement](OpenedLinkElement.md) · [WindowCloseElement](WindowCloseElement.md)

Worn by: [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PageElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `title` | `.pageTitle(_:)` | `String` | The title. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
