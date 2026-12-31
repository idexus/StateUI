# Accessibility

Every control is the platform's own, so a screen reader names it, says its value
and presses it with nothing written: a button is called by its words, a toggle
by its label. Write a word where the screen says something only the eye can see:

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

`accessibilityIdentifier` is no word for a user: it is the name a test finds the
view by ([Testing an application](testing.md)).

## A label, a hint, a heading

```swift
Text("Order total")
    .accessibilityLabel("Order total: 42 euros")
    .accessibilityHint("Updates after the cart changes")
    .accessibilityHeading(.h1)
    .accessibilityIdentifier("checkout.total")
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

`accessibilityIdentifier` is an external stable identifier for UI automation. It is not
the tree's `.id`, and assigning one does not change StateUI identity. A view, a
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
