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
the contract that declares it, so `Layout`'s members go to the layouts alone.

What every host realizes by the host layer's rules is declared by the layer's
groups ([what every element realizes](../../host/tree.md#what-every-element-realizes)):
the room, the drawing over it, what assistive technology meets, the user's
input, a drag between views and files dropped on a view; the host adds one
call per member of its own. Each member is
declared with the type it carries, so the compiler still refuses a wrong
type, and the registration a tier the element does not wear, where a list of
names would pass both quietly.

## A background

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

## A field's outline

A field or an editor the tree outlines or shapes (`stroke`, `lineWidth`,
`shape`) draws it on a layer of its own - the field's view, the editor's
scroll view - the corners as `BoxArithmetic.cornerRadius` rounds the shape at
its size (`AppKitFieldOutline`); a field so outlined, as one filled, lays its
bezel aside and sets its words in as the bezel does. AppKit's search field
draws its own rounded field, which no outline replaces: it takes none.

## A search field

A search field's element is a view of its own holding AppKit's search field
(`AppKitSearchWordsField`), as a text field's holds its text field: assistive
technology meets the search field in the holder's place, and the keyboard's
focus goes to it. A page's title view is the window toolbar's search item, which
takes the search field out of the holder into the bar - the holder lends it and
knows it is lent.

AppKit's search field hides no words, so while a search field's words are
hidden AppKit's secure field stands in its place - the text field's own view,
holding it - and the same search field shows again once they show. The search
field stays in the holder meanwhile, hidden: AppKit draws a search field put
back in a view a little inside where it drew it before. Each
apply writes every value to the field standing, so what changed while the
search field was away stands on it as it comes back; the words and the
keyboard are carried over each way, and a field that left reports no edit and
no submission. A search field lent to the bar stays there: AppKit's toolbar
search item holds a search field, so a title view asked to hide its words
shows them, and the library says so.

Where the keyboard goes, the field standing now stands for the holder
(`AppKitFocus.standing`): the secure field while the words are hidden - never
the search field hidden beside it - and, lent, the search field in the bar,
the holder standing in no window: a handle's focus
reaches it, and the element holds the keyboard while the field does. The
holder's being hidden and its opacity reach the field in the bar, and a secure
field standing as the bar takes the search field gives way, the words shown
and said.
