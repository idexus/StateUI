<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# WindowCloseElement

What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.

```swift
@State var draft = ""

TextEditor($draft)
    .onWindowCloseRequested { draft.isEmpty }
```

## May this window close?

`.onWindowCloseRequested` is asked before the window closes, by the user or by the program. Answer true to close it
and false to keep it with everything in it:

```swift
struct Draft: View {
    @Environment(\.window) private var window
    @State private var text = ""
    @State private var saved = ""

    var body: some View {
        TextEditor($text)
            .toolbar { Button("Save") { saved = text } }
            .onWindowCloseRequested(mayClose)
    }

    private func mayClose() async throws -> Bool {
        guard text != saved else { return true }
        return try await window.confirm("Discard the changes?", accept: "Discard", cancel: "Keep editing")
    }
}
```

The likely mistake is to close the window from inside: that call is refused, and answering true is what closes it. A
handler that throws keeps the window. It is said of the page the user sees; for what must be asked whichever page
shows, write it on the stack or the tabs around them.

`window.close()` throws `WindowError.closeRefused` where a page said no. [Asking before a window
closes](../../interface/application-and-sessions.md#asking-before-a-window-closes) has who is asked first and how a
test asks.

## Where platforms differ

- An iPad's window swiped away, a browser's tab, an Android task removed and an application quitting ask nobody.
  Keep what must survive them as it changes.

## Its members

Worn by: [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/WindowCloseElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `windowCloseRequested` | `.onWindowCloseRequested` |  | The window this page or arrangement stands in is asked to close, and waits for its answer. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
