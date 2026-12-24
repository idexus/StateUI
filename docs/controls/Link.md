<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Link

Words that open an address - a page, a mail, a call - in the application the system gives it.

```swift
VStack {
    Link("Terms of use", address: "https://www.swift.org/legal")
    Link("Write to us", address: "mailto:hello@example.com")
}
.spacing(8)
```

## An address with its scheme

| Address | Opens |
| --- | --- |
| `https://www.swift.org` | the browser |
| `mailto:hello@example.com` | a new mail |
| `tel:+48123456789` | the telephone |

An address with no scheme, `www.swift.org`, opens nothing on any platform, and neither does one no application
takes. The link looks the same, so press each one once.

StateUI opens the address by itself. `.onClicked` hears what else the click means, afterward. Words and address may
each come from a state:

```swift
@State var version = "6.2"
@State var address = "https://www.swift.org/blog/"
@State var opened = 0

VStack {
    Link("What is new in \(version)", address: $address)
        .onClicked { opened += 1 }
    Text("Opened \(opened) times")
}
.spacing(8)
```

| You want | Write |
| --- | --- |
| an action of the application's | a [Button](Button.md) |
| to open an address at the end of some work | `try await application.launch(address)`, which answers whether it opened ([files and links](../interface/asking-the-platform.md#files-and-links)) |
| to go to another page of the application | the path of a [NavigationStack](NavigationStack.md) |
| to hear a link that opens your application | `.onLinkOpened` ([OpenedLinkElement](tiers/OpenedLinkElement.md)) |
| the page inside the application | a [WebView](WebView.md) |

## With a picture, in a menu, on a bar

A `Label` in place of the words gives it a picture, and `content:` a card of yours that opens the address
([ControlContent](ControlContent.md)). In a menu and on a bar the same link is a command that opens it:

```swift
struct Help: View {
    private var documentation: Link {
        Link(address: "https://www.swift.org/documentation") {
            Label("Documentation", icon: .link)
        }
    }

    var body: some View {
        VStack {
            documentation
            Link("Release notes", address: "https://www.swift.org/blog") {
                HStack {
                    Text("Release notes").textDecorations(.underline)
                    Image(.forward)
                }
                .spacing(4)
            }
        }
        .spacing(8)
        .toolbar { documentation }
    }
}
```

## Its look

Unsaid it is the platform's own link, in its link color and as wide as its words. It takes a `.font`, a
`.textColor`, a `.keyboardShortcut`, and a box as a button does - `.padding`, `.background`, `.shape`, `.stroke`. A
button's `.role` and `.menu` it does not take, and the compiler says so.

How a thing looks and what it does are two choices. A link can look like a button, and a button like a link, each by
a style of the application's:

```swift
extension StyleKey where Target == Link {
    static let boxed = StyleKey("Boxed")
}

extension StyleKey where Target == Button {
    static let wordsAlone = StyleKey("WordsAlone")
}

@MainActor
enum LinkStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Link>(.boxed)
                .background(.steelBlue)
                .textColor(.white)
                .shape(.capsule)
                .padding(horizontal: 14, vertical: 6)
            Style<Button>(.wordsAlone)
                .background(.transparent)
                .lineWidth(0)
                .padding(0)
                .textColor(.accent)
                .controlState(.disabled) { $0.opacity(0.4) }
        }
    }
}

struct Account: View {
    @State private var resets = 0

    var body: some View {
        VStack {
            Link("Open the forum", address: "https://forums.swift.org")
                .style(.boxed)
            Button("Forgot password?") { resets += 1 }
                .style(.wordsAlone)
                .alignment(horizontal: .start)
        }
        .spacing(8)
    }
}
```

The application [installs the sheet](../interface/styles-and-drawing.md#style-sheets) once, `application.styles =
LinkStyles.sheet`. `Style<Link>()`, with no key, dresses every link.

## Where platforms differ

- On the Web it is a link of the page's: the browser shows its address, copies it and opens it in a new tab.
- A screen reader calls it a link where the platform has the word, which Android has not.

## On each platform

It is the platform's own link, and what the tables on [Button](Button.md) say of a platform holds for it. What every view takes is on [View](tiers/View.md) and [VisualElement](tiers/VisualElement.md).
