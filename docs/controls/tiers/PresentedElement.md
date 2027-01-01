<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PresentedElement

Controls whether a sheet or popover is visible. Dismissing it writes `false` to the presentation binding.

```swift
@State var editing = false

Button("Edit") { editing = true }
    .sheet(isPresented: $editing) {
        Text("Editing").padding(16)
    }
```

## Over the page

A [Sheet](../Sheet.md) is a page over the window and a [Popover](../Popover.md) something small beside a button.
Both are shown by a state, and both write it back when the user takes them away:

```swift
struct Library: View {
    @State private var adding = false
    @State private var explaining = false
    @State private var books = ["Emma"]

    var body: some View {
        VStack {
            ForEach(0..<books.count) { Text(books[$0]) }
            Button("Add a book") { adding = true }
                .sheet(isPresented: $adding) {
                    Button("Add Persuasion", action: add).padding(24)
                }
            Button("What is this?") { explaining = true }
                .popover(isPresented: $explaining) {
                    Text("The books you own.").padding(16)
                }
        }
        .spacing(8)
    }

    private func add() {
        books.append("Persuasion")
        adding = false
    }
}
```

So the state always says whether it is there: a swipe, Escape or a tap beside it writes false. There is no function
that shows or closes one. To show one of several things hand a value, `.sheet(item: $opened) { book in … }`: nil
takes it away. Its own `@State` starts anew each time.

A question with two answers is `window.confirm` ([dialogs](../../interface/asking-the-platform.md#dialogs)).

## Its members

Worn by: [Popover](../Popover.md) · [Sheet](../Sheet.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PresentedElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `isPresented` | `.sheet(isPresented:)` `.popover(isPresented:)` | `Bool` | Whether it shows: the application presents it, and the user's dismissal writes false. |
| `isPresentedChanged` | the same binding | `Bool` | The user dismissed it - a swipe, Escape, a tap outside, the way back. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
