<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# VisualElement

Controls a view's size, appearance, transforms, input and accessibility. A control also needs `FocusElementContract` to take keyboard focus.

```swift
@State var busy = false

Button("Send") { busy = true }
    .isEnabled(!busy)
    .opacity(busy ? 0.5 : 1)
    .width(120)
    .accessibilityHint("Sends the message")
```

## Find it here

| You want | Write |
| --- | --- |
| a size, a least and a most | [`.width`, `.minimumWidth`, `.maximumWidth`](#its-size) |
| it hidden, faded, turned off | [`.isVisible`, `.opacity`, `.isEnabled`](#seen-and-in-reach) |
| the touch to go through it | [`.ignoresInput`](#seen-and-in-reach) |
| it moved, turned, larger, over another | [`.translationX`, `.rotation`, `.scale`, `.zIndex`](#moved-without-moving-the-rest) |
| words for a screen reader, words under the pointer | [`.accessibilityLabel`, `.tooltip`](#for-who-cannot-see-it) |
| a ground, a style, a name for tests | [BackgroundElement](BackgroundElement.md), [StyledElement](StyledElement.md), [AutomationElement](AutomationElement.md) |
| its place, a gesture, a transition | [View](View.md) |

## Its size

Unsaid, a view fills the room its layout gives it, and is as long as what it shows along a stack. A number asks for
a size, and a least and a most hold it:

```swift
@State var width = 160.0

VStack {
    Text("As wide as the state says")
        .width($width)
        .background(.lightGray)
    Text("As wide as the room, and never over 200")
        .maximumWidth(200)
        .background(.lightGray)
    Slider($width).minimum(80).maximum(320)
}
.spacing(12)
```

The layout has the last word: a width it has no room for is held to the room. For words use `.minimumHeight` in
place of `.height`, so that text the user made larger is not cut. How a size, a room and an alignment settle between
them, and what it looks like when they do not, is [how a view gets its
size](../../interface/layout.md#how-a-view-gets-its-size).

## Seen, and in reach

| Written | Is it seen | Keeps its room | Hears the user |
| --- | --- | --- | --- |
| `.isVisible(false)` | no | no | no |
| `.opacity(0)` | no | yes | on some platforms: say `.ignoresInput(true)` too |
| `.isEnabled(false)` | dimmed | yes | no, and the touch stops at it |
| `.ignoresInput(true)` | yes | yes | no, and the touch goes to what is behind |

```swift
struct Hint: View {
    @State private var shown = true
    @State private var name = ""

    var body: some View {
        VStack {
            Text("A name others will see")
                .isVisible($shown)
            TextField($name).placeholder("Name")
            Toggle("Show the hint", isOn: $shown)
        }
        .spacing(8)
    }
}
```

Showing and hiding fade by themselves, and the view keeps its state while hidden. An `if` makes and drops the view
instead, and its state with it ([state follows
identity](../../interface/composition-and-identity.md#state-follows-identity)). A layout that covers a page and
should let the hand through beside its buttons says `.letsInputThrough(true)` ([LayoutElement](LayoutElement.md)).

## Moved, without moving the rest

Translation, rotation and scale change how a view is drawn. Its neighbors keep their places.

```swift
@State var turned = 0.0
@State var raised = 0.0

VStack {
    Rectangle()
        .fill(.cornflowerBlue)
        .width(80)
        .height(80)
        .rotation($turned)
        .translationY($raised)
    Button("Play") {
        turned += 90
        raised = raised == 0 ? -20 : 0
    }
}
.spacing(32)
.motionLaw(.spring(), for: $turned)
.motionLaw(.none, for: $raised)
```

Press **Play**. The square jumps up or down immediately and rotates with a spring.
Both modifiers take bindings, so choose the [motion for each binding](../../concepts/motion-and-channels.md#one-binding-one-movement)
with `for:`. If you write `.rotation(turned)` instead, the stack reads `turned` as it builds. In that case,
put [`.motionLaw(.spring())` on the rectangle](../../concepts/motion-and-channels.md#described-property-motion).

A view rotates and scales around its center by default. `.pivotX` and `.pivotY` set the pivot as fractions
of the view's size. `.zIndex(1)` draws a child above siblings at zero in a grid or a `ZStack`. `.rotationX`
and `.rotationY` tilt the view out of the screen, with a different effect on each platform.

### Several steps in one

`.transform(_:)` takes a chain of steps, each done to what the steps before it made. So the order counts: turned and
then moved, a view goes straight to the right; moved and then turned, it swings round the place it left:

```swift
@State var swung = false

VStack {
    Rectangle()
        .fill(.tomato)
        .width(40)
        .height(40)
        .transform(swung ? .translate(60, 0).rotate(45) : .rotate(45).translate(60, 0))
    Toggle("Move first, then turn", isOn: $swung)
}
.spacing(60)
```

| Step | Does |
| --- | --- |
| `.translate(60, 0)` | moves across and down, in points |
| `.rotate(45)` | turns clockwise, in degrees |
| `.scale(1.2)`, `.scaleX(1.2)`, `.scaleY(1.2)` | sizes both ways, or one |
| `.turn(40)`, `.tilt(40)` | draws it flat as if turned about its upright or its level axis, alike on every platform |
| `.skew(20, 0)` | slants it; a view leaves the slant out, and a shape's `.geometryTransform` draws it |

It stands for `.translationX`, `.translationY`, `.rotation`, `.scaleX` and `.scaleY`, so write the one or the
others. A transform written after one of them takes its place, and the log says so.

## For who cannot see it

A control says its own words and value. A picture, a color and a view made of parts need yours:

```swift
struct Level: View {
    @State private var level = 2

    var body: some View {
        HStack {
            ForEach(1...5) { step in
                Rectangle()
                    .fill(step <= level ? .steelBlue : .lightGray)
                    .width(12)
                    .height(24)
            }
        }
        .spacing(4)
        .accessibilityLabel("Difficulty")
        .accessibilityRole(.adjustable)
        .accessibilityValue("\(level) of 5")
        .onAccessibilityAdjusted { step in level = min(5, max(1, level + (step == .increment ? 1 : -1))) }
    }
}
```

Decoration says `.accessibilityPresence(.hidden)`, a title `.accessibilityHeading(.h1)`, and `.tooltip("…")`
explains under the pointer. [Accessibility](../../interface/accessibility.md) has the whole of it.

## Right to left

Everything turns with the direction of the user's language, and you write nothing for it.
`.layoutDirection(.rightToLeft)` is for a part that must differ, and for looking at a page the other way round
([right to left](../../interface/layout.md#right-to-left)).

## Where platforms differ

- On Android only a layout lets the hand through with `.ignoresInput(true)`. Put a text or a control in a stack that
  says it.
- An iPhone and an iPad show no tooltip.
- A screen reader is told the level of a heading on Windows, GNOME and the Web; elsewhere every level is a heading.
- Actions of your own, `.accessibilityAction`, are offered by VoiceOver and TalkBack alone. A role, a value and
  steps on a view made of parts are not told on GNOME, and steps neither on Windows nor on the Web.
- An Android button is raised, so it is drawn over a flat neighbor whatever `.zIndex` says.

## Its members

Wears: [AutomationElement](AutomationElement.md) · [EnabledElement](EnabledElement.md) · [BackgroundElement](BackgroundElement.md) · [StyledElement](StyledElement.md) · [LanguageElement](LanguageElement.md)

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/VisualElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `accessibilityActionPerformed` | `.accessibilityAction(_:_:)` | `String` | A screen reader performed one of the element's actions (`accessibilityActions`), named by its words. |
| `accessibilityActions` | `.accessibilityAction(_:_:)` | `[String]` | The words of the actions a screen reader offers on the element, in the order it offers them. |
| `accessibilityAdjusted` | `.onAccessibilityAdjusted` | `AccessibilityAdjustment`: `.decrement`, `.increment` | A screen reader stepped the element up or down. |
| `accessibilityHeading` | `.accessibilityHeading(_:)` | `AccessibilityHeadingLevel`: `.h1`, `.h2`, `.h3`, `.h4`, `.h5`, `.h6`, `.h7`, `.h8`, `.h9`, `.none` | How deep a heading the element is, for a user moving by headings. |
| `accessibilityHint` | `.accessibilityHint(_:)` | `String` | What happens when the element is used, said after its label. |
| `accessibilityLabel` | `.accessibilityLabel(_:)` | `String` | What a screen reader says the element is. |
| `accessibilityPresence` | `.accessibilityPresence(_:)` | `AccessibilityPresence`: `.element`, `.hidden`, `.hiddenWithContents` | Whether a screen reader meets the element, and what is inside it. |
| `accessibilityRole` | `.accessibilityRole(_:)` | `AccessibilityRole`: `.adjustable`, `.button`, `.image`, `.link`, `.text`, `.toggle` | What kind of thing a screen reader says the element is, where its own kind does not say it. |
| `accessibilityValue` | `.accessibilityValue(_:)` | `String` | What the element holds, said after its label, where it holds a value its own kind does not say. |
| `height` | `.height(_:)` | `Double` | The height the element asks for. |
| `ignoresInput` | `.ignoresInput(_:)` | `Bool` | Whether input passes through the element to what is under it. |
| `isVisible` | `.isVisible(_:)` | `Bool` | Whether the element is shown. |
| `layoutDirection` | `.layoutDirection(_:)` | `LayoutDirection`: `.inherited`, `.leftToRight`, `.rightToLeft` | Which way the element lays its content out. |
| `maximumHeight` | `.maximumHeight(_:)` | `Double` | The most height the element takes. |
| `maximumWidth` | `.maximumWidth(_:)` | `Double` | The most width the element takes. |
| `minimumHeight` | `.minimumHeight(_:)` | `Double` | The least height the element takes. |
| `minimumWidth` | `.minimumWidth(_:)` | `Double` | The least width the element takes. |
| `opacity` | `.opacity(_:)` | `Double` | How opaque the element is, from 0 to 1. |
| `pivotX` | `.pivotX(_:)` | `Double` | Where across the element it turns and scales about, as a fraction. |
| `pivotY` | `.pivotY(_:)` | `Double` | Where down the element it turns and scales about, as a fraction. |
| `rotation` | `.rotation(_:)` `.transform(_:)` | `Double` | How far the element is turned in the screen's plane, in degrees. |
| `rotationX` | `.rotationX(_:)` | `Double` | How far the element is tipped about its horizontal axis, in degrees. |
| `rotationY` | `.rotationY(_:)` | `Double` | How far the element is turned about its vertical axis, in degrees. |
| `scale` | `.scale(_:)` | `Double` | How much the element is scaled, both ways. |
| `scaleX` | `.transform(_:)` `.scaleX(_:)` | `Double` | How much the element is scaled across. |
| `scaleY` | `.transform(_:)` `.scaleY(_:)` | `Double` | How much the element is scaled down. |
| `tooltip` | `.tooltip(_:)` | `String` | The words the platform shows beside the element while the pointer rests on it. |
| `translationX` | `.transform(_:)` `.translationX(_:)` | `Double` | How far the element is moved across from where its layout put it. |
| `translationY` | `.transform(_:)` `.translationY(_:)` | `Double` | How far the element is moved down from where its layout put it. |
| `width` | `.width(_:)` | `Double` | The width the element asks for. |
| `zIndex` | `.zIndex(_:)` | `Int` | Which of its overlapping siblings in a grid or a ZStack the element is drawn over. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
