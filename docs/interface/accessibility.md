# Accessibility

Start with the control's own label. A screen reader can use the title
of a button even when the button displays only its icon. Add an accessible
name or action when an image, gesture or custom layout conveys more.

| The screen has | Write |
| --- | --- |
| a button showing its picture alone | nothing: its words name it, `Button("Delete", …)` with `.shows(.iconOnly)` |
| a picture that says something | `.accessibilityLabel("Chart of sales, rising")` |
| a picture that only decorates | `.accessibilityPresence(.hidden)` |
| a title over a part of the page | `.accessibilityHeading(.h2)` |
| a view of parts that is one thing: a rating, a card | [a label, a role and a value on the layout](#one-thing-made-of-parts) |
| something done by a gesture, a long press, a drag | [an action with a name](#one-thing-made-of-parts), `.accessibilityAction("Clear") { … }` |
| a change nothing on screen has the focus of | [`application.announce(…)`](#saying-what-changed) |
| motion | `device.accessibility.reducesMotion`, which the platform's own movements follow by themselves |

Use [`accessibilityIdentifier`](testing.md#finding-a-view) to find a view
in a test. A screen reader uses its accessible label.

## A label, a hint, a heading

```swift
@State var reviewing = false

VStack {
    Text("Order total: €42")
        .accessibilityLabel("Order total: 42 euros")
        .accessibilityHeading(.h1)
        .accessibilityIdentifier("checkout.total")
    Button("Review") { reviewing = true }
        .accessibilityHint("Opens the order details")
        .sheet(isPresented: $reviewing) {
            VStack {
                Text("Two tickets at €21 each")
                Button("Done") { reviewing = false }
            }
        }
}
```

`accessibilityLabel` states what the element is, `accessibilityHint` explains the
result of interacting with it, and heading level describes document structure.
Use `accessibilityPresence` - `.element`, `.hidden`, or `.hiddenWithContents`
for the view and everything in it - to control exposure only when the
composed semantics require it.

## One thing made of parts

A view composed of parts says what it is and holds with `accessibilityRole`
and `accessibilityValue`, so a screen reader meets one thing where the screen
shows several:

```swift
struct Rating: View {
    @State private var stars = 3

    var body: some View {
        HStack {
            ForEach(1...5) { star in
                Text(star <= stars ? "★" : "☆").onTapped { stars = star }
            }
        }
        .accessibilityLabel("Rating")
        .accessibilityRole(.adjustable)
        .accessibilityValue("\(stars) of 5")
        .onAccessibilityAdjusted { step in
            stars = min(5, max(0, stars + (step == .increment ? 1 : -1)))
        }
        .accessibilityAction("Clear") { stars = 0 }
    }
}
```

A screen reader steps an adjustable view up and down, which
`onAccessibilityAdjusted` hears, and offers the view's actions by their words;
an action is what a user who sees the screen reaches by a gesture or a menu.

A control is its own kind and says its own value already, so the pair belongs
on a layout. VoiceOver and TalkBack offer the actions and the steps; the
platform matrix says where the other readers do. The kinds are those every platform's screen reader names alike:
`.button`, `.toggle`, `.adjustable`, `.link`, `.image` and `.text`.

With a screen reader, adjust the rating and listen for the new value.
Choose **Clear** and check that the value returns to zero.

Assigning an `accessibilityIdentifier` leaves the view's [identity](composition-and-identity.md#identity-which-view-goes-on)
unchanged. A view, a
menu's entry, a bar's item and a page arrangement take one; a run of text and a
style do not, as automation never meets a run and a style dresses many controls.

## Saying what changed

Announce an important asynchronous change that has no visible focused element:

```swift
@Environment(\.application) private var application

try await application.announce("Import complete")
```

Do not announce a tap result the user's focused control already expresses;
screen-reader output is a scarce, interrupting channel.

## Tooltips

`tooltip` gives any view words the platform shows beside it while the pointer
rests on it:

```swift
@State var files = ["Plan", "Notes"]

Button {
    _ = files.popLast()
} label: {
    Label("Delete", icon: .delete)
}
.shows(.iconOnly)
.isEnabled(!files.isEmpty)
.tooltip("Moves the last file to the bin")
```

The Mac, Windows, Linux and the Web show it after their own delay, and Android
after a long press too. An iPhone and an iPad show none, so nothing a view
needs to be used is said only in its tooltip. A tooltip is no
accessible name: a button showing its picture alone is named by its words.
