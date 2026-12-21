# Modifiers

A modifier is how everything but a view's purpose is said: a property, a
handler, a key, an animation rule, a child slot. Every modifier returns a
modified copy, so a view stays a value all the way down.

## A modifier returns a modified copy

Almost every modifier goes through one operation, `modified(_:)`: copy the
node, change one thing, return the copy. There is a single place where a
change is stored, and only that place knows where it goes, which keeps every
modifier working for controls, styles and composed views alike - a composed
view's `modified` answers a `ModifiedContent` (composition.md). The few that
edit a copy directly - `Map.markers`, a style's `basedOn` and `controlState`
among them - do the same thing by hand.

```text
  Text("Total")           Node(Text, properties: [text: "Total"])
    .font(.size(20))       copy, properties[fontSize] = 20
    .onTapped { … }        copy, events[tapped] += handler
    .id("total")           copy, id = "total"
    .contextMenu { … }     copy, children += ContextMenu(...)
```

## One shape

A modifier reads alike wherever it is written, in the editor's hint as much
as in code. A state it borrows is named `state` - `isOn(_ state:)`,
`Text(_ state:)` - whatever the property it carries, since the binding is
the thing handed over. An initializer taking more beside it names each
parameter for what it holds - `Toggle(_ text:isOn:)`, `Link(_ text:address:)` -
as the same parameter is named where it comes as a value: two bindings in
one hint, one of them `state`, say nothing of which is the words and which
the value. A modifier of what carries properties - a control, a
tier, a style, a run of text - gives back `Modified`, which for a control is
the control itself and for a composed view a `ModifiedContent`, so a chain
offers the same modifiers after it as before. The library's own composed
views - a list, a carousel, a custom layout, position dots - give back
themselves: each carries what every view's modifiers wrote on it
(`WrittenOnView`), the placeholder its body is built under, so its own
modifiers and every view's come in any order, as a control's do. The walk
passes that by, as it never meets a `ModifiedContent`'s: what is written on
the view is the differ's to compare, never a reason to build its body anew. What configures itself gives
back `Self`: a composed view's own settings (a carousel's position, a list's
selection), a list's `ItemsSection`, a scene's declaration, and an entry of a menu
or a map that wears no tier (`Menu`, `MapMarker`).
A state only the platform writes - the focus, a web view's history, a
sidebar's place - is handed `into:` (`isFocused(into:)`), the one label that
gives the direction: writing such a state moves nothing, so its spelling
cannot look like a property's two-way `$x`. A reading of what a view shows
takes the same label (`samples(_:into:)`).
`ModifierShapeTests` holds these rules, its list of what configures itself
saying why for each.

## Setting a property

A value modifier writes one property through its contract member:
`setValue(TextContract.maximumLines, 3)`. The member carries the property's
token and its value's type, so a modifier cannot write the wrong type, and the
token is what the patch names. A modifier that writes several things at once -
`onTapped(count:)`, `onSwiped`, `transform` - does it inside one `modified`
closure with `write` and `describe` on the node, because chaining two
modifiers would return `Modified.Modified`, which nothing can promise is
`Modified`.

## A handler runs beside the one before

`addHandler` adds a handler to an event beside any already there, never in its
place. What a described two-way binding leaves behind is itself a handler - it
writes the new text back on every edit - and an `.onTextChanged` written after
it has to run beside it, or the binding would go quietly dead. Every typed
event modifier comes through here with its member's token. The typed event
modifiers live on `ModifiableElement`, so a style is offered none after the
dot, and a style keeps only its values and states (`AnyStyle`), so nothing
else written into its node reaches a control (tiers.md). Each handler passes through its own gate - a policy
given alone is the handler's own - so the second never waits for the first unless both are written with one
shared `Gate` (core/runs.md).

## An event payload that does not read

What arrives is what the contract says or nothing. A payload with a value
missing, one too many, or one of another kind is reported once and does not
reach the handler - but for an optional value at its end, which may be left
out and reads as nil. Gestures follow the same rule: a swipe handler run with
an empty direction set would say a swipe happened with no direction, which no
test of the direction could tell from a real one.

## Slot children

Some modifiers write a child rather than a property: `.contextMenu` appends a
context menu, `.toolbar` a group of actions,
`.bottomView` the view at a page's foot, `.overlays` the views laid
over the window, `.menuBar` the window's menus while the page shows, and
`Map.markers` writes markers. A slot whose view stands in a room of the host's -
the overlays, a bottom view - holds it in a layer, which places it as its values
say: no layout arranges what a slot holds. On an
arrangement the child follows its pages, and the host keeps it apart from
them.
They sit after whatever the view lays out, so the view's own children keep the
positions the differ gave them, and the host finds each by type and leaves it
out of the arrangement. A sheet, a popover, an arrangement's inset and a word
on scroll edges are declarations: each stands by a path of its kind and how
many of its kind came before it on the owner it lands on, so a group of the
bar coming and going before it neither remakes it nor - for a presentation -
closes it ([what an arrangement declares](pages.md#what-an-arrangement-declares)). The slot a `.contextMenu` appended stays last: a
modifier that writes other children - markers - puts them in front of it. A
view has one context menu and a button one menu: written again, each stands
in for the last, a button's kind of menu included, and a text's runs written
after a slot replace only the runs. A control's slots stand in one order
whatever order their modifiers were written in - its content, its menu, its
context menu (`Node.stand(slot:)`) - so either writing is the same patch.

## Motion is per view

`.motionLaw(_:)` says how this view's values animate, and it applies to this view
and not to what is inside it. Nothing in the library reaches down a tree: a
value animating because something four levels up said so is a surprise slow to
find. A whole application is set once, with `application.motionLaw` in its
session.

`.motionLaw(_:_:)` answers for some values only, and the last law naming a value
answers for it, which is what a modifier written later means everywhere. Its
usual use is a view whose shape changes: it takes its new size at once while
its place still animates, since a panel growing out of nothing reads as a
fault and a panel that slides does not. The plan stays in the renderer: its
answers become transitions for changed properties and layout motion for the
children a host arranges.

## Keys are values

`.id(_:)` takes any `Hashable` and keeps the value, as a `ForEach` item, a
navigation route, a tab and a modal sheet do, so one value means one thing
wherever a key is given (builders.md, ForEach keys are values). A key is not a
property and does not go through `setValue`: it travels as the element's
identity, and the host finds and keeps the native control by it.

## A handle is not a key

A handle (`Control<Target>`, `.control(_:)`) is who a view is to an act;
`.id(_:)` is who it is to the differ. The differ pins the handle on the
element as it describes it, so there is nothing to spell and nothing to
collide. A view carrying only a handle is still matched by where it was
written, so a collection's rows keep wanting `.id()`, and the two compose. The
handle is typed by the control it reaches - `Control<WebView>`,
`Control<ItemsView<Int>>` - so the handle and the view agree at compile time
and the handle offers exactly the acts the control has: a list scrolls to an
item of its own identity type, and an identity of another type does not
compile.

## Showing and hiding cross fades

`isVisible` animates rather than blinking a view in and out: a view being
hidden fades to nothing first and goes when it gets there, and one being shown
appears at nothing and fades in. Two views in one place - a tab selected, a
panel swapped - therefore cross-fade. The view stays in the tree the whole
time and is hidden once the fade lands. A view on its way out answers no
input on every host, so a tap during the change reaches what is arriving;
shown again as it fades, it answers again. A view described for the
first time is simply shown or not, since nothing anybody saw is changing, and
`.motionLaw(.none)` makes the property a plain flag again.

## One transform about the center

`.transform(_:)` writes `translationX`, `translationY`, `rotation`, `scaleX` and
`scaleY` from one `ViewTransform`, about the view's own center, so those five
are its to say. The parts apply in the order written, each to what the parts
before it made: a move written before a turn is swung round by it, one written
after is not. `geometryTransform` on a shape is the other transform: it
transforms the geometry, in the shape's own units, before it is drawn.

## Turning out of the screen plane

A turn out of the screen's plane - `rotationX`, `rotationY` - is projected
through a camera each platform chooses for itself, so the same angle is not
the same picture everywhere: one run of cards at one angle is turned away on
one platform, and drawn tilted in the plane and moved on another. A turn that
must look alike everywhere is written as what a turned rectangle looks like: a
scale of `cos(angle)` across the axis it turns about. `ViewTransform.turn`
draws a turn about the vertical axis that way.

## Accessibility and automation

Seven modifiers say what a view is to somebody not looking at it, and they
are two jobs that do not stand in for one another: an identifier for
automation; and a label, a hint, a kind, a value, a heading level, and whether
a screen reader meets the view - skips it alone (`.hidden`) or with everything
in it (`.hiddenWithContents`), one `accessibilityPresence`.

`accessibilityIdentifier` is a handle nothing reads out: a UI test, a script or
an agent driving the application asks the platform's automation for it, where
the alternative is a coordinate read off a picture. It is on
`AutomationElement`, which a view, a toolbar item, a menu entry and a page
arrangement wear, so the button in a page's bar can be named; a text run,
which automation never meets, and a `Style`, which would give every control
it dresses one name, are offered none. It stays stable
across renders and unique on the page: an id that moves with the state is one
nothing can wait for, and two things sharing one leave the driver to guess.

The label, the hint and the heading level are read out by a screen reader and
are no use to a driver, a description being prose that changes with the
user's language. They are a view's alone, on `VisualElementProperties`. A
label on a control that shows its own words replaces them rather than adding to
them, so the ones worth writing are on controls with no words of their own.
Left unsaid, whether a screen reader skips a view is the platform's decision,
which is nearly always right: a view with words is reachable and a plain
container is not.

A kind (`accessibilityRole`) and a value (`accessibilityValue`) are for a
view composed of parts, which no control's own kind and value speak for: a
rating of five pictures is one adjustable thing holding "3 of 5", not five
images. A control is its kind already - a button is one, a switch a toggle -
and says its own value, so the pair is worth writing on a layout. The kinds
are the few every platform's screen reader names alike: a button, a toggle,
something adjustable, a link, an image and words. A platform whose control is
fixed to its own kind says a kind only on a layout StateUI draws, and the
matrix marks the rest `–`.

## A reader's actions

What a user who sees the screen does by a gesture, a swipe or a menu, a
screen-reader user reaches as the view's actions: `accessibilityAction("Delete")`
offers one by its words, and the reader runs its handler. A view made of parts
that says it is adjustable is stepped up and down by the reader - a swipe on a
phone, the reader's keys on a desktop - and `onAccessibilityAdjusted` hears
which way; the kind is what offers the steps, so the pair go together.

An action is words and a handler, the same as a context menu's entry: the
application offers the same thing in both places, never a second meaning in
one. A name stands once on a view, since the reader shows the user the names
and nothing else. The actions and the steps stand where a platform's screen
reader offers its own - VoiceOver and TalkBack; a platform whose reader offers
no action of an application's words is `–` in the matrix, and a view there
offers the same through a control or a menu the user reaches.

## A tooltip

`tooltip` is words for a sighted user with a pointer: what a view does, shown
beside it while the pointer rests there. AppKit's `toolTip`, Android's tooltip
text, WinUI's `ToolTipService`, GTK's tooltip text and the Web's `title` hold
one on any view and show it their own way, after their own delay; Android also
after a long press. UIKit shows a tool tip on the Mac and on visionOS only, so
on an iPhone and an iPad the member is `–`. It is no accessible name: a
control with no words of its own still takes an `accessibilityLabel`, as a
tooltip is not what a screen reader is sure to read.

## Gestures

Gestures belong to every view, so a stack holding a whole row, an Image or a
Text can answer one; a list row can be a view with a tap recognizer rather
than a button disguised as a container. Tap, hold, swipe, pan, pinch, two
fingers turning, pointer, drag and drop are described.

A recognizer is added to the native view when the tree first carries a handler
for it and kept for as long as it does, as a control's own events are
subscribed once, so a render can change what a gesture does without anything
being rebuilt. A recognizer's settings ride with its handler rather than
becoming modifiers of their own: `.onSwiped(directions: .left)` says what it
listens for in the same breath as what it does, and there is no
half-configured recognizer to leave lying about.

Two handlers of one gesture on one view are one recognizer hearing what both
asked, each handler hearing its own: swipe directions add up and each handler
hears the directions it named; file types add up (none is any file) and each
handler is handed the files of its own types. What one recognizer cannot hear
at once - two counts of taps, two touch counts of a pan, two thresholds of a
swipe, two times of a long press - is said, the last asked standing; a pan saying no
touch count keeps the one said, and a long press saying no time the one said.

A drag carries text, the portable payload. A native drag session needs its
payload at once, so the handler that runs as the drag starts cannot decide it.

## Placement is written on the child

Where a view sits in a Grid or a ZStack is written on the child: the
layout asks and the child answers. The modifiers live on `ViewProperties`,
where any view that may find itself in such a layout can reach them - and a
style too, a view's place in a grid being as styleable as its margin.

Each names what its layout asks for, so a reader knows which layout reads
it. A grid asks for a row and a column, words anything else could claim, so
they carry its name - `.gridRow()`, never `.row()`. A ZStack asks for an
area, a word no other layout reads, so `.area()` needs no prefix. The patch
uses the same names, so there is one name from the modifier to the host's
table. A view that says nothing sits at row 0, column 0, spanning one of each,
and in the whole of a ZStack's room.

## Safe area edges

`ignoresSafeArea` takes the set of edges a layout runs under what stands over
its page on - `.all`, `.top`, `[.start, .top]` - and stands clear on the rest;
`.none` is what saying nothing does. What stands over an edge is one answer
whatever it is - the bars, a notch, the keyboard - since no platform keeps a
page clear of one and under another, so the set says only where. It crosses as
one `.enumeration` holding its bits, the start and the end as the layout lays
out, and the host reads them against its layout's direction.

## Environment

`.environment(_:)` provides an object to a view and everything under it,
resolved by type; a nearer one of the same type overrides it for its own
branch. Providing reads no property of the object, so a change in the object
rebuilds the readers below and not the provider, and replacing the object -
writing the `@State` that holds it - rebuilds the branch. Nothing about it
crosses to a host.
