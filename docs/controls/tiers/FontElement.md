<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# FontElement

The font text is drawn in: its step of the platform's type ramp, its family, its size, its weight and slant, and whether it follows the user's text-size setting.

```swift
Text("Total")
    .font(.size(20).weight(.bold))
```

## Say what the words are

Start with a role. Each platform gives it its own size and weight, and the words grow with the user's text size:

```swift
VStack {
    Text("Inbox").font(.title)
    Text("Today").font(.subtitle)
    Text("3 unread").font(.headline)
    Text("The words of a message, as the platform sets running text.")
    Text("Sent from the Mac").font(.caption)
}
.spacing(4)
```

| Role | For |
| --- | --- |
| `.display` | the largest words on a screen: a figure, a hero's line |
| `.title` | a page's title |
| `.subtitle` | a section's title under it |
| `.headline` | words that stand out in the body: its size, heavier |
| `.body` | running text, and what words are when nothing is said |
| `.caption` | a note under other words, the smallest |

## The parts of a font

A `Font` is one value made of the parts you say. A part that is not said is left as it was, so parts add up:

```swift
VStack {
    Text("A quieter title").font(.title.weight(.regular))
    Text("let total = 3").font(.monospaced.size(13))
    Text("59 s left").font(.attributes(.monospacedDigits))
    Text("Welcome").font(.family("Georgia").size(20).attributes(.italic))
}
.spacing(4)
```

| Part | Written | Is |
| --- | --- | --- |
| role | `.title`, or `.role(_:)` with a `TextRole` | the step of the platform's type ramp |
| family | `.system`, `.monospaced`, `.family("Georgia")` | the platform's own font, its font of letters one width, or one by its name |
| size | `.size(13)` | how tall, in points; wins over the role's |
| weight | `.weight(.semibold)` | `.regular`, `.medium`, `.semibold` or `.bold`; wins over the role's |
| attributes | `.attributes(.italic)` | `.italic`, `.monospacedDigits` - a countdown keeps its width - both, or `.none` |

Keep a font the application uses in more than one place as a value of its own:

```swift
enum Fonts {
    static let heading = Font.title.weight(.semibold)
    static let code = Font.monospaced.size(13)
}

@State var opened = 0

VStack {
    Text("Inbox").font(Fonts.heading)
    Button("Open") { opened += 1 }.font(Fonts.heading)
    TextField("let total = 3").font(Fonts.code)
}
```

## What stands over what

Each part is decided by itself: a style's, then the element's own, then that of the [control
state](../../interface/styles-and-drawing.md#control-states) it is in. In a text, a run's part wins over the
text's. `.system` gives the platform's font back under a style or a text that names another:

```swift
Text {
    TextSpan("Total: ")
    TextSpan("42").font(.system)
}
.font(.family("Georgia"))
```

## A part from a state

A part that follows a state is named by its label, beside the parts said by value. A size animates to each new
value; a weight, a role and the attributes change at once:

```swift
@State var size = 14.0
@State var weight = FontWeight.regular

VStack {
    Text("Preview")
        .font(.title)
        .font(size: $size)
        .font(weight: $weight)
    Slider($size).minimum(10).maximum(40)
    Button("Bold") { weight = .bold }
}
.spacing(12)
```

`.font(size:)` takes a state alone: a size you know is `.font(.size(13))`. No state holds a whole font ([a bundle of
members](../../concepts/state-and-reactivity.md#a-bundle-of-members)), and a run, a style and a control state take a
font by value.

## The user's text size

Every size follows the user's setting, one written by `.size` too. Keep that. Where words must not grow - a badge, a
letter drawn as a picture - say `.isFontAutoScalingEnabled(false)`. A row of a fixed `.height` cuts words that grew:
give it a `.minimumHeight` instead.

## Where platforms differ

- A Mac has no text size of the user's to follow.
- A family is found by its name among the fonts the platform holds; one it does not hold is drawn in the platform's
  own. `.system` and `.monospaced` are there on every platform. StateUI loads no font files itself.
- An iPhone's and an iPad's date and time fields keep the platform's own font.
- A page's bar keeps the platform's font for its items, but on the Web.

## Its members

Worn by: [Button](../Button.md) · [DatePicker](../DatePicker.md) · [Picker](../Picker.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/FontElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `fontAttributes` | `.font(.attributes(_:))` | `FontAttributes` | Whether the text is italic, and whether its digits are of one width. |
| `fontWeight` | `.font(.weight(_:))` | `FontWeight`: `.bold`, `.medium`, `.regular`, `.semibold` | How heavy the text's strokes are, over its role's weight. |
| `textRole` | `.font(.role(_:))` | `TextRole`: `.body`, `.caption`, `.display`, `.headline`, `.subtitle`, `.title` | The step of the platform's type ramp the text is set in: its size and weight, under any the text gives itself. |
| `isFontAutoScalingEnabled` | `.isFontAutoScalingEnabled(_:)` | `Bool` | Whether the text follows the user's text-size setting. |
| `fontFamily` | `.font(.family(_:))` | `FontFamily` | The font family: one by its name, the platform's own, or its family of letters one width. |
| `fontSize` | `.font(.size(_:))` | `Double` | The font size, in device units. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
