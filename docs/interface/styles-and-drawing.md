# Styles and drawing

Controls start with the platform's appearance, theme and accent. Put
shared defaults in a style sheet. Use modifiers on a view for the parts
that depend on that view's state.

| It covers | Write |
| --- | --- |
| every control of a type | [`Style<Button>()`](#style-sheets) in the application's sheet |
| the controls that ask for it | a style with a key, and `.style(.danger)` on each |
| one control | the modifier on it, `.background(.firebrick)` |
| a control while it is pressed, hovered, disabled, on | [`.controlState`](#control-states), in a style or on the control |

| You want | Write |
| --- | --- |
| a color that is right in both themes | [`Color(light:dark:)`, `.text`, `.accent`](#theme-values) |
| a gradient, a blur, glass | [a material](#materials), on a layout or a `Surface` |
| a card: a ground, round corners, an outline | [the layout's own box](../controls/tiers/BorderElement.md) |
| to move, turn or size a view without moving its neighbors | [`.translationX`, `.rotation`, `.scale`](../controls/tiers/VisualElement.md) |
| a figure: a bar, a badge, a star, a chart line | [a shape](#figures-and-drawings) |
| a drawing of many parts | [`Canvas`](../controls/Canvas.md) |
| the look of a bar and its buttons | [toolbars](toolbars-and-menus.md#the-bars-look) |

## Style sheets

Install a `StyleSheet` before the application shows its first view.
This example gives buttons a default appearance, a variation for
destructive actions and a separate named style.

```swift
import StateUI

extension StyleKey where Target == Button {
    static let quiet = StyleKey("Quiet")
}

@MainActor
enum AppStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Text>()
                .font(.size(15))

            Style<Button>()
                .textColor(.white)
                .background(.cornflowerBlue)
                .shape(.roundedRectangle(8))
                .controlState(.pressed) { $0.opacity(0.75) }

            Style<Button>(role: .destructive)
                .background(.firebrick)

            Style<Button>(.quiet)
                .textColor(.accent)
                .background(.transparent)
        }
    }
}

struct NotesApp: Application {
    @Environment(\.application) private var application

    init() {
        application.styles = AppStyles.sheet
    }

    var body: some Scene { WindowGroup { NotePage() } }
}

struct NotePage: View {
    @State private var saved = false

    var body: some View {
        VStack {
            Text(saved ? "Saved" : "Not saved yet")
            Button("Save") { saved = true }
            Button("Delete") { saved = false }
                .role(.destructive)
            Button("Not now") { saved = false }
                .style(.quiet)
        }
        .spacing(8)
        .padding(16)
    }
}
```

**Save** is blue. **Delete** keeps the rounded corners and white text
and changes the background to red. **Not now** uses only the named
style. See [how StateUI chooses a style](../controls/tiers/StyledElement.md).

Put events, gestures, `.id` and bindings such as `.opacity($fade)`
on the view itself. A shared style takes values. You can use `if`,
`else` and `for` to build the sheet.

| Style | Applies to |
| --- | --- |
| `Style<Button>()` | every button on a page. A `Link` is not one, and neither is a button on a [bar](toolbars-and-menus.md#buttons-in-the-applications-look) |
| `Style<Toggle>()` | every toggle: a switch, a check box, a toggle drawn as a button |
| `Style<Button>(role: .destructive)` | the buttons of that role, over `Style<Button>()` |
| `Style<Picker>(kind: .segmented)` | the pickers of that kind, over `Style<Picker>()`; one that says no kind is a `.menu` |
| `Style<Stack>(orientation: .horizontal)` | rows, and `.vertical` columns, over `Style<Stack>()`. A stack whose axis changes changes its style |
| `Style<Button>(.quiet)` | the buttons that say `.style(.quiet)` |

**Two styles that share a part.** Give the part a key and start both from it,
wherever in the sheet it is. `.basedOn` takes a key, so a style with a key
cannot start from the one without:

```swift
extension StyleKey where Target == Button {
    static let pill = StyleKey("Pill")
    static let warning = StyleKey("Warning")
}

@MainActor
enum PillStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Button>(.pill)
                .shape(.capsule)
                .padding(horizontal: 18, vertical: 8)
            Style<Button>(.warning)
                .basedOn(.pill)
                .background(.gold)
                .textColor(.black)
        }
    }
}
```

### When a style does not show

| You see | Because | Write |
| --- | --- | --- |
| no style at all | the sheet is not installed | `application.styles = AppStyles.sheet` in the application's `init` |
| the look of the type in place of a key's | no style in the sheet has that key | the style, for the same type of control |
| a key's style without what the type's gave | it replaces that style | the shared values in it, or `.basedOn` a key |
| one control that keeps another look | a value written on it wins | take the modifier off it |
| toolbar buttons in the platform's look | a bar's items have [keys of their own](toolbars-and-menus.md#buttons-in-the-applications-look) | `Style<Button>(.toolbarButton)`, where the platform takes it |
| a view of your own that takes no `Style` | only controls and layouts do | a parameter on your view, or styles on what it is made of |

Write another sheet into `application.styles` and every control changes at
once. In a [test](testing.md), what a view reads as is what it wears, style and
state included: `try save.expect(TextColorElementContract.textColor, .white)`.

## Theme values

The user chooses light or dark, and every color you write is seen in both. Take
one that follows, or give both halves:

```swift
struct Notice: View {
    var body: some View {
        VStack {
            Text("Storage almost full").font(.headline)
            Text("2 GB left").textColor(.text.opacity(0.6))
            Text("Manage").textColor(.accent)
        }
        .spacing(4)
        .padding(16)
        .background(Color(light: .white, dark: Color(hex: 0x18181B)))
        .shape(.roundedRectangle(12))
    }
}
```

| Color | What it is |
| --- | --- |
| `.text` | what the platform writes words in: dark on a light page, light on a dark one |
| `.accent` | the user's accent, or the application's where the platform lets the user choose none |
| `Color(light: .white, dark: .black)` | one for each theme |
| `Color(hex: 0x5B5BD6)`, `Color(hex: 0x5B5BD6, opacity: 0.5)` | six digits, red, green and blue; from 0, clear, to 1 |
| `Color(red: 91, green: 91, blue: 214)` | the same by numbers from 0 to 255 |
| `Color(parsing: "#5B5BD6")` | from words in a file or an answer: `#RGB`, `#ARGB`, `#RRGGBB`, `#AARRGGBB`; nil for anything else |
| `.cornflowerBlue`, `.firebrick`, `.transparent` | by name; a name keeps one color in both themes |
| `.accent.opacity(0.15)` | any of them, let through |

A color follows the theme by itself wherever it is written, in a style too.
Read `app.info.theme` only where the theme decides something other than a
color. A picture of yours has its dark half as a file, `edit_dark.png` beside
`edit.png` ([Image](../controls/Image.md)).

The application's own accent colors the platform's controls where the user
chooses none, and `nil` gives it back:

```swift
struct BrandAccent: View {
    @Environment(\.application) private var application

    var body: some View {
        Button("Use our color") {
            application.accentColor = Color(light: Color(hex: 0x0066CC), dark: Color(hex: 0x4CC2FF))
        }
    }
}
```

It shows on the Web, on iOS and iPadOS, and on GNOME before 47. On macOS, on
Windows, on Android and on GNOME from 47 the user's own accent is used, so look
at your pages in another color than yours.

To see the other theme while you work, write `application.theme = .dark`
([Application](../controls/Application.md)).

## Materials

A `Material` is what a surface is made of. The same values go into
`.background`, a shape's `.fill`, a `Surface`, `.pageBackground`,
`.barBackground` and `window.background`:

| Material | Written |
| --- | --- |
| a color | `.steelBlue`, or any [color](#theme-values) |
| a gradient along a line | `.linearGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)], from: Point(x: 0, y: 0), to: Point(x: 1, y: 0))`; from top to bottom unless said |
| a gradient from a point | `.radialGradient([…], center: Point(x: 0.3, y: 0.3), radius: 0.8)`; from the middle unless said |
| a blur of what lies behind | `.blur(.thin)`; `.ultraThin` lets the most through, then `.thin`, `.regular`, `.thick`, `.ultraThick` |
| a blur with a color over it | `.blur(.thin.tint(.indigo.opacity(0.15)))` |
| the platform's glass | `.glass(.regular)`, `.glass(.clear)`; `.tint(_:)`, and `.isInteractive(true)` to answer the touch |
| one for each theme | `Material(light: .color(.white), dark: .blur(.regular))`; a `nil` half leaves the platform's own |

A gradient's points and radius are fractions of what is painted, and its stops
run from 0 to 1.

```swift
struct Player: View {
    @State private var playing = false

    var body: some View {
        ZStack {
            Surface(.linearGradient(
                [GradientStop(.cornflowerBlue, 0), GradientStop(.indigo, 1)],
                from: Point(x: 0, y: 0), to: Point(x: 1, y: 1)))

            HStack {
                Text("Nocturne")
                Spacer()
                Button(playing ? "Pause" : "Play") { playing.toggle() }
            }
            .padding(16)
            .background(.blur(.thin))
            .shape(.roundedRectangle(16))
            .margin(16)
            .alignment(vertical: .bottom)
        }
        .height(200)
    }
}
```

**Put a gradient, a blur or glass on a layout or a `Surface`, not on a control
or a text.** There most platforms draw one plain color of it. Where a platform
blurs nothing, a color of the theme stands in, let through as far as the blur
is, so words over it stay readable; which platform draws what is on
[BackgroundElement](../controls/tiers/BackgroundElement.md).

A state of a `Color` animates from one to the next, `.background($color)`; a
state of a `Material` changes at once. A gradient written as a value travels to
another of the same kind with as many stops, and changes at once to any other.

## Control states

Use `.controlState` to change a control's appearance while it is pressed,
hovered, disabled or selected. The control tracks these conditions.
You don't need a separate `@State` for the hover or a handler to undo it.

```swift
@State var isOn = true
@State var locked = false

VStack {
    Toggle("Alarm", isOn: $isOn)
        .kind(.button)
        .isEnabled(!locked)
        .controlState(.on) { $0.background(.accent.opacity(0.2)) }
        .controlState(.hovered) { $0.stroke(.accent) }
        .controlState(.disabled) { $0.opacity(0.5) }
    Toggle("Locked", isOn: $locked)
}
.spacing(8)
```

The alarm starts on. Turn **Locked** on. The alarm keeps its tinted
background and becomes dim. Unlock it and the tint remains.

| State | Active when | On |
| --- | --- | --- |
| `.disabled` | it is off by `.isEnabled(false)`, its own or that of a view holding it | every view |
| `.dragging` | the hand has it by its own [drag](gestures.md#the-hand-on-a-view-itself) | every view |
| `.pressed` | a button is held down, or a press is over a view that hears taps | every view |
| `.hovered` | a pointer is over it: a mouse, a trackpad's, a pen, never a finger alone | every view |
| `.focused` | it has the keyboard | what takes the keyboard |
| `.on`, `.off` | its state says so | a `Toggle` |
| `.normal` | none of the others with a look holds | every view |

A state the control never enters does not compile.

- **All that hold show together.** Where two set one value, the one higher in
  the table wins: a disabled toggle that is on is dimmed and keeps its ground.
- **A state lies over everything else**, a value written on the control and one
  it takes from a state of yours included. `.scale($zoom)` with
  `.controlState(.pressed) { $0.scale(0.94) }` shows 0.94 while held, and
  `$zoom` where it is once let go.
- **On the control and in its style** the same state's values add up, the
  control's winning one by one. You need not repeat the style's.
- **It travels** under the control's `.motionLaw`, there and back.
  `.motionLaw(.none)` makes it at once.
- **A part inside a control** follows its owner:
  `.controlState(.pressed, of: Button.self) { … }`
  ([ControlContent](../controls/ControlContent.md)).
- A state declared while it already holds shows from the next press or hover.

### Hearing a state

A look belongs in `.controlState`, which a style can carry. To do something as
a control enters a state, hear it:

```swift
struct Hold: View {
    @State private var scale = 1.0
    @State private var said = "Hold the button"

    var body: some View {
        VStack {
            Button("Hold") { said = "Done" }
                .scale($scale)
                .onControlStateChanged([.pressed, .normal]) { state in
                    if state == .pressed { said = "Holding" }
                    try $scale.motionChannel?.move(to: state == .pressed ? 0.92 : 1, .eased(.milliseconds(90)))
                }
            Text(said)
        }
        .spacing(12)
    }
}
```

The handler is told the first state in the table that holds, `.normal` when
none does, and never the one the control starts in. With no list it hears
every state the control declares.

## Figures and drawings

| You want | Write |
| --- | --- |
| a block of color, a bar of a chart, round corners each its own | [`Rectangle`](../controls/Rectangle.md) |
| a pill; an oval, a circle, a ring | [`Capsule`](../controls/Capsule.md); [`Ellipse`](../controls/Ellipse.md) |
| a line between two points; a line through many | [`Line`](../controls/Line.md); [`Polyline`](../controls/Polyline.md) |
| a closed figure with straight sides | [`Polygon`](../controls/Polygon.md) |
| an outline made of lines, curves and arcs | [`Path`](../controls/Path.md) |
| one of the platform's signs | `Image(.star)` ([Image](../controls/Image.md)) |
| a gauge, a chart of many parts, a drawing under the hand | [`Canvas`](../controls/Canvas.md) |
| a ground, a card, a line between views | no shape: [a layout's box](../controls/tiers/BorderElement.md), [`Surface`](../controls/Surface.md), [`Separator`](../controls/Separator.md) |

A `PathGeometry` works in both places. A [Path](../controls/Path.md) fits it
into the view's room. [Canvas](../controls/Canvas.md#filling-and-stroking-one-curve)
draws it in local points with `Draw.fillPath` and `Draw.strokePath`.

To bring over a figure from an SVG file, save just the value of its `d`
attribute in a UTF-8 file and run `stateui path import --file mark.d`.
Paste the resulting Swift expression into your code. It keeps the points
and curves. Apply the fill, stroke and transforms separately.

Choose the source of a drawing by what changes. With fixed coordinates
use `Canvas { … }`. With a changing size use `Canvas { size in … }`.
For a series that belongs to the drawing alone, give the canvas its
value and the motion law. A `MotionVector` holds a fixed number of finite
coordinates. Keep their order meaningful across updates.

```swift
struct Temperatures: View {
    @State private var warm = false

    var body: some View {
        VStack {
            if let series = MotionVector<3>(warm ? [7, 8, 6] : [2, 4, 5]) {
                Canvas(value: series) { size, shown in
                    let step = size.width / 3
                    for (i, c) in shown.values.enumerated() {
                        let height = size.height * c / 10
                        Draw.fillColor(.steelBlue)
                        Draw.fillRectangle(x: Double(i) * step, y: size.height - height,
                                           width: step * 0.9, height: height)
                    }
                }
                .height(100)
                .motionLaw(.eased(.milliseconds(560), curve: .sineInOut))
            }
            Button("Other day") { warm.toggle() }
        }
    }
}
```

A new size projects the current temperatures into the new room immediately.
Use [channel samples](../controls/Canvas.md#drawing-a-frame) when a gesture
or a second view shares the animation. A change in the number of hours
needs a new series and a decision about which hours to show.

A canvas can animate the coordinates of a new drawing with the same
sequence of commands and segments. If an engine already produces each
frame, put `.motionLaw(.none)` on the canvas itself. Otherwise the drawing
can lag behind the points you supply. Keep the law on the binding that
the engine samples.

A shape or a canvas? A shape is a view: its fill, its size and its outline
animate from a state, it hears a tap, and it takes a style. A canvas is one
picture, drawn again whole when a state it reads changes. So take shapes for a
few parts that move, and a canvas for many that do not:

```swift
struct Week: View {
    @State private var hours = [3.0, 5, 2, 7, 4]
    @State private var chosen = 0

    var body: some View {
        VStack {
            HStack {
                ForEach(0..<5) { day in
                    Rectangle()
                        .fill(day == chosen ? .accent : .lightGray)
                        .cornerRadius(4)
                        .width(28)
                        .height(hours[day] * 14)
                        .alignment(vertical: .bottom)
                        .accessibilityLabel("Day \(day + 1), \(Int(hours[day])) hours")
                        .motionLaw(.spring(response: .milliseconds(280)))
                        .onTapped { chosen = day }
                }
            }
            .spacing(8)
            .height(110)

            Button("One hour more") { hours[chosen] += 1 }
        }
        .spacing(12)
    }
}
```

A shape has no size of its own along a stack, so one that does not show wants a
`.height`, or a `.fill` or a `.stroke`: it has neither until you say. Outlines,
dashes and what a figure does in a room of another shape are on
[Shape](../controls/tiers/Shape.md) and
[ContentModeElement](../controls/tiers/ContentModeElement.md).
