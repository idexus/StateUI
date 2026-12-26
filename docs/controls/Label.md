<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Label

Words with a picture beside them: a row's, a section's, a status, and what a button, a toggle, a link, a menu and a picker's value show.

```swift
@State var status = "Synced"

VStack {
    Label("Home", icon: .home)
    Label($status, icon: .refresh)
}
.spacing(8)
```

## Words, and always a picture

Both go into the initializer. The words are a `String` or a state. The picture is one of the platform's icons,
`.home`, or a file of yours, `"inbox.png"` ([Image](Image.md)). It is always said, and `nil` is a label without one,
which suits a model where not every item has a picture:

```swift
struct Folder {
    let name: String
    let icon: ImageSource?
}

let folders = [Folder(name: "Inbox", icon: .mail), Folder(name: "Archive", icon: nil)]

VStack {
    ForEach(folders, id: \.name) { folder in
        Label(folder.name, icon: folder.icon)
    }
}
.spacing(8)
```

With no picture no room is kept for one. Words that never have one are a [Text](Text.md). A screen reader reads the
words and passes the picture by.

## Where the picture stands

```swift
HStack {
    Label("Photos", icon: "photos.png").iconSide(.top).iconSize(28)
    Label("Next", icon: .forward).iconSide(.end).iconSpacing(12)
    Label("Low battery", icon: .warning).textColor(.firebrick).font(.headline)
}
.spacing(24)
```

`.iconSide` is `.automatic` unless said, before the words, or `.start`, `.end`, `.top` or `.bottom` of them.
`.iconSize` is the square the picture is fitted in: give it to pictures from files, which otherwise show at their
own pixels. An icon of the platform's takes the color of the words, and a picture of yours keeps its own.

Among views a label fills the width it is given, as every view does. `.alignment(horizontal: .start)` keeps it as
wide as the two are, which matters under a `.background`.

## In a control

A button, a toggle, a link, a menu and a picker take a label and show its words and its picture as the platform's
own. The same control then goes on a page, in a menu and on a bar:

```swift
struct Actions: View {
    @State private var favorite = false
    @State private var saves = 0

    private var save: Button {
        Button {
            saves += 1
        } label: {
            Label("Save", icon: .save)
        }
    }

    var body: some View {
        VStack {
            save
            Toggle(isOn: $favorite) { Label("Favorite", icon: .star) }
                .kind(.button)
            Link(address: "https://example.com/docs") {
                Label("Documentation", icon: .link).iconSide(.end)
            }
            Text("Saved \(saves) times")
        }
        .spacing(8)
        .toolbar { save }
        .contextMenu { save }
    }
}
```

There the label is no view of its own. Its words, their font and color, the picture and its place become the
control's, and what is written on the control wins over them. A padding, a background or a gesture belongs on the
control. Written on the label it is left out, and the log says so: `A Button's label is its words, their look and
its picture: padding written on it was left out. Write it on the Button`.

| You want | Write |
| --- | --- |
| the picture alone, the words still read aloud | `.shows(.iconOnly)` on the control ([TextAndIconElement](tiers/TextAndIconElement.md)) |
| another picture while a toggle is off | `Label("Lock", icon: locked ? .lock : .unlock)` in its `label:` |
| one size for the icons of every button | `Style<Button>().iconSize(18)` ([IconPlacementElement](tiers/IconPlacementElement.md)) |
| a card with two lines in a button | `content:` ([ControlContent](ControlContent.md)) |

On a page's bar a label is words nobody presses ([ToolbarLabel](ToolbarLabel.md)). A `Style<Label>` is for a bar
alone: among views write the font and the color on the label.

## Its own modifiers

StateUI composes it of other views, so it looks and behaves the same on every platform and has no table of marks. What every view takes is on [View](tiers/View.md) and [VisualElement](tiers/VisualElement.md).

| Modifier | What it does |
| --- | --- |
| `.iconSide` | Which side of its words its picture stands on: `.automatic`, the default, before them - and in a `Picker` where the platform's control puts one. |
| `.iconSize` | The side of the square its picture stands in, in points: a platform's glyph is drawn to fit it and a picture is fitted in it; the platform's own size for a glyph and a picture's own for a file unless set. |
| `.iconSpacing` | The gap between its picture and its words, in points; 6 unless set. |
| `.textColor` | The color its words are written in - an icon of the platform's before them drawn in it too, as a button's is; a picture of the application's keeps its own colors. |
| `.font` | The font its words are set in: each part `value` says. |
| `.isFontAutoScalingEnabled` | Whether its words grow and shrink with the size the user reads at. |
