# Controls

A control is a node of its contract's type and the modifiers written on it.
Each control file holds the control, its own properties protocol, the events
and acts it declares, and the binding twins of its values.

## A control is a node and its modifiers

```text
  public struct Slider: ElementView, TintElement, RangeElement, … {
      public var node: Node                      Node(contract: SliderContract.self)
      init(_ value: Double)                      the purpose value, one-way
      init(_ state: Binding<Double>)             the purpose value, two-way
      func minimum(_:) / maximum(_:)             properties, from the RangeElement tier it wears
      func onValueChanged(_:)                    events, from the tier, through onEvent(member)
  }
  extension Control where Target == Map { … }   a control's acts, through call(member)
```

What gives a control its purpose - a text's words, a picker's options, a
path's outline, an image's source - goes in the initializer; everything else is
a modifier (composition.md, what goes in the initializer). A control's purpose
value, a value or a state, goes in its initializer alone; a picker takes its
values and the state holding the selected one together
(bindings.md, the purpose value is the initializer's).

## Closed vocabularies are numbered here

A closed vocabulary a control uses - `IconSide`, `MapImagery`,
`WebNavigationKind`, `WebNavigationResult` - crosses as an `.enumeration`
whose numbers are the library's own, in declaration order, the rule of
[closed vocabularies](../types/vocabularies.md#written-out-and-appended). A
host translates its toolkit's value onto the member
that means the same. A toolkit's own numbers stay out of it: a toolkit release
free to renumber its enumeration would otherwise make every report read as a
different member, silently. A member a host has no case for arrives as
`.unknown` where the vocabulary has one.

## A color stroke is a solid brush

`stroke(_ value: Color)` is written over the brush form, on a layout as on a
shape, so a layout's outline and a shape's put the same value in the patch for
the same color. A bare
color written out instead would make one property arrive in two shapes and
leave the host carrying a branch to tell them apart.

## Opening a picker

A picker's, a date picker's and a time picker's `isOpen` asks the host to show
or dismiss the list, calendar or clock face; it is a presentation request, not
another selection state. `onOpened` answers the user opening it and not an
`isOpen(true)` write: the tree opening it opens the platform's own and raises
nothing, since an application that opened it from a button of its own already
knows. The user can still close it by choosing, tapping away or pressing
Escape, which `onClosed` reports.

A date picker and a time picker take `textColor` through `TextColorElement`
but have no `text` and no letter spacing: the field shows the formatted value,
which a native picker spaces as it does. The
host does the formatting, where the calendar and the user's locale are, so
month names and a 12- or 24-hour clock come out in the user's own terms. A
picker has no `today` of its own: a page whose limit is the current day asks
the host's clock for it - `try await application.clock.today()`, a
`CalendarDate` - and holds that day in state.

## A picker selects a value

A picker selects one of its values, not a place in its list: `Picker(items,
selection: $value) { caption }` crosses as the values' captions (`options`) and
the selected value's place among them (`selectedIndex`), worked out again at
each build, so the list can change its order and the selection stays the value
it was. A selection the user makes comes back as its place and lands on the
state as the value standing there; a place outside the list changes nothing.
The state is read as the picker is described (`Node.readsWhenDescribed`), so
a selection describes the picker again and not the body that wrote it - the host
cannot carry an application's own value. Nothing is selected
while the state holds nil, or a value the list does not hold, and the
placeholder shows. A value needs only to be `Equatable`; it shows by its
description unless the picker is given a caption.

## A picker's options

An option is the words and the picture its label says. `Picker(items,
selection: $value) { … }` takes a plain closure handed a value, `label:`, that
answers a `String` or a `Label`, one of the two for the whole list - so a value
with no answer, or another view, does not compile. A value with no picture among
others that have one says `icon: nil`. Either answer becomes one written option,
so the two go one road (`PickerOptionWritten`).

The words cross as `options` and the pictures as `icons`, in one order, nothing
for an option with none and no member at all where none has one. A picker reads
what a label says and shows it its own way: whatever else is written on it - a
font, a size for its picture, an opacity - no form of a picker could show alike,
so it is left out by name (`PickerOptionWritten`). Words from a state are read as
the picker is described, as its selection is.

The side a label says its picture stands on crosses as `iconSides`, in the same
order, and not at all while every label leaves it to the platform. `.automatic`
is what the platform's control does in that form - over a tab's words on a phone,
before the words everywhere else - and a host asks for it with the side its control has
(`ShownChoice.side(natural:)`). A control that places its picture itself - a
segment, a tab bar's item - keeps its own side, and the matrix says so.

`shows` is the member a button wears. An option whose picture shows alone keeps
its words for assistive technology, and one with no picture shows its words
whatever is asked for. A control that draws one of the two alone - UIKit's
segment - shows the words where both are asked for (`oneOfTwo`). A list opened
from a field is read: its rows say their words beside their pictures whatever
the closed field shows.

## A picker's kind

`.kind(.menu/.segmented/.radio/.tabBar)` says how a picker offers its values:
the platform's pop-up or drop-down field, a row of segments, a radio button
for each, or the platform's [bar of tabs](../host/pages.md#one-bar-of-tabs)
standing by itself. Each is another control, so another kind makes the picker
anew (`remakes`), and a host makes the one the picker is made with
(`PickerOptions.kind(made:)`). A list opens only from a menu: on
segments, radio buttons and tabs `isOpen` asks for nothing, and `onOpened` and
`onClosed` never come.

Where a platform has no segmented control and makes the segments of radio
buttons - Android - they stand in a row while their own widths fit the room
the picker is given, and one above another where they would not, as the
platform lists a choice of a few: a row that does not fit squeezes its last
option until its words break letter by letter. The host layer decides it from
the row's measure (`PickerSegments.standInARow`); the host measures each
segment at its own width and turns its group.

## A toggle's form

`.kind(.automatic/.switch/.checkbox/.button)` says which control an on/off
setting is: the platform's own, a switch, a box that is ticked, or a button
that stays pressed while it is on. Each is another control, so another kind
makes the toggle anew (`remakes`), keeping its state and its words. Among
views the automatic form is the switch or the box - the one its platform
gives an on/off setting where nothing else is said: the check box on AppKit
and the Web, whose forms tick boxes; the switch on UIKit, Android, WinUI and
GTK, whose settings slide. On a toolbar it is the button, as a toolbar draws
a setting. Both page toolbars and toolbars in content project it to a toolbar item. A host names its own once (`<Host>Realization.platformToggle`),
and makes the control a toggle is made as through
`ToggleForm(made:platform:)`: a host's `switch` over its three forms is
whole - AppKit's `NSButton` `.pushOnPushOff`, UIKit's `UIButton` changing its
selection, Android's `ToggleButton`, WinUI's `ToggleButton`, GTK's
`GtkToggleButton`, the Web's `<button aria-pressed>` the button - and the
automatic form is never one of its cases. A driver reads the form a toggle
stands in as its `kind`, never `.automatic`.

A member one form never has - AppKit's switch takes the accent color, not
a tint - is recorded on that form alone, and the toggle's cell is ☑️
naming it (`docs/design/contracts/dictionary.md`, a form never having a
member).

## A button's form

`ButtonContract.kind` says which control a button is: the platform's button,
or its link - words drawn as the platform draws a link and met as one by
assistive technology, pressed and reached by the keyboard as a button is.
The views write it and no modifier does: a `Button` writes none, the
platform's button, and a `Link` writes `.link`. Each is another control, so
another kind makes the button anew (`remakes`), and so does an address
coming or going - a link written where a button stood
([another kind of view](../core/identity-and-diffing.md#another-kind-of-view)).

The form is a button's whose click is its own. A button opening a menu by
its click or by an arrow beside it is the platform's menu button whatever
kind it says - a toolkit has one control for each, never both - and a menu
a long press opens leaves the form as it is. The rule is the host layer's
(`ButtonForm.form(_:opening:)`): a host asks what a button is made as from
the patch it is made from (`ButtonForm.made`) and makes that control, so
every member a button has stands in either form and none is a form's alone
by design. Where a platform's link lacks one, the host records it on that
form (`.notPlanned(_:where:is:reason:)`), as a toggle's forms do.

A menu's entry and a bar's action stand in their context's own form: the
kind is passed by there, and nothing is said of it.

A button may hold an address (`ButtonContract.address`), which it opens as
it is chosen, before its click is heard: the host layer opens it in one
place for every host (`ButtonForm.address`, `MountedElement.send`), so a
native link is handed none and opens nothing itself. A host knows the
address, and the Web writes it as the link's own, which the browser opens in
a new tab. The kind and the address are two members of one contract, and the
views write them together; the contract's typed member alone writes either
apart - an action in a link's form, a link standing as a button - shapes the
hosts stand and no case proves. To assistive technology a button is what its
form is - a link in a link's form, a button in a button's. A
button in a link's form saying no alignment stands at the start of its slot,
at its words' size - read and clicked on its words, as every platform's
link is (`MountedElement.layoutValues`).

## A search field

A `SearchField` is a control of its own beside a `TextField`: each platform
realizes it with another native control - its search field, with the
magnifier and the button that empties it - so it is another node type
(`SearchFieldContract`), proved member by member in its own cells, with its
own handle (`Control<SearchField>`) and its own style (`Style<SearchField>`).
What a field of one line holds whichever it is - the button that empties it -
is the tier both wear, `TextFieldElementContract`. Whether a field hides its
words is a `TextField`'s alone (`TextFieldContract.isPassword`): no platform's
search field hides what is searched for, and a search field standing in
another control's place while it did would be no search field. A search field
written under the id a text field stood under is another node type, so it is
made anew as another kind of view is
([another kind of view](../core/identity-and-diffing.md#another-kind-of-view)):
its handlers and its pin go with the old one.

## Where a map opens

Where a map opens belongs in its initializer rather than in an act from
`.onCreated`: a region given there is kept by the host and applied once the
platform's map is ready, while the act lands an instant after the native map
exists and the platform's own opening region overwrites it. Moving a map that
is already up is the act `moveToRegion`.

A marker, a map, a web page and a navigation report what happened; handlers on
them observe. A handler runs a boundary away, after the platform has already
decided: a marker's tap handler cannot keep the callout shut, and a web view's
`onNavigating` cannot cancel the navigation - a page that must not be left is a
page not navigated to.

## Web view

What a web view is told to do is an act - `goBack()`, `reload()`,
`evaluateJavaScript(_:)` - because a description has no control to call a
method on; what it reports travels the other way, into a binding
(`.canGoBack(into: $hasBack)`). Its source crosses as its kind and then what it is
made of: an address as the kind and the address, a document as the kind, the
document and its base address or nothing - three values whether or not there
is a base address, so the host reads the same places every time and never tells
the two apart by shape. WebView2 does not tell a step back from one forward, so
a step through the history the program did not ask for reports `.unknown`
there: an ordinary answer, not a fault. WebKitGTK tells only that a step went
through the history, and its backend reads which way from where it lands -
back where the address stands on the way back, else forward
(`WebHistoryWays.step`).

## Canvas and path

A canvas drawing travels as data - its canvas calls, in order - because an
object with a draw method is the one thing the boundary cannot carry; the host
replays the calls on the platform's own canvas. A drawing reading a state is
described again when the state changes, and so redrawn.

A path's outline crosses as SVG path text, and a parser shared by the hosts
normalizes it to absolute moves, lines, curves, arcs and closes before each
toolkit draws that closed set, so the grammar accepted is not any one
platform's. A toolkit with no SVG arc draws each as the cubic Bézier segments
the shared parser works out, a quarter turn at most each, so an arc bends the
same on every host. The arithmetic works in the radii's own units, so no size
of radius overflows it: radii too small to reach are scaled up until the arc
just does. The short way round an arc whose radii stand past a billion times
its chord is drawn as its chord, flatter than any display shows; the long way
is the whole ellipse less that chord, its center worked from the chord's
direction rather than divided by a length a double barely holds, so a host
fitting the shape to its room draws the ellipse. An arc no double could draw
is drawn as its chord. A path ending on a command, or inside a command's
numbers, is rejected whole.

## Text runs

A `TextSpan` is one run of text inside a Text, with its own color, size and
weight; text in two colors is two runs. It is named `TextSpan` rather than
`Span` because the standard library's `Span<Element>` is in scope in every file
without an import: an application writing `Span("…")` would get "no exact
matches in call to initializer", and a plain `[Span]` "reference to generic
type 'Span' requires arguments". The node in the patch is `TextSpan` all the same,
the vocabulary's name for a run.

A run is a type of its own rather than a `Text` because it is no view: it has
no line, no place, no id and nothing assistive technology meets, so the
compiler refuses on a run what no host could honor - a line's height, a
margin, a gesture, a name for automation. What it offers is what each host
draws over a run's letters. Words from a state, `TextSpan($status)`, are read
as the run is described (`readsWhenDescribed`): the run is the state's reader,
a write describes that run alone again, and the host receives the patch a
rebuild changing the run's words sends - the text, its runs and the one run
with its new words. `TextSpan($status)` carries no state to the host.

## Images

An image's source is a file among the application's resources, a platform's
icon (a member of `ImageSource`, `.share`) or bytes in memory (`.bytes(_:)`) - never an
address: a name that looks like a url is looked for among the resources like
any other and is not found. Artwork kept as an SVG is asked for by its PNG
name. A source with a half for each theme carries both halves to the differ,
which picks the one the theme asks for as it builds the view, so a theme change
builds again only the views wearing a pair. An `Image` has no padding: a
modifier that compiles into nothing is worse than no modifier. Whether an
animated picture runs is a property rather than an act, so a paused animation
is a state the tree describes and a rebuild cannot lose.

## Items that are not views

A menu, a menu entry, a separator, a toolbar item and a map marker are elements
but not views: each has a caption, a picture or a point and something to run,
and no layout of its own. Of the modifiers a view has they take only `.id()`,
and `.accessibilityIdentifier` on a menu entry or a toolbar item; they belong
in one place - a page's toolbar, a menu, a map - and are matched there by
their `.id()` or their position.

## A button's menu

`Button.menu { … }` writes a slot, `ButtonMenu`, after the button's children,
holding what a menu holds; written again it stands in for the last. How the
menu opens (`MenuOpening`) follows from the menu and the opening
the patch says (`ButtonMenuElement.menuOpening`) - never from whether a click
is heard:

- no menu: a button;
- unsaid - what `.menu` writes: a split button, its click its own action, its
  arrow a part of its own opening the menu;
- a held press, on a bar alone: a bar's button's context menu, its click its
  own and no arrow (`Button.entry(of:on:)` makes it of the context menu); in a
  page's content a button's context menu stays its context menu;
- the click, which a `Menu` says and nothing else can - the opening's type is
  the hosts' alone: the click opens the menu, and an arrow pointing down says so
  unless `.showsMenuArrow(false)` takes it away - never an arrow up and down,
  which says a choice of values, as a picker's.

Each toolkit makes a control of its own of each - GTK's menu button and
libadwaita's split button; WinUI's DropDownButton, a Button with a flyout, its
SplitButton - and a control is made once, so the differ makes a button opening
its menu otherwise, or showing its arrow otherwise, again
(`Node+ButtonMenu.swift`, `remakes`), and a host reads how it opens from the
patch the element is made from (`ButtonMenu.opening(made:)`). Where a toolkit
draws no split button - UIKit, Android, the browser - or its menu buttons take
no style - AppKit's - the host gives its own button the arrow. A button's
context menu opens as the platform opens one - the mouse's other button, a
finger or a pen held still - and on AppKit and GTK a held mouse button opens a
page's button's too, as their buttons open a held menu
(`ButtonMenu.opensContextMenuHeld`). A split button offers its context menu
beside its own: the button's menu is its arrow's, the context menu the view's.
A screen reader reaches no part of a press, so every split on a page offers
its arrow to a reader by a road of its own: a button met beside the button
where the platform meets a split as two, an action of the button's where it
meets one - named, where the host draws the arrow, by the platform's word for
more (`ButtonMenu.arrowWords`); a toolkit's own split names its arrow itself.
It stands beside the reader's ask for a menu, which a context menu takes where
the button holds one.

## A control's own content

A control's content is written in its initializer, after what the control is
for - `Button("…") { action } content: { … }`, `Toggle("…", isOn: $x) { … }`,
`Link("…", address: "…") { … }`: content is what the control is built of, as
a container's children and a menu's entries are, and no modifier writes it.
The initializer writes a slot, `ControlContent`, after the control's
children, holding the views it shows in place of its words and picture
(`Node.stand(content:)`). The slot holds its builder and runs it where the
differ describes it (`ControlContentSlot`), so a button written in a menu or
on a bar never makes its content: there the projection leaves the slot out by
name, `content`, and the entry shows the button's words and picture
(`Projection`).

The content is a builder as any other and is handed nothing. The control's
words are the author's own value or state, shown in the content by a text as
anywhere - `Text("My account")`, `Text($title)` - and a text of the state the
control's words are carried from follows it as the control's name does, with
no content made again. The trap: the name and the words shown are two
writings, the author's to keep alike - a content may show other words on
purpose, and a row used twice is a view taking its words once.

A button's first closure is its action, whatever it holds, and no
initializer takes content without one. A view written where the action goes
- `Button("Open") { Text("Open") }` - is an action whose result is unused,
the compiler's own warning; a content with no action is refused, the action
missing. The trap an initializer catching content there would set: the
builder builds no views from an empty closure, so it would win every empty
action `{}`. What the compiler says is proved outside the tree, where a
warning breaks no build. A toggle's and a link's content follows their
words: a toggle of no words takes none.

The control keeps everything that makes it one: its action, its name to
assistive technology - the words of its initializer - its frame, padding,
focus and press. The differ says so on each view it stands in the slot: deaf
to the hand (`ignoresInput`), which reaches the control behind it, and out of
a screen reader's way with all it holds (`accessibilityPresence`), which
meets the control alone. The hand on a disabled control's content is the
hand on the disabled control: nothing turns and nothing opens. What the tree says of the control's words - their
font, their spacing, their color - is its words' alone: the same words in
its content and on the page beside it look the same on every host, whatever
a toolkit hands down from a control to what stands in it. A toolkit's own
color for a control's role or state - a suggested action's, a pressed or
disabled button's - is its look, and may reach the content as it reaches
the words. A control holding content says it shows it
(`ControlContentElement.showsContent`), written by the differ where the slot
stands, never by the author: where a toolkit's button holds words alone a
host stands another native control for one holding views, so the control is
made anew as content comes or goes (`remakes`).

Content holds passive views: words, pictures, shapes, room, what shows
progress and the layouts holding them (`ControlContentRules.passive`). A view
that takes input itself - a control, a view hearing a gesture, words the user
selects, a view with a menu of its own - is left out alone, said once by its
name, where the walk meets it, whichever view made it; the rest of the
content stands and the control works. The trap: refusing the whole content
would have the view tell the control holding it, which is described before
it, within the same render - and a state written while the differ walks
joins no message.

A `Menu` holds no content: its face is its words and its picture, and what
its closure lists is what it opens. A button with an action of its own keeps
its `.menu` apart beside its content. A host may stand another native control
for a button holding a menu, so every case of a control's content runs for a
button and a split (`ContentHolder`). No road writes content on a button
whose click opens its menu, and no host holds code of that pair's own: the
arrow saying a click opens a menu is every menu button's, placed after what
the button shows.

## A part in its control's state

A view in a control's content says how it looks while that control is in a
state: `.controlState(.pressed, of: Button.self) { … }`, on the view or in
its style (`DeclaredState.owner`). The owner is the nearest control of that
kind holding the view in its content, found by its node type; with none, the
rule is left out and said once. `of:` takes a kind of control that can hold
content (`ControlContentElement`): any other does not compile. The kind says
the node type that owns its content (`contentOwner`): a button's own, and a
link's its button's, so `of: Link.self` and `of: Button.self` declare one
state of one owner.

A control holding content hears what its parts may follow - the press, the
pointer, the keyboard (`ControlStateRules.followedByParts`) - whether or not
a part follows any: it is described before its content, so nothing in the
content can ask it to. The walk carries the controls whose content holds the
element it describes (`Differ.owners`), entered at the slot as an element's
enablement is entered, and a part reads its owner's activity
(`ControlActivity`) as it is described. The part alone is that activity's
reader: a press describes the part again and nothing else - not the control,
not the content. A control a drag may take hears the hand taking it too, for
a part following its `.dragging`. An owner's activity is its own for as long
as it stands - made anew only with the control, whose content is then built
again - so a view carried whole reads the same owner it read.

A part's own states lie over its owner's: where both set a value, its own
wins. A disabled owner is what the control and everything holding it say of
its enablement, read as the control's own state reads it. A toggle owner's `.on`
and `.off` are its value as the host shows it - a state bound to it first,
else the value stated (`ControlOwner.Setting`), the part that reads a bound
state being its reader. A value stated anew by the body holding the toggle,
or another state bound to it, is part of what a view carried whole in the
content compares (`BranchKey`), so a part inside a carried view follows it
too. No host reports a toggle's or a link's press: a part following it is
said once, and never laid; the pointer over either is reported on every host. A control showing content with
neither words nor a label is said once: a reader meets the control alone. A
link holding content keeps its address and its one opening; its words, as
they change, name it and are never written over the content - a host whose
link writes its words as its label or its text stands them as its name
alone.
