# Styles

A style is the property values every control of a type wears. It is written
with the control's own modifiers and resolved on this side, before any patch
leaves.

## Styles are resolved before the patch

```text
  application.styles = StyleSheet {             a value in the application session
      Style<Text>().font(.size(14))            implicit: every Text
      Style<Text>(.headline).font(.size(32))  keyed: asked for with .style(.headline)
  }

  Text("Welcome").style(.headline)
        │
        ▼  the differ, for every element it builds: styled(_:with:)
  Text with the style's values under its own, and the states of both
        │
        ▼
  the patch: a control with every value already on it; no style crosses
```

Nothing about a style crosses to a host: the differ merges it into the control
it belongs to, so a host receives a control with every value already on it.
There is no style object, no resource lookup, and nothing in a host that has to
know what a style is, which keeps each host small enough to be written again
for another platform. The key a view asks for, `.style(.headline)`, is a
`StyleKey` typed by its control and declared once - one spelling, one style,
and a key of another control's or one misspelled does not compile - which is
written on the node as its name; the differ consumes it and takes it off the
node before the patch, the host having no dictionary to look one up in.

## A style wears the property half

A style is written with the modifiers its control has, chained on the style
itself. It conforms to the property half of its target's tiers and to nothing
else (tiers.md, two halves), so after the dot an author is offered exactly what
a style can carry: `Style<Text>().onTapped { }` and `Style<Text>().id("x")` do
not compile. The conformances are one line per tier and one per control's own
properties, and the modifiers themselves are written once for both.

The style takes its node type from its target, which names it
(`StyleTarget.nodeType`, its contract's), so the target is named once, by the
control itself, and a view made only of something - a list of items, a layout
of the items its arithmetic places - is styled as any other.
`Styling<Target, Scope>` has a phantom scope - the whole style,
`StyleScope.Whole`, or one of its states, `StyleScope.InControlState` - whose one
job is to keep `controlState` and `basedOn`, which only the style itself says,
out of its states: a state cannot hold a state. `Style<Target>` is a typealias
with the scope filled in, since Swift has no default generic arguments. One
generic type rather than a style and a nested state type: every property
surface - the library's and an application's own control's - conforms once,
`extension Styling: RatingBarProperties where Target == RatingBar {}`, for the
style and its states alike.

## Precedence

- A keyed style replaces the implicit one for the type, and a value written on
  the control beats both, one property at a time.
- A key naming no style of its own control falls through to the implicit
  style; two controls' keys spelled alike are two, since the sheet files a
  keyed style by its control's type and its key's name.
- A key the library's own views ask by wears the library's own style
  (`LibraryStyles`), and a style the application files under it stands over
  that one member by member, as a variant's stands over the implicit one:
  what it writes wins, what it leaves is the library's. The application's
  implicit style for that type never reaches it. `StyleSheet.libraryKeys`
  lists them, once. A workspace panel's buttons - its `…` menu
  (`.panelMenu`), its picker (`.panelPicker`), the button of its tabs
  (`.panelTabPicker`), a tool of its header asking for no look of its own
  (`.panelTool`) - are plain on every host: no frame (its line width nought,
  whatever border the native button draws), no background at rest, a faint
  one under the pointer, a little more while pressed, their words and glyphs
  in the platform's words color (`Color.text`) rather than a tint. The button
  of a panel's tabs stands for the shown tab, so its words take that tab's
  font - the font members of `.panelSelectedTabTitle`, the library's or the
  application's - and its picture the shorter side of `.panelTabIcon` as its
  `iconSize`, beneath its own style. The library dims a tab's title by its
  color (`Color.text` let through), not its opacity, so a color the
  application writes there replaces the dimming rather than dimming twice. The panel's ground
  (`Surface`, `.panel`), each tab's box (`Stack`, `.panelTab` and
  `.panelSelectedTab`), its title (`Text`, `.panelTabTitle` and
  `.panelSelectedTabTitle`) and its picture (`Image`, `.panelTabIcon`) wear
  the library's quiet look, so an application's `Style<Text>()` leaves a
  tab's title as the workspace draws it. The tab the panel shows asks by a
  key of its own rather than a state, since a composed tab is no control a
  state rule can reach. The ground under a panel's header (`Surface`,
  `.panelHeader`) has no look of the library's own: beneath its style stands
  the panel's ground - the background of `.panel`, the library's or the
  application's, and nothing of its outline - so an application that files
  `.panel` alone finds the ground under the header the same. The line at that
  ground's foot asks by a key of the library's alone
  (`.panelHeaderEdge`, no public name), its ground the `.panel` stroke's color.
- Two styles under one key, or two implicit ones for one target, are one: the
  last wins, as a second assignment to one dictionary key does.
- `basedOn` is flattened when the sheet is built, against what was written -
  so a style may start from one written below it - and a chain costs a control
  nothing. A chain that comes back round to a style already being flattened
  stops there rather than looping over a mistake there is nowhere to report.

## A style for a variant

A value a control holds of one of its members - a button's role, a picker's
presentation - chooses a style as its type does (`StyleVariant`):
`Style<Button>(role:)` and `Style<Picker>(kind:)` are filed by that
value, not as the implicit style, and the sheet lays each over the implicit
style of its type once it is built - after `basedOn` is flattened, whichever
was written first - so a variant states what it changes and a control finds
one style in one look-up. A control saying nothing of the member holds the
value its member means unsaid - a picker saying none is a menu, a button
saying no role an ordinary one, `.normal`. The value is the control's own,
said where it is written and never by a style: a variant reads only what the
control said, so a style giving it would choose a look no variant follows
(`Style<Picker>().kind(_:)` does not compile). A key asked for
wins over the variant, as it wins over the implicit style, and `.platform`
wears neither. The sheet's sameness reads the variant, or two sheets styling
two roles alike would be one.

## A link's look

A `Link` is a button's node in a link's form, and a style is found by the
form a button stands in, not by its node's type (`Node.styleTarget`): a
button in a link's form wears `Style<Link>()`, its keyed styles and its
states, and a button's implicit style, its role's and its picker-like
variants never reach it - an application's `Style<Button>()` with a
background would otherwise paint every link as a button. A style a control
asks for by its key is found among the styles of the form it stands in alone
(`Node.styleTarget`): a link's key among links', a button's among buttons'.
The trap is a name two keys share - `StyleKey<Link>("quiet")` and
`StyleKey<Button>("quiet")` are two keys, and neither finds the other's
style. A form written apart from the view, through the contract's typed
member, asks among its form's styles, whatever its key's type.
On a bar a link's action asks for its own keyed styles by the name a link's
are filed under (`BarStanding.author`), and wears the bar's look else, as
every action does. `Link` is that name alone: no node has its type.

## Control states

A control state is a named state a control can be in - Normal, Disabled,
Hovered, On - with the property values in force while it is there. A
control declares its states as data: each a name and its values. A state
itself never crosses to a host; the differ resolves the states into the values
the control shows, as it resolves a style. What crosses is what the host does
with them: those values, the ties a state's setter covers
([a state over a binding](#a-state-over-a-binding)), and the handlers of the
facts a declared state follows, `ViewContract.heldChanged` among them.

The two halves of a control meet a state as they meet everything else: a
state's look is the property half - `.controlState`, which a style carries -
and hearing a state is the event half - `.onControlStateChanged`, which a
style cannot. A look set from a handler would reach no style and cost a
build of the body that holds it.

`ControlState<Target>` carries its control type as a phantom, which makes the
list after the dot the states that control actually enters:
`Style<Toggle>().controlState(.on)` compiles and
`Style<Button>().controlState(.on)` does not, because nothing moves a Button
into On, and a state nothing enters is a style that silently does nothing.
For the same reason there is no state by a name of the author's own.

## A state over a binding

A state's setter may name a property a binding carries: `.scale($s)` with
`.controlState(.pressed) { $0.scale(0.94) }`. While the state holds the
control shows the setter - 0.94 - and the binding's channel goes on beneath
it: every other receiver follows the channel, an engine sampling `$s` reads
it, a movement under way is neither cut nor detached, and `stop()` takes the
channel's value into the model. The core names the covered properties with
the ties (`HostDrivenUpdate`: `.replace` with the ties, `.cover` where they
stand) - the setters laid over properties a binding carries on its channel,
Normal's where no other state with values holds: what is laid and what is covered come
from one list (`ControlStateRules.laid`), so a setter never shows without
covering its tie. The update is boxed: a patch is copied on every level of a tree
being mounted, and a field of its own would cost each level its bytes
(`MountStackTests`). The host layer shows each covered property as
described (`MountedElement.plainValue`), the one road every host reads a value
by, so neither a description nor a channel's frame overwrites it; where a host
paints a value at rest, the binding's destination (`destination`) gives way to
the setter too. Only a tie the host animates covers (`.property`); a value the
host sets as it stands - a choice, a flag - is the state's own and shows the
binding. Entering the state the control shows the setter at once, whatever
its motion law; as the state leaves, the control joins the channel's sample
where it stands, as a receiver attaching mid-movement does - nothing blends
either way. A value merely stated beside a binding covers nothing
([a stated value beside a driven one](bindings.md#a-stated-value-beside-a-driven-one)).

## Which state a control is in

A control's states come in one order: Disabled, Dragging, Pressed, Hovered,
Focused, On, Off. The control is in the first of
its declared states that holds, and in Normal, written or not, where none
does; that is the state `.onControlStateChanged` hears. What each follows:

- Disabled: `isEnabled` false - the control's own, or any element's holding
  it, since a disabled branch disables everything in it.
- Dragging: a view the hand holds by its own drag, `.interaction(.drag(…))` -
  from the drag taking it, after its long press where it begins so, until it
  is lifted, taken away or thrown, or the drag leaves it; the host layer says
  so by `ViewContract.heldChanged` where something hears it - a declared state,
  or the author's own `.onEvent` - and to a view that comes to hear it
  mid-drag, as it does: not to one that heard it already
  ([a fact that already holds](#what-the-user-does)).
- Pressed: a button held down; Hovered: a pointer hovering over the control;
  Focused: the keyboard in it ([what the user does](#what-the-user-does)).
- On, Off: `isOn`.

A fact is read as the host shows it: a bound state's value while the state is
carried, the value stated on the control only where no state is bound - a
style states no switch's position, what a control is for being its own ([a stated value beside a driven one](bindings.md#a-stated-value-beside-a-driven-one)).
The walk carries down what each element says of its enablement (`Enablement`),
and the clean walk carries it again from the elements it passes, so a control
deep in a branch hears the branch. What the hand does is the control's own: a
control of another kind made in its place under the same identity - another
type, views of other kinds, a button opening its menu otherwise - starts at
rest, whatever the hand was doing on the one before. A control remade for a
value it is made by, or a property with no host default gone, is known to be
remade only once its states are resolved, and keeps the hand. A fact no
declared state follows any more is forgotten (`ControlActivity.forget`): nothing
tells it now, so a state declared again holds from its next telling.

What the control shows lays the values of every state that holds over its
own, the first in that order winning a value two set: a disabled switch that
is on shows Disabled's values and On's where Disabled sets none. Normal's
values show only where no other state with values holds - a state that sets
nothing, or only a listener names, is heard and never shown
(`ControlStateRules.laid`). Leaving a state is its values
stopping: the control's own come back, and a value only the state set is
cleared to the platform's. The values are ordinary
properties, so they cross under the control's motion: `.motionLaw(.none)`
changes them at once.

A bound value is read as the element is described, which makes the element
that value's reader: the user turning a switch describes that switch again,
and no body - a bound enablement of the branch the same, each control in it
that declares Disabled its reader. A fact is read only where a declared state
follows it: a control with no Disabled reads nothing of a bound `isEnabled`,
which stays the host's alone. A branch stated disabled with no state bound,
or bound to another state than before, describes the views in it again, a
view carried whole included: a carry compares what the branch says of its
enablement by key (`Enablement.Key` - stated off, or the state bound), so a
view inside reads the state bound now.

## What the user does

What a state follows of the user is a contract event the control already
reports: a button's `pressed` and `released`, a view's `pointerEntered` and
`pointerExited`, the `isFocusedChanged` every visual element reports. The
differ hears them with handlers of its own beside the author's, and only
those a declared state follows. What they say is kept in the element's
`ControlActivity` across its builds and read as a state, so a press describes that
element again from what its parent last wrote - the road a theme change takes
- and nothing else.

A state declared while its fact already holds follows it from the fact's
next telling: Pressed declared with the button down, Hovered with the
pointer over the control - nothing keeps a press or a hover to tell it
again - and Dragging on a view that already hears `heldChanged`, an author's
`.onEvent` of it or a Dragging taken off and declared again in one drag: the
host layer tells the held view anew only as it comes to hear the event
([host/interaction.md](../host/interaction.md#a-views-own-press-and-drag)).
The next press, hover or drag shows it.

## Arranging states

`written(_:adding:)` is the one place a list of states is arranged, so a
style and a control put theirs in the same shape: a state written over one of
the same name stands where that one stood, with the second writing's values,
and a new one joins after the rest. What a parent writes on a composed view
lands on what the view builds the same way, over the states its body wrote,
so a chain reads alike whether or not a view stands in its middle.

A listener's names declare states without writing one: the states a control
follows are those it declares and those its listeners name. A listener never
takes another writing's setters, whichever side of a view it stands on.

## States on a control over its style

A state written on a control is written over the state of the same name in its
style, one setter at a time, rather than replacing it - merging being what
every other value here already does. A control that declares `.hovered`
only to hear it keeps whatever its style paints there, and a state that sets
nothing changes nothing, which is why declaring one is safe. A state the
style does not have joins after the style's.

## Hearing a state

`onControlStateChanged` runs after the render in which the control entered a
state, which is where a state can animate rather than only be set: a style's
values change with the render, and a handler can take as long as it likes. It
runs for a state entered, never for the one the control arrives in - first
described, or made again as another kind of control under the same identity -
as `.onChanged` does not. The states it names are declared without values -
followed, never written into the list - so they change nothing of how the
control looks, and only they are heard; naming none hears every state the control declares, and
Normal.

## The sheet

`StyleSheet` keeps every style in writing order, each with what it is based on
already under it. The implicit and keyed maps are places in that one list, not
copies of it, which also lets a test see a style filed twice where a dictionary
would show only the winner. A sheet is a value: two sheets saying the same
thing are the same sheet. The differ compares sheets once per render, only to
decide whether a composed view may still be carried - a sheet is not among a
view's inputs - states included, which are values like the rest.

## Applying a style

`styled(_:with:)` is the one place a style is applied, called by the differ for
every element it builds: after a composed view is unwrapped, since the real
node's type and key decide which style it wears, and before anything is sent.
It runs even with no sheet, because `.style(…)` is consumed there whatever
happens. It asks before it writes: assigning nil to a key a dictionary does not
have still makes the storage unique, so an unguarded removal would copy the
properties of every node in the tree, styled or not.

## What can be styled

Every control in `Views/` is a `StyleTarget`, the ItemsView too, and so is
every item on a bar - a `ToolbarButton`, a `ToolbarToggle`, a
`ToolbarGroup` - the list kept in one place - `StyleTarget.swift` - so it can
be read at a glance and a test can insist on it. A style target is a control
carrying properties, named by its node type (`StyleTarget.nodeType`), which a
style resolves by; how it is made is its initializers', which a style never
calls. A style offers what its target can say of
itself - a view's `VisualElement` half, a bar item's `BarItemElement` and the
tiers it shares with controls - and a state only what its target enters: a
bar item is pointed at, a button on a bar is pressed, a setting is on or off.

## A bar's look

A bar's elements are styled by the kind of view an author places there,
never by the kinds a bar makes of them: an action - a `Button`, a `Menu`, a
`Link`, a `Picker` on a bar - wears the look of the bar's actions,
`Style<Button>(.toolbarButton)`, a setting - a `Toggle` there - the look of
the bar's settings, `Style<Toggle>(.toolbarToggle)`, and a group the look of
the bar's groups, `Style<ToolbarGroup>(.toolbarGroup)`. Words on a bar keep
their bar kind's style (`Style<ToolbarLabel>`): a `Text` and a `Label` both
stand there as one kind (open-questions.md). A role refined for one edge,
`.toolbarButton(.bottom)`, stands over the role
member by member, laid over it once as the sheet is made, as a variant stands
over the implicit style. A keyless `Style<ToolbarGroup>()` dresses no group,
which the sheet says once: a group stands on a bar alone, and its look is its
role's. No type refuses it - an unavailable initializer constrained to the
group loses to the available generic one, which Swift prefers.

Every maker of a bar's element says the kind its author wrote
(`Node.barStanding`) - a button and a menu `Button`, a link `Link`, a picker
`Picker`, a toggle `Toggle` - and `.toolbar` says its bar's edge on every group and item; an
extension's own item of a role's kind, made by no maker, is that role's. The
sheet resolves a bar's element apart from every other node
(`StyleSheet.barStyle`): the platform's own look where it asks for it; else
the style its own key names for its author's kind, said before its place or
after - the projection carries the key (`ProjectionRules.carriesStyle`); else
its role's look at its edge; else its role's. A page's style for a kind -
`Style<Button>()`, a role's variant - never reaches a bar, and a library key
asked there (`.panelTool`) gives the role's. Of a style, a bar's element wears
the members and states its contract has, the rest left out silently
(`BarRole.dressing`); written values left out are said, as a view's are. A
page's button asking for `.toolbarButton` by its key wears it as any key of
`Button` (`BarItemStyleTests`).

## A bar's own buttons

The way back, a sidebar view's sidebar toggle, More and a sheet's close are
buttons a host adds to its bar, no element of the tree. Where a host draws its
bar itself each stands as a lone item does: in the box the look of its bar's
groups gives it - its background and outline - under the look of its bar's
actions, at its bar's edge, states included. The host asks
`BarOwnButtons.look` with that edge as the user moves over one or presses it,
and the answer is the two looks laid out as the differ lays out an element's -
the same order of states, the button's over the group's, the theme picked.

An ItemsView is styled as any control is, though it is generic: every list has
one node type whatever its identities are, so `Style<ItemsView<String>>` is
the style of every list - an `ItemsView([1, 2])` wears it too
(`StyleTests`). Its own layout is a method of the list rather than a property
a style can carry, so a style sets what every view has - its background, its
opacity - and the layout stays the list's own.
