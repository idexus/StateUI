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

A page says a title, a picture and a ground of its own, by modifiers on the view it shows. A
[NavigationStack](../NavigationStack.md) or a [TabView](../TabView.md) that is in a tab says a title and a
picture too, for that tab:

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

| Written | On a page it is | On an arrangement it is |
| --- | --- | --- |
| `.pageTitle` | the bar's title, a tab's words, the window's name | the words of the tab it is in |
| `.pageIcon` | a tab's picture | the picture of the tab it is in |
| `.pageBackground` | what the whole page is made of, bars included | the ground of each of its pages that says none |

## What goes wrong

| You see | Because |
| --- | --- |
| a tab with no words or picture | the stack in it says none: the titles of its pages are for its bar |
| no title on a phone | the page is in no stack, so it has no bar to show one on |
| nothing at all, and `says something of a page, written on a view no page shows` in the log | it is written on a view inside the page: write it on the outermost |
| a strip of another color round the content | `.background` on the content, where `.pageBackground` was meant |

The words follow a state, by the body that reads it or as `.pageTitle($title)`. [Page](../Page.md) lists everything
else a page says, and [what a view says of its
page](../../interface/navigation-and-presentation.md#what-a-view-says-of-its-page) who is heard and what names what.

## Its members

Wears: [BackgroundElement](BackgroundElement.md) · [IconElement](IconElement.md) · [OpenedLinkElement](OpenedLinkElement.md) · [WindowCloseElement](WindowCloseElement.md)

Worn by: [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PageElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `title` | `.pageTitle(_:)` | `String` | The title. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
