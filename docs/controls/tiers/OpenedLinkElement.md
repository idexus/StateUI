<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# OpenedLinkElement

What hears the links its window is given: a link opened into the application - one chosen elsewhere, its scheme the application's - goes to the window it names, else the one the user came to last, and every page and arrangement there that hears links takes it.

```swift
@State var opened = ""

SidebarView {
    Text("Notes")
} detail: {
    Text(opened)
}
.onLinkOpened { address in opened = address }
```

## A link into the application

An address of the application's own, `notes://note/7`, opens it from a mail or a browser. `.onLinkOpened` hears it
on the page, or on the stack that should go somewhere:

```swift
struct Notes: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Notes").pageTitle("Notes")
        } destination: { note in
            Text("Note \(note)").pageTitle("Note \(note)")
        }
        .onLinkOpened(follow)
    }

    private func follow(_ address: String) {
        guard let number = address.split(separator: "/").last.flatMap({ Int($0) }) else { return }
        path = [number]
    }
}
```

An address comes from outside: read it as you read what a user types, and leave alone what you do not know.

Nothing is heard until the platform knows the scheme is yours. Each has its own file for it, listed with which
window a link goes to in [links into the
application](../../interface/application-and-sessions.md#links-into-the-application). A link that goes out is a
[Link](../Link.md).

## Its members

Worn by: [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/OpenedLinkElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `linkOpened` | `.onLinkOpened` | `String` | A link was opened into the application and given to the window this page or arrangement stands in: its address. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
