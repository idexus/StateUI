# Identity and diffing

The differ (`Differ`, Differ.swift) walks the tree a render built
against the tree the host holds (`RenderedNode`, RenderedNode.swift) and
packs only the differences into a `HostPatch`. A `Node` is what an author wrote
this render and is thrown away after it; a `RenderedNode` is one element as it
stands on the host, and it persists.

```text
  Node (this render)          RenderedNode (what the host holds)
  type, id, key,         -->  id, type, properties, handler ids, reads,
  properties, events,         views, placeholder, watched values, engines,
  children, placeholders      driven states, children
                  \               /
                   Differ.element
                         |
                         v
                      HostPatch   (sparse: absence means unchanged)
```

## Keys

An element keeps its key, and with it its native control, focus, caret and
scroll position, for as long as it stays in the tree. `Differ.match` tries
three ways to be the same element, in order:

```text
  1  the author's .id()   a name, matched wherever the element moved to;
                          what a collection needs and what ForEach stamps
  2  the builder path     WHERE it was written: which statement, which branch
                          (Node.key); matched wherever it moved to as well
  3  the position         for a node put in by hand, counted among the
                          hand-written siblings only
```

The three never meet: a node identified one way is never matched to an element
identified another, so adding `.id()` to a view replaces its control rather
than quietly adopting the one the path had. The builder path exists because
position is not identity once a closure has an `if`: an `if` that produces one
child in one state and none in the other would otherwise hand the next view
the control, focus and caret of the one that left. Hand-written nodes, such as
a page's appended toolbar group, are matched by position among themselves, so a
conditional beside them does not shift them, nor does a named sibling put in or
taken out by hand - a stack's page before what the stack declares.

An id is who a view is, never what it is drawn as: what a view's presentation
is shared by is its transition id
([a shared presentation](../views/transitions.md#a-shared-presentation)), which
`transitionID(_:)` writes as a number (`ViewContract.transitionID`) and
`.id()`, `ForEach`'s stamp and the identities StateUI gives its own views never
do. Among the same siblings, of one kind, an `.id()` still continues one
element, whatever transition id it wears.

`ElementID` has two namespaces: `.named` preserves a literal string name,
including a structural name StateUI writes; `.numbered` numbers every other
element. An authored value can have either representation. Position matches
only an element with no authored identity, whatever its runtime key looks
like. The root uses the same value equality when it has an authored identity.

An identity is matched as the value it is (`AuthoredIdentity`): the value, and
its hash worked out once as it is written, so siblings are looked up by a
number and two values compared only where their numbers meet. Its
description is used only for diagnostics. A non-string identity receives a
number in traversal order as its element is born; one matched by value keeps
that number. Allocated numbers are never reused, including after removal.
Two values that describe themselves alike are two elements. A name is distinct
among siblings, no further: two parents may each hold an `editor`, a stack
describes one declaration into each of its pages, two lists hold items `1`,
and a scene is keyed by its record as a view is by its id - the key tells
siblings apart, and what reaches one element among many of a name reaches it
by where it stands ([handles](#handles-and-readings-on-an-element)).

## Menu identities

A menu's scoped runtime key identifies its native element. Its authored
identity also joins declarations across page levels, which is a separate
scope. `HostPatch.menuKey` carries that semantic identity: a literal name,
the platform's menu a menu `.joins(_:)`, or a number shared by equal authored
values. The join is an identity no value an application writes is: a
`StandardMenu` given to `.id` is an authored value like any other, and a
menu that joins takes no `.id`.

`MenuKeys` assigns numbers in traversal order. A rendered menu or entry owns
its key object; the lookup book holds only weak references indexed by cached
hashes. Hashes never cross in the patch or determine output order. Dead weak
entries are pruned at the start of a walk, so the book neither retains an
author's id object nor accumulates old identities. A value whose last live
declaration leaves receives a new allocated key when it returns.

The complete menu key accompanies first creation, resync and replacement.
A partial patch omits it. Changing authored identity makes another element;
a replacement with no menu identity starts with no key. The common host
composes menus by this key and interprets the typed standard role directly.

## Another kind of view

A key says where an element stands, not what it is. A function that answers
one view or another - a `switch` returning a page, where no builder records a
branch - puts both in one place under one key. The views composed into an
element are part of what it is: another kind of view there, or the same kind
in another order, replaces the element, as another host type does. The host
makes the control anew, the elements under it are created, and nothing the
view before it watched, wrote or was told carries over - its page, its
`onChanged` readings, its focus; the control state it arrives in is not heard.
A composed view keeps state only from a view of its own kind ([state survives
a rebuild](#state-survives-a-rebuild)).

The branch a composed view's content root was written in is part of it too:
`if editing { TextField(…) } else { TextField(…) }` as a view's `body` is
two elements, as in a container, though the placeholder's key covers the
content root's own path (`Node.branch`, compared with the views' types). The
composed view itself keeps its state across the swap; an `.id()` on the
content root outweighs the branch. A view's type is a key (`typeKey`, made once
a type), and the views are compared key by key and branch by branch, with no
word spelled at a render. A page says what it shows as its branch - its
view's kind, explicit id and branch - so every page is one type
(`StateUI.Page`) and another view there still makes it anew; every window is
one type too (`StateUI.Window`), told by its key, which carries its kind.

Another value of a member that says it remakes its element
([remakes](../contracts/member-facts.md#remakes)) replaces the element too
(`LibraryContracts.remaking`), as a button another kind of control makes does
(`Node.menuOpening`): the host makes its control by the value, from the
first patch it is made with. A link written where a button stood, or a button
where a link stood, replaces the element whatever form either stands in -
an action and an address to open are two meanings, and a host may stand
another native control for each, the page's own link on the Web - while
another address replaces nothing (`Node.holdsAddress`, written or from a
state).

## What a walk keeps

The differ is one object for the life of the renderer. What it keeps between
walks is what no walk can work out again:

```text
  the element and handler counters   never reset (ids are never reused)
  the style sheet                    a clean walk does not read it
  the handler registry               a carried subtree is not walked, and
                                     its handlers must go on working
```

What belongs to one walk is set as it starts: whether it describes every
element, whether the sheet moved, the states written since the host's tree was
built - what the clean walk and the carry decide by - and the environments in
scope, seeded with the standard providers so an application's own
`.environment()` below is nearer. Where an element says nothing of motion, a
value takes the application's answer, or the library's default in a test's
differ. The handlers a walk finds run after it, what left first and innermost
first; the composed views it is inside name a bare container's content in
`debugInfo()`; and the scene it is inside is the one a `@State(sceneKey:)`
claims from.

## The walk's stack

The differ walks the tree by recursion - an element, its children, each
child an element - so every level of the tree holds the walk's frames for
it on the stack until its subtree is done. Those frames are kept SMALL: the
element's work is done in steps that return before its children are walked
(`expand` - its composed views unwrapped or carried, `describePage`,
`prepare` - its description compared and its patch made, `finish`), their
values handed on behind one reference (`ElementWork`), and the children's
matching likewise (`identified`, `arranged`, `ChildMatching`); what stays on
the stack across the recursion is little more than pointers. Every step is
`@inline(never)`, so an optimizer folding it back cannot grow the frame
again. The reason is a debug build, where every local of a function keeps a
slot of its own: one function doing all of an element's work holds some
forty kilobytes a level, and a tablet browser's stack - far less than a
desktop's - overflows some fifteen levels down a WebAssembly Gallery, before
its first frame (`RangeError: Maximum call stack size exceeded`).
`DifferStackTests` holds a level under eight kilobytes.

### A node stays small

A `Node` is copied several times on every level of the walk, so each byte it
gains costs a level that byte many times over: a sixteen-byte closure added
to it once cost a debug level 176 bytes and put Windows over its budget. A
field only a few elements carry stands behind one reference - a split view's
divider drawing and a workspace's arrangement are one `SplitDescription` -
and a new field asks whether every node needs it.

The element walk and expansion live in `Differ+Element.swift`; preparation
and final assembly live in `Differ+Prepare.swift` and `Differ+Finish.swift`.
`ElementWork.swift` owns their shared working values: authored inputs, the
scope entered while expanding them, the prepared registration and patch,
and the result assembled after walking children. Each bounded step completes
before the walk descends into the children.

## Ids are never reused

Element ids and handler ids come from counters that are never reset, not even
by a resync. A stale host control can never be mistaken for a new one that
lands on the same number, and an event arriving late never reaches the wrong
closure.

## An identity that comes back

A view an author identified that leaves and is written again is another
element: its state starts anew and its handlers are new. A host may still
be drawing the one that left
([a view kept as it leaves](../host/tree.md#a-view-kept-as-it-leaves)), and
the new one goes on from how that one is drawn only if the host can tell
they are one view. A name tells it by itself - `.named` is the same id in
every life. Any other identity - a number, a UUID, a list's item - is a
number never given again, so the differ says it (`Departures`):

```text
  a child is dropped         of an identity that is no name, declaring a transition
                             its holder remembers the identity, and the id it is known by
  a child is born            under that holder, of an equal identity
                             a number of its own, as ever; the render names the id the one
                             that left is known by (`HostRender.returnsAs`)
  it leaves again            remembered by that same id, not its own
```

The render carries the table beside the patch - every standing element that
came back, with the id it returns as - and a host reads it as it makes an
element. A patch is copied at every level a host's mount goes down
([the mount's stack](../host/runtime.md#the-mounts-stack)), so a fact one
element in thousands has is not a field of every patch.

The id a line of lives is known by is the one its earliest remembered life
had: a host that never saw a life in between - born and dropped within one
message - still finds the one it keeps. A holder remembers as many as a
window keeps leaving at once (`Transition.keptAtOnce`, which the host
layer's budget reads), the oldest forgotten first, and nothing of a child
that declared no transition, which no host keeps. A holder forgotten
forgets what left it, so one made again - under the same name too - starts
with nothing.

The trap is giving the returning view its old number. The control of that
number is still alive on the host, which is exactly what
[ids never reused](#ids-are-never-reused) rules out.

## Repeated ids

Two siblings written with one value cannot both keep it: the host matches
children by key and one control cannot stand in two places. A fresh automatic
id every render would rebuild the repeat's control, handlers and state each
time. The repeat takes a stable variant instead (`RepeatedIdentity`) - the
value and its occurrence, described as the id, a group separator (`\u{1D}`)
and the number - which is the same key every render and never equals a value
an author writes. The keys StateUI makes for itself - a scene's, a window's -
hold the record separator the same way ([the scene
tree](scenes.md#the-scene-tree)). No identity StateUI makes holds a NUL: GTK
and WinUI hand words to their toolkits as C strings, which end at one. A
repeat is said once.

## State survives a rebuild

A composed view is a value made anew each time the body that writes it is
built, so a `@State` on it comes back as a fresh box holding the initial value. The view is not built when the
tree is written: it goes into the tree as a placeholder (`Node.Composed`)
carrying the view's type, its state boxes and a closure that builds the real
subtree. The differ, on reaching the placeholder, knows the element's key and
whether the same kind of view stood there last render. If it did, the fresh
boxes adopt the old ones' storage (`State.adopt`), and only then is the body
built, so everything it reads sees the surviving values.

Same key, same view type, same state - the rule the differ applies to
controls, one level up. A different view type at the same place starts over,
as a different control type replaces the control. A view a body ends on is
the same view only when every view outside it is too, type and branch: the
other branch of an `if` at a body's root holds a view of the same type, and
starts over as it does inside a stack.

## One value in two places

A view's `@State` and `@Environment` are objects the value holds, so every
copy of one value holds the same boxes and slots, and one value placed twice
puts them at two places. A box shared is a state shared: both places adopt
the one storage, so a write in either shows in both and the box keeps that
storage across renders - two copies of a list, two readouts of one `State`
handed in as a property. A slot is another matter: it resolves to the
nearest provider of the place it stands in, and a handler the body captured
reads it later with no place to ask - so one value under two providers of its
type would have both places read the one filled last, the first place's
button writing the second place's model. The walk records, by the slot, where
it stands - the keys from the root down to its element, as a name is distinct
among siblings alone - and what it resolved to there (`Differ.placed`,
forgotten as a walk begins): a view built places its slots as they resolve
where it stands, and a view standing as it was - carried, or outside the
view a clean walk builds again - places them as they were built (the
`slots` of its `BuiltView`), so every place in the tree is on record in the
tree's order, built or kept. A slot met again at another place, outside
the elements the walk is inside, resolving to another object, refuses the
placing: the second place shows nothing - an anchor of no view - and the
library says so once, naming the type. The tree's order decides, whichever
walk placed the value first: a kept place met after a built one it
disagrees with is built again, from that view, and refused there. Make a
value for each place, where each stands. Under one provider, or none, the
places read the same object and both stand.

A refused place is asked again by every walk, built again from its
placeholder whether or not it read what moved (`RenderedNode.refused`): once
the first place leaves, or comes to the same provider, the second stands.

A view a body holds in a property is one lineage, not two places: the
holder's walk meets the held view's slots under the holder's paths before the
held view's own place does, which stands inside the holder - so a placing
checks the elements the walk is inside (`Differ.standing`, kept by the clean
walk too), not the last claimant alone.

## Paths pair state

`stateParts` walks the view's stored properties once per placeholder with
`Mirror`, and each box comes back under the path the walk reached it by: the
property's name at every level, the builder branch a keyed child came from,
and the type of any view stored along the way. Boxes are paired by path, not
by position. A stored slot that fills between two renders would otherwise
shift every later box by one and hand an untouched counter the count of
another; a path nobody answered last render is a box that starts at its
initial value. The view's type is part of the path because one property can
hold a different view each render, and naming only the property would hand the
newcomer its predecessor's state.

The walk stops at a `Binding` (the storage is its lender's), at a `Node`
(built interface), at an `Equatable` value that owns no state (compared
whole - one that does is read part by part, [below](#a-type-learned-once))
and at any class (a reference keeps itself alive - a handle the view was
handed is one).

### A path is a number

A path is worked as one number (`PathNumber`): the 64-bit FNV-1a hash of its
steps, each step's bytes after a byte no UTF-8 text holds - a property's
label, an element's place in a collection, the key of a view stored there. Two
walks of one view give equal numbers, in every process, and pairing and
comparing them costs a word, so a walk spells nothing. A name is spelled only
where one is shown: the walk's second mode (`partNames`) builds the same paths
with their text beside them, which the differ asks for once a view holds a
state whose storage has no name yet - its first build, not its rebuilds - and
an inspector for the reason a view was built. A state's name is the path
tidied (`BuildScope.readable`): `._count` is `count`.

The place of the element a walk is in is such a path too, asked for by every
view built and every container's content run (`BuildScope.Frame.place`). The
walk carries it (`WalkPath`): a place's number is its parent's a step on, kept
while the walk is inside the parent, so a render works one step an element
however deep the tree is - from the root for each view it is the tree's depth
times its views. A number is worked only as it is asked for: a clean walk passing
elements by works none.

### A type learned once

What a value is to the walk - a box, a slot, a binding, a node, a value
compared whole, an object, or parts a mirror opens - is a matter of its type,
so the walk asks it of the first value of each type it meets and keeps the
answer (`StateParts.kinds`), with the bracketed name a stored view adds to its
path: a value of a type met before is walked with no type name spelled and no
failing casts. An optional and an `AnyHashable` are asked of each value, as a
cast looks through them. The parts - a struct's fields, an enum's payload, a
collection's elements - are read through a mirror, the one reflection every
toolchain the library is built with offers: the standard library's walk of a
struct's fields by key paths is an interface Apple's SDKs do not ship, so a
library calling it builds for no iPhone. A library view standing once an item
of a layout and generic over what it holds names its parts itself
(`WalkedView`: a custom layout's holder): a mirror of a generic type works
its fields' types out at every reading. A view held in an optional is named
on the optional's part (`.header.some(StateUI.Text)`), never on the optional
itself, whose value says what it holds: the paths stand the same whatever
value of a type the process met first. A type that is `Equatable` is compared
whole unless a value of it holds a state, a binding or an environment value
of its own (`ownsState`, learned with its kind): its author's equality
cannot pair those with a predecessor's, so such a view is read part by part
however it compares, and an author's `Equatable` only speeds up a view that
owns none.

### A view built as it was

A composed view keeps its value with its walk (`ViewWalk`), walked at the
first asking. Before its state is adopted, a view whose value lies in memory
byte for byte as its predecessor's takes the predecessor's walk: the same
values, the same objects, the same storage - the predecessor kept, so no
address it held was reused - hence the same inputs and the same boxes, with
no mirror made and nothing to adopt. A value that differs by a byte, a view
owning a state (a fresh box each build) and a predecessor holding anything
that cannot be compared - a closure counts as changed whatever its bytes -
are walked as ever, so what is built and what is carried is decided as the
walk decides it. A layout's icons built again as they were - the same names,
the same flags - are compared at the cost of their bytes.

## Carrying a view

A composed view whose parent ran again is carried - not built, not compared,
not sent, its state and handlers untouched - when all of these hold:

```text
  same view type at the same key          nobody forced this build
  it read nothing that changed            the render is not a resync
  the styles did not move                 no provider above was replaced
  the parent wrote the same things on it  it was built with the same inputs
```

The decision is taken on the outermost view alone; a view made of another is
one element, and the inner view's inputs are the outer body's business. Each
view the element stacks keeps what its own body read: where everything but
the reads holds and only a view inside read what moved - a page whose body is
one stateful list, gallery or layout - the views outside it stand as they
were built, with their state, what they made and the environments they
provided, and the walk builds from that view, from the node that held it.
The outer body is built for a state it read, never for one only a view inside
it read. The controls holding a view are part of what it compares
(`BranchKey`): one disabled by a stated value or enabled as a bound state
says, and a toggle holding it in its content, on or off by a stated value or
as a bound state says - another key describes the views in it again, a bound
state's writes reaching its readers by their reads. A view holding one its
identity scope has shown elsewhere in this walk is not carried either
(`ScopedIdentities.wouldRepeat`): it is built again without that one.

## What a view was built with

`Input` is one stored property as far as the differ can see it, compared the
one way it can be:

```text
  value       by ==, opened on the first value's type
  borrowed    a @Binding by the storage it lends and the part of it
              (PartPath), never by the value in it
  box         a @State by the storage held after adoption
  slot        an @Environment by the object it resolved to
  reference   an object by identity
  parts       a container's count, so collections of different length differ
  opaque      a closure, a built node, anything else: always a change
```

It errs toward building: what it cannot see through it does not assume.

## What the parent wrote

`sameWriting(as:)` compares the placeholder as the parent wrote it, every
field `land` folds onto the view's root and in the same order, beside it in
one file: properties, driven ties, the motion plan, the laws declared for
bindings, the names of the handlers, the watched values, the control states,
what the view says of its page, and the objects `.environment()` provided on
it. What runs as the view comes and goes is compared by count, the closures
being taken fresh by the carry. A read as the element is described is
compared by the one object it reads - the language an `.environment()`
localization speaks - so a view handed the same object is carried with it.
What a carry can neither compare nor take fresh makes the view build as it
always did, written at all: a slot child, an engine, a reading, a program of
the hand, a listener of control states, a handler of a control state's fact,
a closure read as the element is described of no one object, a driven tie
through a conversion.
`AnchorTests` names every field of a node by its road - landed and weighed,
kept on an anchor, or the element's own - so a new one is placed before it
can be carried stale.

A carried view takes the handlers the parent wrote on it afresh, under the ids
it keeps: the parent's closure ran again, so what those handlers captured is
what the parent computed this time. Its body's own handlers of the same event
stand before them and stay, with their runs: the carry replaces only as many
as the parent wrote last time, counted on the kept placeholder, because the
names are compared and the counts are not. What the element hears of a fact
itself - a control state's press, hover, hold or focus - comes after what was
written on it, so a handler the parent writes for one of those events
(`EventKey.controlStateFacts`) refuses the carry, whoever declared the state: a
count from the end would take the fact's handler in its place. A phase the
view says of its page refuses the carry: the page takes its handlers from what
its view built, which a carry builds nothing of. The placeholder is kept fresh for the same reason, so a
later clean walk that builds the view from it runs the newest inputs.

## A view's anchor

A view that keeps no node of its own - a composed view, a `ViewScope`, an
`if/else` a builder made, an `AnyView` - stands for what it builds, and what
it builds may be one branch or another: a flip replaces that root. What is
written on such a view to outlive a branch stands on the view's anchor
instead - an element of no view of its own, made by the first modifier
writing any of:

```text
  .onChanged                  the view watches while it stands
  .onCreated, .onDestroying   the view comes and goes, not its branch
  .onHostEvent                heard while the view stands
  .sheet, .popover            presented by the view: a flip closes nothing
```

The anchor holds the view - its placeholder, or the branch it chose - as its
first child, the sheet and the popover beside it, and a flip replaces that
child alone. It takes the environments provided on the view, so what it
presents sees them. An identity written on the view - before the anchor was
made or after - stays with the view it is written on, so `.id("list")` finds
the list and not its anchor, and the anchor stands under an identity made from
it (`AnchorIdentity`), which matches it among its siblings as they reorder - a key an
arrangement gives a page too, a tab's value or a route (`Node.identify`), which hosts read
off the page and not its anchor. An identity scope keeps the anchor by the author's identity
(`AuthoredIdentity.written`), and the view with it; a split knows a panel by the id it has among
the panels (`placedID`), as two components may give their own views one name; a
branch's own identity stays the branch's. Every modifier written after it lands
through it (`Node.writing`): what outlives a branch on the anchor, the rest -
values, handlers, motion, the laws declared for bindings, engines,
readings, control states, a context menu, what the view says of its page - on
what it holds, once, so a look never waits on an element of no view. A
composed view folds what is written on it onto its body's root the same way,
through an anchor its body stands on (`Node.land`): what an anchor keeps is
one list (`keep(outliving:)`) and what lands is the other. A handle is the
one road apart: a composed view's names its element from the view's own place,
so `land` leaves it there, and an anchor hands its own to what it holds.
What is written on an anchor is judged by the contract of the view it holds
(`Node.writtenContract`), so a member that view takes is neither complained of
nor, an interaction, refused.

An anchor is made only where the view's root may change, which its type tells
(`Node.flips`): an `if/else`, an `AnyView`, a modifier or a composed view over
one of them. A view whose body is a `VStack`, a control or a `ViewScope` of
one view keeps one root while it stands, and what is written on it lands on that
root - no element is added where nothing could be lost. An optional `if` and a
`ForEach` are content alone: no modifier is written on them.

An anchor standing at a page's root is no view of the page: the view it holds
is, and says what it says of the page through it. An anchor tells whether it
builds an arrangement by what it holds. It comes in before what it holds, so
`.onCreated` written on a view runs before its body's own.

## What a carry cannot see

A view's inputs say nothing about the style sheet or about a provider above
replacing its object. The walk therefore suppresses every carry for the one
walk in which the sheet moved, and a composed element keeps a snapshot of the
nearest provided object per type (`RenderedNode.seen`) that a carry compares. Nor can they say what a body
read outside StateUI: the walk a `setNeedsRender()` asked for carries no view
(`buildsEveryView`).

## The clean walk

`Differ.revisit` walks the tree the host holds with no fresh tree to compare
against, and builds again exactly the elements whose reads intersect the
changes. It runs the closure the placeholder captured last render - the
placeholder of the outermost view whose own body read what moved, the views
outside it standing, or of the innermost where only the content it ran or
the values it wears read it - which is correct precisely because the walk got
there: the parent was left alone, so nobody computed newer inputs. A parent that is rebuilt writes fresh
placeholders for its children, and those go through the full `element` path.
A clean walk moves nothing: a child's place among its siblings is its
parent's business. It enters only the elements a write can reach
([a subtree nobody reads](#a-subtree-nobody-reads)).

An element keeps what the clean walk needs to build it without its parent:
a composed view keeps its placeholder, a container keeps its node with the
content still to run, the environment it provided, the scene it is in, and
whether its sizes arrive. A leaf keeps nothing, unless it declares control
states or wears a themed value: then it keeps its authored node, so the clean
walk can resolve them again ([themes](#themes)). Its properties were computed
by an ancestor's closure, and a change to them starts at that ancestor.

An element a composed view returns keeps the node its views made where it
reads something itself: a state it was handed, or what its control states
follow - the user's press, the pointer, a bound enablement - whether the
states are its own or its style's, known once the style is applied. A change
of those starts at the element, and the view that returned it is not built:
a press or a bound `isEnabled` handed on describes the control alone.

## A subtree nobody reads

A walk enters a kept element only where something at or below it can ask for
work. Every element says two things of its subtree (`RenderedNode.readBelow`,
`visitedAlways`):

```text
  the states read at and below it   exactly, as a set, while they are no
                                    more than eight (`SubtreeReads.limit`);
                                    past that, `many`
  whether every walk visits it      it, or something below it, is one of
                                    the three every walk asks again
```

A child whose set holds none of the written states, and which not every walk
visits, stands as it is: the walk does not enter it, pushes nothing for it and
makes no patch of it. A view is asked the same as it is carried, so a parent
built again over carried views enters none that nothing was written below. An
element whose set is `many` is entered, and its children asked one by one.

The set is exact, so the same write enters the same elements on every run and
every machine, and the tally's `visited` (diagnostics.md) is a number a test
asserts. A hashed mask would not give that: nearly every element of a themed
application reads the theme, and a state sharing the theme's bit would enter
nearly all of them, in one launch and not the next.

Three things are visited by every walk, whatever was written, so the path to
each is always entered:

- a view refused its place, asked again
  ([one value in two places](#one-value-in-two-places));
- a view holding an `@Environment` slot: its place goes on record again, in
  the tree's order, for a view built later in the walk to be checked against;
- an identity scope's holder, built again by every walk, and each entry of
  the scope, claimed as the walk reaches it - an entry not reached would be
  parked while it stands on screen.

The summary is said in two places. An element is made in one (`finish`),
which works it out from the element's reads and its children's summaries. Its
reads are fixed for its life, so afterwards only a child can change it, and
children change only as a clean walk writes back the ones it entered: every
element the walk entered a child of says its summary again on the way back
up. All the way up, not at the parent of what was built alone - an element two
levels above a view that came to read another state says so too, or a write
of that state never reaches the view.

## Containers run their own content

A container's content is a deferred `producer` rather than built children. The
author's closure runs when the differ describes that element, not when the
author's line constructs the view. So a closure inside a carried view never
runs, an ancestor's `.environment()` is in scope when it does run, and its
reads land on the container's own element: the one built again when the state
moves. `materialize()` joins the produced content with the slot children a
modifier appended, produced content first.

The content runs inside a build frame, so `debugInfo()` in the container's
braces names the view whose braces they are.

## A resync keeps matching

`describeAll` changes what goes into the patch - every element in full - and
nothing about matching. Keys, state adoption and handler bookkeeping work
exactly as in an ordinary diff; otherwise a resync would reset every `@State`
and leak the whole registry. A complete description compares optional fields
against the host's own default rather than against this side's last render,
because the host receiving it may be a fresh one holding nothing.

## Handlers and their ids

A node carries closures, not ids: building a tree has no business writing to a
registry, and the id a host reports has to outlive the node. The differ
registers each event's closure under an id that belongs to the element and
stays put for as long as it handles that event, so an element the message does
not mention goes on resolving the ids the host already has. Ids are assigned
in event-name order, so two runs of one tree number alike. An event the
element stops handling takes its id with it.

The event map is sent when the set of handled events changed. An empty map is
sent for a continuing element whose last handler went, because there it means
"clear what you had"; for a new element or a resync an empty set is nothing to
say, as a host reads a map a complete message leaves out as none
([A complete message](../host/patches.md#a-complete-message)).

`addHandler` adds a handler beside any the event already has, never instead of
it: what a two-way binding leaves behind is a handler, and a modifier that
replaced it would silently break the binding.

## Properties no longer described

A property the element carried last render and no longer describes is named
in `clearedProperties`, and the host puts that one property back to the
control's default - a modifier that stops being written costs that property,
not the control, its handlers and the state of every view under it. A member
whose facts say it is not `cleared` has no host default to go back to, and
its loss replaces the element instead. A change of node type replaces the
element too.

## Transitions

A property that changed on a continuing element carries a `HostDescribedMotion`
beside its new value: the value is the destination and the host animates the
control to it. An element described for the first time - built, replaced,
resynced or adopted under a new key - has no before to animate from, so the
first frame anyone sees is always the value itself. Nothing is written for a
value with no half way (text, a flag, an enumeration member) or when the
motion resolves to none.

A value taken away - a control state left, whose scale the control never
stated - carries the same transition beside its clearing, by the value it was:
the host knows where the property rests and travels it back there, as it
traveled out from there ([standing values](../host/tree.md#standing-values)).

A transition is the element's own: its motion, or the application's. What
reads the element's frame, or a frame beside it, changes none
([two rectangles](../host/runtime.md#two-rectangles)).

## Layout motion

Where children go is the host's own arithmetic - a placement comes from a
measurement - so it has no property for a transition to ride beside. A layout
that places children, and an element that answered `.motionLaw(_:)` for itself,
say how their children animate in `HostPatch.layoutMotion`.

`.inherited` is what a layout is until told otherwise, on both sides, so a
layout that animates the way the application does says nothing on any message.
What crosses is an override and its going away; the application always says
its own motion once. The lanes say which parts of a child's place animate: a
layout told `.motionLaw(.none, .size)` moves children to new places but gives them
new sizes at once.

## Themes

A value with a half for each theme (`Color(light:dark:)`) stays whole in the
node and is resolved by the differ as the element is built. That read makes
the element the theme's reader, so a theme change builds it again. A leaf
wearing such a value keeps its authored node, the way a container keeps its
content, so the clean walk can resolve it again.

## Watching values

`.onChanged` compares a value with the one the same element carried last
render; nothing about it crosses to the host. Its rules:

```text
  the first render never fires       a view arriving is not a value changing
  values are kept in written order   one slot per modifier, so two watches
                                     never answer for each other
  a different count starts over      a watch under an `if` shifts every slot
  a slot of another type starts over it changed hands
  a composed view's watch stays      written on the view, it stands on the
                                     view's anchor while the view stands -
                                     whichever branch its body shows; a
                                     `ViewScope` is such a view, in place
  handlers run after the walk        a write mid-walk would be cleared
```

A handler that moves the very value it watches is fired again by the walk of
its own write; one that moves it every time is a loop, merged into the message
a few times and then a render per step.

## A number for each value

A picker offers values the hosts never see: they are handed captions, and two
values may share one. A host that keeps a menu open as it was opened needs to know
all the same which value a row was shown for. So each value crosses as a number
(`ValueNumbers`, `Node.valueNumbers`). The differ keeps the values of the element's
last build with their numbers (`RenderedNode.valueNumbers`) and compares by `==`:

- a value that is still offered keeps its number, wherever it stands now;
- a value that came takes a number none had, one that went before included;
- a value offered twice has two numbers, so each row is one.

What stands where it stood at either end is not looked for, so a value put in or
taken out costs a walk of the list and not a search for each. The numbers alone
change where captions stand the same, so two documents of one name that swapped
places still change the patch.

A row is told by the number and the host finds its place among the numbers it holds
now: the user's choice is the value they saw, though others came before it, and none
once it is gone. One number for the whole list refused every row of an open menu as
soon as one printer more was found.

## Created and destroying

`.onCreated` runs once for an element that was not there before - new, or
replacing what stood there - and `.onDestroying` once as it leaves, while its
state and environment still answer. Both run after the walk and before the
message leaves, so what they write is in that message. What leaves runs before
what arrives, innermost first, so what it saves is there for its replacement
to read. `forget` drops the handlers and disarms the engines of everything
under an element that left.

## Engines on an element

An element's engines are registered under numbers it keeps, so a render hands
the newest closure - this render's captures - and its priority to the engine
that already has a number, which moves in the board's order where the priority
changed, ties still by number. A different count is a different set of engines and starts over, as
with watches. An engine that animates a state claims the state's `AnimatingEngine` as it is
armed and lets it go as it is forgotten; one a state refuses stands inert
([an engine that animates](channels.md#an-engine-that-animates)). The
conversions whose results the element wears are worn in the conversions'
graph, every conversion of each chain once, and let go as the element leaves
([the graph of destinations](channels.md#the-graph-of-destinations)). A board that has
forgotten an element's engines, as after a session claimed afresh, gets them
again under fresh numbers, which the element keeps from then on. A replaced
element arms its engines only after the old one is let go, under fresh
numbers: armed first, they would be the very numbers the old element's release
disarms.

## Driven properties

A property driven by a state (`.opacity($fade)`) writes no value into the
node; it registers the state instead. The state's number is issued the first
time anything asks, and properties are walked in name order, so numbers follow
the walk and two runs of one tree number alike. The registration set is sent
whenever it changed, an emptied set included: an element that stops tying a
property has to say so. A registration names the state rather than its number,
which is issued later; it carries the conversion the state is the derived side
of, if it is one, which the element wearing it wears in the graph, and which
of the view's values it is - the property's group, plus a color's.

`.inherited` on a driven state is the application's motion: the differ leaves
it on the state's storage, which applies it at every crossing. No element
showing the state answers it - a channel is every receiver's
([which motion](channels.md#which-motion)). The channels an element follows
with no property - its engines', its readings' - are tied the same way and
told to the host apart (`HostPatch.consumed`).

## Handles and readings on an element

A handle pinned on a view holds where the element stands: the keys from the
root down to it, the key the element settled on last (`Differ.standing` as
the element is described, [pins follow the tree](acts.md#pins-follow-the-tree)).
A key is distinct among siblings alone, so two views named alike under two
parents are two places, each handle reaching its own; the act sends the keys
as its first argument and the host walks them from its root
(`MountedTree.element(for:)`). The content a composed view unwraps to may carry a
handle of its own on its root, which is the same element and one more pin.
A reading asked for with `.samples` is held by the element and keyed by its
target, so a view described again replaces its own reading.

## Merging patches

A render whose handlers wrote state before the message left sends its own
patch followed by the walk of what they wrote, merged into one: the later
patch was computed against the tree the earlier one left, so every element it
names is one the earlier one brought, changed or left standing. A later
`replace` wins whole; an element the message brings arrives at its values
with no transition and nothing cleared; an arranged child list is the whole
list in order, each child merged with what the earlier patch said about it.

A patch is empty - and its parent leaves it out - when it says nothing beyond
naming the element. Every field that tells the host something counts on its
own: a changed interaction or a changed set of followed states as much as a
property, each set only where it differs from what the host holds. A
transition never counts on its own, since it names a property in
`properties`. A changed set of driven states counts, an emptied set included,
because it is the only field that says "untie". `HostRenderTests` names every
field of a patch, so a new one is told before it can be left out.

## Identity across branches

A view's `identityScope(keeping:)` reserves its listed keys for the subtree.
The differ matches those keys against the scope's previous declarations
before reconciling individual parents. A scoped mount has a unique numeric
element ID. Moving it describes its complete subtree at the new location
so its handles, providers and inherited state follow its destination.
The previous parent can disappear in the same update. Ordinary identities
and identities belonging to another scope keep their own matching rules.

The scope creates content on first appearance. A reserved view with no
current declaration lives under the scope's hidden holder, enabled and
reading as the scope does. Its
last declaration carries the providers it had when visible. The holder is walked
last, the outermost view first, and an old declaration gives way: of the views
the scope keeps it holds only those it held on the walk before (`parkingDepth`),
so one shown elsewhere since keeps what that place said of it, and one whose key
was given up is not made again (`Entry.reservations`). Closing it
removes its declaration and its reservation. The normal removal path then
revokes its handlers and releases its mount. A duplicate visible declaration
for a reserved key reports a diagnostic and the first occurrence stands.

A bar's groups and their items are none of a scope's (`Differ.childWork`),
whatever keys they wear: a bar holds its items in native views of its own, so
an item on another bar is another element
([a page's actions](../host/pages.md#a-pages-actions)).
Nor is what the library names itself: a list's entries, by their records; a
page, by a sheet's item, a tab or a route; and what a popover shows for an
item, a layout's holder and a dot (`LibraryIdentity`). Any of them may be
spelled as a view the scope keeps.
