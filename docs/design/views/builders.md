# Builders

A result builder turns the statements of a closure into what a container
holds, or into one view. StateUI has one for views - a page position takes one
view through it, an `if`/`else` or `switch` keying each branch - one each for
an application's scenes and a scene's windows (`ApplicationBuilder`,
`SceneBuilder`), and one each for
a menu bar's menus, menu entries, toolbar items, text runs, markers, styles
and a canvas's drawing. The view builder also gives every view it collects a
key, but for a view written as a lone statement.

## A builder's label names what it builds

An initializer taking a builder names it by what the closure builds -
`content:` for views (`HStack`, `ViewScope`, `GeometryReader`), `items:` for a
menu's or a toolbar group's entries, `drawing:` for a canvas, `styles:` for a
style sheet - one shape for the API record and the handbook, though a trailing
closure hides it. A modifier takes its builder unnamed, after its own
arguments: `.toolbar(.bottom) { … }`, `.contextMenu { … }`.

## The result says what was written

The view builder keeps the type of what it was given. One statement stays what
it is, so one view is one view. An `if`/`else` is an `Either` of its two
branches - a view where both branches are views - an `if` with no `else` an
optional, several statements `Statements`, and repetition a `ForEach`; a value
held as `any View` goes in as `AnyView(view)`, and a list of them is no
`Views` (below). Everything a container holds is `Views`: every view is one,
and so is each of these. A composed view's `body` and a one-view slot
take a `View`, so two statements or an `if` with no `else` there do not compile,
and neither does `VStack { Button("Save") { save() }.placement(at: .end) }`: a bar's action, a run of text
and a marker each go where they belong; an arrangement of pages compiles there
but is left out, and said once (pages.md). A modifier on a view
gives back a view (`View where Modified: View`), so a chain goes on on
`any View` as on a view of a known type.

The builder has no `buildExpression`. An overload taking `any View` is chosen
for every view and erases it while type-checking stays green, so a value held
as `any View` goes in explicitly, as `AnyView(view)`. A
function returning views is `@ViewBuilder` and `some View`: several `return`s of
different types become an `if`/`else`.

## Every statement records where it stood

Each piece also writes down where a view was written, as its nodes are made
(`Views.nodes`): the statement's number among several, then which branch of an
`if` it came from, then the statement's number inside that branch. A lone
statement adds no number. The segments nest into a path, and `Node.key` carries
that path to the differ.

```text
  VStack {
      Text("Title")                  0
      if signedIn {
          Text("Welcome")            1.some
      }
      if editing {
          TextField($name)            2.if
      } else {
          TextField($nickname)        2.else
      }
  }
```

The differ keys a child by its explicit `.id()` first, then by this path, then
by its position. The path never crosses to a host; it only decides which
element a view is. It is written above as text, and worked as a number
(`PathNumber`, core/identity-and-diffing.md): each segment's own, and a node's
path the segment's number taking the path its views wrote under it - built as
the closure runs, inside out, with no text made.

## Why position is not identity

Flattening loses the shape of the closure. Without the path the differ would
have only the index to go on:

```text
  VStack {
      if signedIn { Text("Welcome") }
      TextField($search)
  }

  signed out:  [TextField]           the field is child 0
  signed in:   [Text, TextField]    child 0 is the Text
```

Matched by index, signing in would match the new Text against the field: a
changed type, so a replaced control, and the search field would lose its
focus, its caret and its scroll on every sign-in and sign-out. With the path
the Text is `0.some` and the field is `1` in both states, so the field is
matched to itself and never moves.

## Two branches are two elements

`if editing { TextField($name) } else { TextField($nickname) }` builds the same
kind of control in both branches. Matched by position they would be one control
that only changes its text, and the caret would stay put across what the author
wrote as a switch between two fields. `2.if` and `2.else` are different
places, so switching branches replaces the control rather than editing it. The
same holds where the branch is a composed view's whole content: the content
root's branch is part of what the element is
([another kind of view](../core/identity-and-diffing.md#another-kind-of-view)).
A `ForEach` row is matched by its identity alone, so an `if`/`else` in its
builder replaces the row only where the two branches are views of different
types.

## No plain for loop

The builders but `StyleBuilder` and `DrawingBuilder` have no `buildArray`, so a plain `for` does not compile in them. A turn of a loop has no identity but its number, and its
number is its position: a collection that gains a row at the top renumbers
every turn below it, and every view would be rebuilt as though it had changed.
`ForEach` is where repetition is written, and it keys each view by its item;
where views are not what is repeated - menu entries, toolbar items, runs, markers -
an array of them stands for the loop: a menu entry, a toolbar item or a
marker matched by its `.id()`, a run by its position.

## ForEach keys are values

`ForEach` writes each item's identity - the item, or the part `id:` names -
into the view as the value itself, and the differ compares it as that value:
`.id(_:)`, a tab, a menu entry and `ForEach` key alike, so one value means one
thing wherever it is given. Two values that describe themselves alike - a
class printing its type's name - are two views; only one value written twice
among siblings is told apart by where it stands, which is said
(core/identity-and-diffing.md, Repeated ids).

An author's own `.id()` on the view wins over the item's.

## Several views from one statement

A statement may produce several views: an array, or a branch holding more than
one statement. Such a statement's segment gets a number of its own under it -
`0.0`, `0.1` - so the views do not all share one path. That inner number is a
position like any other. It does not matter for a `ForEach`, whose views carry
their items' ids, and an id wins over the path; it is why a hand-built array
whose length changes wants `ForEach` instead.

## The path lands on the node

A piece writes its segment onto the nodes its views build (`BuilderPath`), a
composed view's placeholder included, which is where a key has to sit for the
differ to see it; a `ForEach` writes its item's identity as the node's `id`. A
Text, a composed view and an `AnyView` take a segment the same way. A container asks for the nodes in its producer,
so its views are built only when the differ reaches the container.

## Menus collect without keys

`MenuBuilder` collects `MenuEntries`, and its expressions are a menu's entries
alone - a `Button`, a `Toggle` or a `MenuToggle`, a `Menu`, a `Separator`, a
list of any of them - so any other view
in a menu does not compile; what it hands a menu is typed, never a list of
`any`. A list of views written as an array is no `Views` either: a list of
views is a `ForEach` over data, or the statements of a builder. `if` and `if/else` work in a menu, and a plain `for`
does not. It records no path. An entry is matched by its `.id()` and otherwise
by its position, so an `if` whose entry comes and goes re-matches every entry
below it against a different one. An entry standing beside a conditional, and
each of a list of entries that changes, wants an id. `MenuBarBuilder`, `TextSpanBuilder` and `MapMarkerBuilder`
collect one type each - a `Menu`, a `TextSpan`, a `MapMarker` - and
`ToolbarBuilder` a bar's items, each a `ToolbarItem` ([an item given its
place](#an-item-given-its-place)), its room, its search and its
`ToolbarGroup`s, the same way, an array of them standing for a
loop.

## A separator among a menu's entries

A `Separator` written in a menu is the menu's own line. `MenuBuilder` makes a
node of `MenuSeparatorContract` for it and carries over who the separator is -
its `.id()` - and nothing else (`Separator.menuLine`). A menu's line is drawn
by the platform's menu and is no view, so a margin, a handler, a watch, a
reading or a handle written on the separator has nothing to stand on; and
because the line is a node of its own, none of it is registered - no gesture,
no handler, no reading, no pin. `Separator().margin(12)` is still a
`Separator`, so the compiler cannot refuse it: what was left out is said once
(`complain`). `Node.saysOnlyWhoItIs` reads every field an author's modifier
writes, and `SeparatorInMenuTests` holds its list against the node's fields,
so a field a node gains is weighed. A separator hidden for good,
`.isVisible(false)`, is no line at all, and nothing of it is said
(`Separator.hiddenForGood`). One shown by a state is the line holding the
state, which the menu reads as it is described ([a view shown by a state in
another context](#a-view-shown-by-a-state-in-another-context)).

Its complaint is one sentence where a bar's `Text` names what it left out: a
line takes nothing but its id, so whatever was written on it is left out, and
naming each adds nothing the sentence does not say.

A style of `Separator` is about a stack's line and does not reach a menu's,
which is another node type. A line takes no menu key either: the key by which
the entries of joined menus replace one another names a command, and a line is
none (`Differ.prepare`).

## One builder, two bars

A page's `.toolbar` and an inline `Toolbar` both take a `ToolbarBuilder`.
It projects the actions, selections, words and spaces into the native bar
and groups them in reading order. An inline bar uses the same item
semantics as the bar at the foot of a page.

## A spacer on a bar

A `Spacer` written on a bar is the bar's own room. `ToolbarBuilder` makes a
node of `ToolbarSpacerContract` for it, standing in a group of its own as a
lone item does, and carries over who it is - its `.id()` - and the width it
states, the bar's fixed space (`Spacer.barSpace`). A bar draws no view for
it, so what else was written on it is left out and said once, as of a menu's
line. One hidden for good stands nowhere; one shown by a state takes its
group with it, which the bar reads as it is described. A bar takes no
`Separator` - its groups already stand apart - and a `ToolbarGroup` takes no
`Spacer`: its items share one background.

## A view written in another context

A view an author writes where a menu or a bar takes it - a separator among a
menu's entries, words on a bar - stands there as a node of the context's own
kind built fresh for it (`Node.projected(onto:by:)`, its `Projection`). The
walk gives every field of the node one fate, by the context's
`ProjectionRules`: what the made node's contract wears is carried as written;
who the view is - its `.id()` - goes with it; a flag the context follows from
a state is read as the made node is described (`Projection.carry`), so the
host is handed a value and never a state an entry would have to follow
itself; a member's being shown as a value is honored, so false places
nothing. The context decides in three degrees. It refuses only what would
silently break - a handle that would point nowhere, a gesture or a handler of
an event it does not raise, which would never run, a sheet or a popover that
would never show: the item stands nowhere, said by name. It leaves out by
name a facet it cannot draw - a look, a window's role, a context menu on
a toggle in a menu, being enabled on
words nobody acts on - and the command stays. It carries what the made node
has, and being shown from a state, which the made node's holder reads. The
made node is a node of the tree, so what the core runs for any node - a
watched value's change, its creation, its leaving - runs for it; the states a
context's node is in are heard where the context carries them, on a bar's
action, and a menu's entry, in none, refuses a listener. A panel's tool
standing again in its group's `…` hears none of it twice: its lifetime is the
tool's. The caller carries what is its own - a bar's words, a setting's value -
and says what the walk returned. One walk serves every such view, so a field
a node gains has a fate in every context at once: `TextOnABarTests` holds the
walk against the node's fields, and `ProjectionTableTests` holds each degree
in every context against one table.

## A view shown by a state in another context

A view written in a menu or on a bar with `.isVisible($x)` is carried there,
though no menu's entry, bar's item or line wears being visible: the
projection hands the made node the state, and the node holding it - a menu, a
context menu, a button's menu, a bar's group, the bar itself for an item
standing alone, whose group of its own takes the state - reads it as the
differ describes the holder (`Node.readsWhatItsChildrenShow`, run in
`Differ.prepare`). A child the state hides is left out of the holder's
children, so the hosts are handed the holder as if written without it, and a
write describes the holder alone again, no body rebuilt. It is left out first
of everything the holder reads as it is described, before a stack puts its
pages in, so the place it was found at is still its own. Only a child whose
own contract does not wear being visible is read so: a view among views hands
its host the state, which the host follows itself. The later of a value and a
state wins, as for any member. An entry so shown comes and goes as one an
`if` brings: an entry with no id beside it is matched by its place, so an id
keeps each itself ([menus collect without keys](#menus-collect-without-keys)),
and its creation and its leaving are heard each time it comes and goes - a
view among views, hidden, stays. The rule is fenced by the child's own
contract: a node whose contract wears being visible, the library's or an
application's, hands its host the state; a node of no contract is left as it
stands. A panel's tools stand again in its group's `…` holding the states they
are shown by, a line among them too. `ShownByAStateInAContextTests` holds every
holder against the same holder written without the view, through turns of the
state.

## A text on a bar

A `Text` written in a bar's builder is the bar's words, a node of
`ToolbarLabelContract` built fresh for it (`Text.barWords`, on the walk of a
view written in another context), as a separator in
a menu is the menu's line. It carries the text's words, who it is - its
`.id()` - its name for automation, and the look a bar's item wears: the words' color and font, a
background, a border, padding - the members the label's contract wears, read
from it, never listed by hand. A host whose bar is the platform's own marks
them `–`; one that draws its bar itself shows them
([a bar's items in the application's look](../host/pages.md#a-bars-items-in-the-applications-look)).
What a bar's words cannot show - a line limit, letter spacing, a look from a
state - is left out, and said by name, and so are being enabled, which words nobody acts
on do not show, and a context menu, which no press opens there. A behavior no
bar honors - a handler, a handle - refuses
the item: nothing stands on the bar or in its group, and what refused it is
said by name (`BarItem.standingAlone` and `held` give nothing for an item
refused). Being shown given as a value is honored: false places nothing.

Words read from a state - `Text($status)` - are read as the differ describes
the label (`readsWhenDescribed`), the road a bar's toggle takes for its value:
the label is the state's reader, so a write describes the label alone again
and the body declaring the bar is not rebuilt. A state the bar cannot read as
it is described, and a text of runs, which has no words of its own, shows
nothing on a bar, which is said.

An implicit text style stays in page content. The bar preserves
the author type for `.toolbarText` and `.toolbarLabel`. A text has no
picture: words with one are a `Label`.

## Words in a menu

A `Text` written in a menu is the heading of the section it starts - the
words a bar shows of a `Text` there, nobody choosing them (`Text.menuHeading`,
a `MenuHeadingContract` node). Its words come with it, read as the heading is
described where they come from a state; what it says of its look - a font, a
color, spans - is left out by name, and what no menu honors keeps it out. The
host layer makes the section of it (`MenuEntry.sectioned`): a line parts it
from the entries before, and a heading over nothing stands as nothing.

## A label on a bar

A `Label` is a composition among views - its picture beside its words - and on a bar the same bar's words a `Text` is, with its picture
(`Label.barLabel`). What is written on a label lands on its words as its body
takes it among views (`WrittenOnView.landed`), and that text goes through the
text's projection: the bar's label carries what a text's would, leaves out and
refuses what a text's would, and says so of a `Label`. One projection decides
both, so a label and a text on a bar cannot drift apart. The words' look -
their color and font - is the label's own modifiers, written on its words; a
padding, a border and a background are written on the whole label, which on a
bar is the bar's item.

## A label read by what shows it

A label says one thing wherever it stands: words with their font and color, a
picture or none, and the picture's side, square and gap. What shows it reads that
and never a tree of views (`Label+Contexts.swift`):

- among views its body composes it;
- a button, a toggle, a link and a menu take it as their own members
  (`Label.describing`), each value written and each state carried as the control's
  modifiers would, so the host meets the control it always met and makes nothing
  for the label;
- a picker takes the words, the picture and the side of each value
  (`Label.option`);
- a bar takes the words, their look and the picture (`Label.barLabel`).

A closure handed to a control, `label:`, returns one `Label` and is run once, as
the control is made. It is no builder: `if/else` and `switch` answer one label, and
another view, two labels or none do not compile. What is written on the label as
a whole view - its room, its ground, a gesture, who it is, its life - belongs to
nobody where the label is no view, and is left out by name
(`Label.writtenOnTheWhole`).

Where a picture stands and how large - its side, its square and its gap - is the
label's word to a page alone. One button, toggle, link or picker written once
stands on a page, on a bar and in a menu, and the last two stand a picture their
own way, so there the three are passed by in silence (`ProjectionRules.pageLook`):
a complaint would ask the author to write the control twice. Every other look the
context cannot show is left out by name. A picker's options pictured nowhere say
`.nothing`, as a picker of no labels does (`Picker.saysPictures`), so a style's
word on pictures stands over neither.

The members a label says go on the control as it is made, so a modifier written on
the control afterwards stands over them, as any later modifier does. A label
leaves unsaid what its author did: the 6 points it keeps between the two among
views are its composition's, and a control or its style keeps its own.

## A label with no picture

`icon:` has no default: a label says its picture or says it has none, so
`Label(item.title, icon: item.icon)` takes a model's optional picture as it is, and
words that never have one are a `Text`. A label of no picture is a row of its
words alone, whatever is said of the picture's side, square and gap - `.top` would
otherwise center the words in a column of one - and reads no state said for them.
Its words keep who they are as a picture comes and goes.

## A label among views

Among views a `Label` is StateUI's composition, the same on every platform: a
row of its picture and its words, or one over the other where `iconSide` asks
for it. The two carry ids of their own, so a side that turns moves them and
makes neither again. `.automatic` is before the words here: a side nobody
wrote belongs to the place showing the label, which in a picker is the
platform's control ([a picker's options](controls.md#a-pickers-options)). The picture is left to the words for a
screen reader - the words name the label - and stands at the platform's own
size for a glyph, at its own pixels for a file, as an `Image` does, unless
`iconSize` writes the square it is fitted in. Both stand in the row's middle,
the words at their own height - a row made taller by its picture or a
neighbor does not stretch them, which would draw them at its top. The gap
between the two is 6 points unless `iconSpacing` writes another
(`Label.spacing`): a composition
cannot read the gap a platform's button keeps, which differs from host to host,
so the core says one. A label on a bar is the bar's item, laid out by the bar:
`iconSide`, `iconSize` and `iconSpacing` are left out there, by name.

## A button's action

A button is written with its words and its action, the action its last
argument, so a short one trails the initializer on its line:
`Button("Save") { save() }`. An action that runs past that line and is
followed by modifiers would leave the modifiers reading as its tail, so an
example writes it as a function of its own passed as `action:` -
`Button("Restore layout", action: restoreLayout).isEnabled(kept != nil)` - and
a long action with nothing after it, or a short one, stays a trailing closure.
A guard reads every example a reader meets - the handbook's, the ones in `///`
and the Gallery's listings (`DocumentationTests`).

## A button in a menu

A `Button` written in a menu's builder is the menu's command, a node of
`MenuItemContract` built fresh for it (`Button.entry(of:on:)`, on the walk of
a view written in another context) - the patch a `MenuItem` gives, which
`ButtonInAMenuTests` holds spelling by spelling. It carries the button's
words and being enabled - written, or read from a state as the command is
described - who it is, its picture, its keyboard shortcut, its name for
automation, and its handlers with their gates, so a choice runs each once, in
the order written. A command with no words - none, or words from a state a
menu cannot read - stands in no menu, which is said. A role goes by
its case, never its number: destructive stays destructive, normal stays
normal, an unsaid one writes nothing, and a window's role - primary, cancel -
is left out by name, the command staying.

The button's menu and context menu travel in that order. The parent menu
reads their entries' visibility during description. `expandCommand` keeps
the command as a leaf if no extra entry is visible. Otherwise the command's
identity, label, icon and enabled state describe a submenu. Its first entry
retains the command handlers, shortcut and role. A separator precedes each
visible group. A `Menu` owns one set of entries throughout the tree.

The look a page gives a button - a width, a font - is left out, said by
name, and the command stays. The conversion reads a button's node alone, so
anything holding a button's node can make its command; the builder says what
was left out or kept it out, the conversion itself says nothing.

## A button on a bar

A `Button` written in a bar's builder, or in a group there, is the bar's
action, a node of `ToolbarButtonContract` built fresh for it - the same
conversion as a menu's command (`Button.entry(of:on:)`), so its words and
being enabled are read from a state as the action is described, and the
role goes by its case. The hosts are handed the patch a `ToolbarButton`
gives, which `ButtonOnABarTests` holds spelling by spelling, at the top and
at the foot, alone and in a group. On a bar the action also takes what a
bar's item has beyond a menu's entry: the button's own menu - so a split
`Save` keeps its click and its menu - the look a bar's item wears, and the
states it is in - normal, disabled, hovered, pressed - each with the setters
of what it wears. It is heard by its click alone: a handler of a press or of
the pointer, which the platforms' own bars do not raise, keeps it off the bar. A state a bar's action is never in, a setter of what it does not
wear, a page's size and a window's role are left out by name; a handle keeps it
off. Its words or its picture are what
it shows: with neither it stands on no bar, which is said.

## An item given its place

What a bar takes is a `ToolbarItem`: the library's `Button`, `Link`, `Menu`,
`Picker`, `Toggle`, `Text` and `Label`, and an extension's own whose node is a
bar's own element (`NodeType.toolbarItemTypes`, the one list the core and the
hosts read). Any other - a view of the application's own wearing the protocol, an
element of its own contract - no host stands on a bar, so it is said by its type
and kept off; items used twice are a function under `@ToolbarBuilder`. The bar makes
its own of each once, as it is built (`ToolbarItem.onBar`): a `BarItem`, the
bar's node, the group it stands in alone and whether what was written on it
keeps it off. A `SearchField`, a `Spacer` and a `ToolbarGroup` are no items: a
bar takes them, a group on it does not, which its builder's types say.

`.placement` and `.hidesWithSidebar` stand once, on `ToolbarItem`, and give a
`Placed` item: the element as written with its place beside it, which no
stack, view or menu takes. A place asks nothing of the item, a view or none. It
wears each tier the element wears, by one
conditional conformance a tier (`Placed: FontElement where Item:
FontElement`), and hands each modifier to the element, so a member reads the
same said before the place or after (`PlacedShapesTests`). What a view alone
takes - a page's furniture, a gesture, a handle, the keyboard, a place in a
layout - stays the element's before its place (`PlacedTwinsTests` names it).
In a group the place is left out, said once. A tier or a modifier given to an
element owes its line in `Placed.swift`, which that test asks for.

## A menu in another menu or on a bar

A `Menu` is the button opening it: its node is a button holding the menu, with
no action of its own, saying its click opens it, so in a page's content -
whichever way content reaches it, a list, a choice, an erased view, a view's
body - the hosts are handed a button (`MenuAsAViewTests`); in another menu the
opening is passed by, a submenu opening by being one. Its members are a page's
button's but for what would give it a click: no action, no `.menu` of
its own, no role. Its style is a button's, since that is what stands on the
page: `Style<Button>()` dresses it and its key is a `StyleKey<Button>`; there
is no `Style<Menu>`.

In another menu, on the menu bar, in a context menu or in a button's menu,
the button is projected onto a menu one level down (`Menu.entry(of:)`): its
words, its picture, who it is - a menu joining the platform's by that - being
enabled, and the entries its menu holds. Words and being enabled from a state
are read as the submenu is described, so a write describes it alone again and
the host is handed a plain value. A menu on the menu bar shows its words
alone: its picture is left out by name there (`Menu.menuBarMenu`). What a
submenu does not show - a look, a size - is left out by name,
and a handler or a handle keeps it out. Every spelling of a menu in use hands the
hosts the patch it handed them before a menu was a view (`MenuShapesTests`,
recorded from that tree). On a bar a menu is the bar's button opening it,
made by a button's own conversion (`Button.entry(of:on:)`) and said of the
menu written there (`Menu.barProjection`). Its click opens its entries. A
placed menu has no `contextMenu` modifier. On a `Menu` the shared `View`
modifier reports `.unsupportedContext` and leaves the original entries in
place.

## A picker in a menu

A `Picker` written in a menu's builder is one group of its options standing in
that menu - no submenu and no heading - a node of `MenuPickerContract` built
fresh for it (`Picker.menuGroup()`), which wears the picker's choice
(`ChoiceElementContract`): its options, its selection read as the group is
described, and a choice landing on the selection before the picker's own
handlers hear it. The hosts make a row of each option and check the selected
one; two pickers are two groups, a `Separator` between them where the author
wants a line, and a submenu holding a choice is a `Menu` holding the picker.
The group hands the hosts its values' numbers too, as the picker itself does
(`ChoiceElementContract.optionNumbers`, [a number for each
value](../core/identity-and-diffing.md#a-number-for-each-value)): a row of a menu
still open chooses the value it was shown for. The
picker's look, its placeholder and its form are left out by name; a handle,
the list's being open or a handler of an event the group does not raise keeps
it out of the menu, said by name.

## A toggle in a menu or on a bar

A `Toggle` written in a menu's builder is the menu's entry for the setting, a
node of `MenuToggleContract` built fresh for it; on a bar, or in a group of
one, the bar's two-state item, a node of `ToolbarToggleContract`
(`Toggle.entry(on:)`, on the walk of a view written in another context). The
hosts are handed the same patch a `MenuToggle` or a `ToolbarToggle` gives,
which `ToggleInMenusAndBarsTests` holds spelling by spelling. The entry
carries the toggle's words, its value, who it is, being enabled - from a
state too, read as the entry is described, the road every menu's entry
takes - its name for automation and, on a bar, the look a bar's item wears, the states a bar's setting is in
and the key it asks its look by; a form, a tint and a context menu,
which a menu and a bar draw their own way or not at all, are left out by name, and a handle, a gesture or a
handler of an event the entry does not raise keeps it out of the menu and
off the bar, said by name; so do no words.

A toggle's value comes from the tie its node holds to its state
(`Toggle.entry(of:on:)`, from the node alone, which a panel's `…` makes its
entry with too). The entry reads the state through the tie's `current` and
writes a choice through its `write`, which only a tie carried both ways has
(`StateAttachment.write`, set where the state is registered `.inOut`): a state
carried one way is the host's to show, never the user's to turn, so an entry
whose tie can neither read nor write is refused by name (`isOn`) and a panel's
`…` leaves it out. In content the host carries the value both ways; in a
menu or on a bar the entry reads it as it is described - words from a state
too, as a text on a bar reads its own - so a write describes the entry alone again, and a choice
writes the state before the toggle's own handlers hear it - once, where the
state takes it ([an event that changes
nothing](../core/runs.md#an-event-that-changes-nothing)) - and the
application's write is heard by nobody. A choice refused describes the entry again
(`reportedBy`), so what refused it - a model another took the place of - is read
anew and the next choice lands.

## A link in a menu or on a bar

A `Link` written in a menu's builder is the menu's command, a node of
`MenuItemContract`; on a bar or in a bar's group, the
bar's action, a node of `ToolbarButtonContract` (`Link.entry(of:on:)`, on the
walk of a view written in another context). Opening an address is the command's own, so no menu's
entry or bar's item carries an address: the made node's click asks the system
to open it - the application's act `launchAddress`, told without waiting
(`tellAct`), the road a link's own click takes on every host
(`HostActPerformer.open(link:)`) - and then the link's own handlers hear it,
the order a link keeps among views. The address is the one written, or the
one its state holds when the command is chosen, read through the tie's
`current`: the host is handed no state an entry cannot follow. The rest is a
button's, made by the same projection (`Button.entry(of:on:)` of the link's
node without its address): its words and being enabled from a state, read as
it is described; on a bar the states a bar's action is in and its context menu,
which a held press opens; what is left out or keeps it out, each said by name.

## A search field on a bar

A `SearchField` written on a bar - `.toolbar { }`, at either edge, or a
`Toolbar` in content - is that bar's search, a
node of `ToolbarSearchFieldContract` built fresh for it (`SearchField.barProjection()`,
on the walk of a view written in another context), standing in a group of its
own; each host stands it where its platform stands a bar's search. Its text
crosses as it does in content: the made node takes the field's own state
attachment, carried both ways, so typing writes the state once, a program's
write reaches the field in the host's next cycle, and neither describes the
page again - nobody reads the text as the bar is described, which would hand
the field its own words back on every key. A text written as a value is
carried as written. Its placeholder and being enabled come from a state as a
bar's item's do, read as it is described; its submit is heard; its look, its
clear button and the rest of what a field in content takes are left out by
name. Typing heard by an event (`.onTextChanged`), a handle or a gesture keeps
it off the bar, said by name: on a bar what is typed is heard through its
state. When it collapses (`.collapses(_:)`) is the bar's member
(`ToolbarSearchFieldContract.collapses`), which the field carries as it is
written: its bar takes it, and a field described in content leaves it out,
said once. No `ToolbarGroup` takes a search - it is no item of a group.

## Scenes and styles

`SceneBuilder` collects a scene's windows - a `WindowGroup` or a `Window`, in
any number and order, and an `if` for a window only some builds declare; an
unavailable overload with a message of its own refuses a view written where a
window belongs and a scene inside a scene. What a window shows is chosen
inside its view, where an `if` changes what the one window shows while the
platform's window stays where it is. `ApplicationBuilder` collects the
application's scenes in any number and order, a window written there being a
scene of its own; it takes no `if`, and refuses a view.

`StyleBuilder` keeps `buildArray`: a style is filed by its target type or its
key, so there is no identity to lose in a loop, and a sheet may use `for` and
`if` to answer a platform or a form factor. It erases each `Style<Target>` to
an `AnyStyle` as it takes it, the last point at which the target type is
known.
