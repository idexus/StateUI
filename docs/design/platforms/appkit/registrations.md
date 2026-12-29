# Registrations on AppKit

The AppKit half realizes the element contracts through the core's registry:
how each element's view is made, which of its members the view takes, and
what it reports. `AppKitRegistrations` builds the registry once, one family a
file - indicators, items, maps, web, toggles, values, pickers, fields,
shapes, buttons, pictures, drawing, layouts, presentation - and the members every element
shares. An element no registration answers is still made by `AppKitElement`.

## Shared members

Some members are realized around every view rather than inside a
registration: the room a view is given, how it is drawn and turned, what a
screen reader says about it, and the gestures it answers. They are said with
the contracts' own members, so the compiler refuses a member of the wrong
type, and a member of a tier the element does not wear is refused as it is
registered, and said once - the advantage of declaring shared machinery this
way rather than as a list of names, which would pass both quietly. Each reaches exactly the elements wearing
the contract that declares it, so `LayoutElement`'s members go to the layouts alone.

What every host realizes by the host layer's rules is declared by the layer's
groups ([what every element realizes](../../host/tree.md#what-every-element-realizes)):
the room, the drawing over it, what assistive technology meets, the user's
input, a drag between views and files dropped on a view; the host adds one
call per member of its own. Each member is
declared with the type it carries, so the compiler still refuses a wrong
type, and the registration a tier the element does not wear, where a list of
names would pass both quietly.

## A background

An application control keeps its own layer color until the tree supplies
a background. The host saves that color on the first override and restores
it when the override leaves. An unrelated property change leaves the
control's own drawing intact.

A view's background is its layer's color, a rectangle under its whole frame,
unless its registration takes the background itself
(`drawOwnBackground`): a text field fills its own field, a button its own
face. A button's face is its layer - color,
border, corners - but for an oval, which a layer's corners cannot draw: that
the button draws itself, under its words. A text field given a color drops AppKit's
bezel, which on macOS 26 draws its own ground over any color, and stands in
the bezel's rounded shape, filled with it; one given none keeps the rounded
bezel, with its own ground and its words set in from the edge. A border and a
bezel exclude each other: `isBordered = false` said after `isBezeled = true`
takes the bezel away, leaving bare words on whatever lies behind, so the
border is said first. A search field given a color stands in its bezel's
capsule, filled with it: AppKit's bezel ignores `backgroundColor`, so the
field drops the bezel and its cell sets the magnifier, the words and the
cancel button in as the bezel does, across the middle of its height - and hands
the editor that room, which AppKit lays over a bezel-less field's whole
frame. Each field's
ring, while it holds the keyboard, goes round the shape it stands in
(`drawFocusRingMask`). A text editor has no bezel of its own: its scroller stands
rounded as a field does, borderless, its words set in from the edge.

## What a declaration leaves out

A declaration says what the host does, not what a tier offers:

- `panTouchCount` is recorded partial: the host layer hears a one-finger pan
  only, which only a record with its note can say.
- `ignoresSafeArea` is recorded complete on every layout: the window lays its
  page by it, and the layout family's case that a layout runs under what stands
  over its page where it ignores the safe area proves it on each.
- `background` is taken by the registrations of the controls that have it. A
  background is a partial realization on this host, which only a record with
  its note can say.

## The scroll view

The host makes the scroll view itself: it reports through a user transaction
and asks the host for display frames, and neither is an event of its
contract, so its registration takes the members alone. Its offset is written
only where the tree moved it - see [scrolling](input.md#scrolling).

## An editor a line tall

An editor that does not grow stands a line tall where the tree states no
height, whatever its words hold, and scrolls within that line: its font's
line and the text view's own inset above and below it. A scroll view asks no
height of its own, so it would stand no room at all in a stack. A height the
tree states still wins, and a taller room shows every line it holds.

## An editor's undo

An editor keeps its own undo, as a field's editor does: its text view takes
steps as the user types on the undo its delegate answers, so ⌘Z takes back
typing in the editor holding the keyboard alone. On the window's shared undo
⌘Z in one editor would take back another's typing, whose change AppKit tells
no delegate while that editor does not hold the keyboard - words and state
apart. Undo takes back only what the user typed: a step taken on words the user
did not write would change the program's words. A write from the tree
therefore clears the editor's steps, and so does typing the editor cuts to its
bound, which leaves a step's places behind; a case the editor changes keeps
them. Its steps go with the editor as it leaves and come with it as it is
carried elsewhere in its window. The echo of the user's own typing writes
nothing and clears nothing. An undo reaches the text's state as typing does,
through the text view's change. In a test process no undo tells that change,
and its window does not become key even when asked, so the undo's reach to the
state is walked with ⌘Z out of process.

## A field's outline

A field or an editor the tree outlines or shapes (`stroke`, `lineWidth`,
`shape`) draws it on a layer of its own - the field's view, the editor's
scroll view - the corners as `BoxArithmetic.cornerRadius` rounds the shape at
its size (`AppKitFieldOutline`); a field so outlined, as one filled, lays its
bezel aside and sets its words in as the bezel does. AppKit's search field
draws its own rounded field, which no outline replaces: it takes none.

## A field's selection

A field, a search field and an editor tell the tree their selection through
one piece (`AppKitSelectionTelling`). AppKit says a selection moved to the
delegate of the text that holds it, `textViewDidChangeSelection`: an editor
is its text view's delegate, and a field and a search field are the
delegates of the editor AppKit lends them while they hold the keyboard - as
they already are for its text checking - so each hears it with no observer
of its own. What the tree hears of it is the host layer's rule
([a selection told](../../host/runtime.md#a-selection-told)); the range is
AppKit's UTF-16 units, crossed to characters by the host layer.

The tree's own selection is written inside `ProgramWrite`, which AppKit
answers with the same notice at once - told to nobody. A field nobody edits
has no editor and so no selection: the tree's selection reaches it as it
takes the keyboard, and a driver reads none off it.

## A search field

An AppKit search field on the bar belongs to a native `NSSearchToolbarItem`.
Its button that empties it goes as its cell's cancel button is taken away and
comes back by the cell's own reset (`resetCancelButtonCell`), so the button a
search field shows when nothing is said of it is AppKit's own.

