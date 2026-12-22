# The mounted tree

How a runtime holds the description it shows: one mounted element per
described node, each with a native half that its toolkit writes. [The
runtime](runtime.md) draws where the tree sits in a turn and a frame.

## The mounted tree

```text
  MountedTree                         the root, the numbers, the patch's clock
    |
    MountedElement  (host layer)      key, type, children,
    |   |                             described properties, bound states,
    |   |                             event handlers, layout motion,
    |   |                             drift, leaving, the frame walk
    |   |
    |   native: NativeElement  ---->  AppKitElement (toolkit half)
    |                                  NSView, constraints, gestures,
    |                                  accessibility, menus, pages
    MountedElement ...
```

`MountedTree` applies the root patch of each message and owns what every
element shares: the line to the core, the patch intake it tells of a drift,
the state channels the elements wear, and the property and layout animations.
Every element of one message takes its animations' start from one time, the
message's, so a patch that animates many properties starts them together.

A `MountedElement` is one live instance of a described node. It keeps the
node's key and type, its properties, bound states and handlers, and its
children in order. It applies a patch in one fixed order: the standing values
of what changes are read first; then the properties, events and bindings;
then the children, by key; then each changed property's animation starts, from
where it stands; and last its native half presents it all. An element a patch
changes nothing of - a child a new arrangement names for its order alone, a
list's rows as the next ones come - asks nothing of its native half: no value,
handler, child, motion or interaction of it changed. A patch saying only a new
interaction still reaches the native half, which installs or removes what the
hand's program asks. An element being made has nothing
running to cut short: it receives as animations only the values it asks to
animate and those a state drives, whose channel their first reading opens.
After a render the frame clock is held once for whatever it set moving
(`DisplayCycle.presentStateChannels`). A child a sparse patch names but the
element does not hold, or holds as another type, is a drift: it is refused,
and nothing is mounted from it.

## The native half

A toolkit writes only what the toolkit has: an element's view and what hangs
off it. `NativeElement` is that half's whole contract with the tree - it hears
that a patch applied, presents a frame's changed properties, arranges
children, reports where a property stands natively and whether the toolkit
animates it, and lets go when the element leaves. The element owns its native
half; the half refers back without owning, so it can never outlive the
element. Anything that keeps an element beyond the tree - a window's shown
page, a sheet - holds the element, never the native half.

## An arrangement's slots

An arrangement's children are its pages: a stack's top is its last child, a
sidebar view's detail its second, a tab its place among them - and every host
reads them so. What an arrangement declares beside its pages - its actions,
its menus and its overlays - arrives among its children in the patch, and the
tree keeps it apart, in the arrangement's slots, so no host ever takes it for
a page. Every walk of the tree - a search, a frame, an element leaving - takes
the slots with the children. A page and a view keep their slots among their
children: a page lays out only its content, and a slot has no view to lay out.

## Children a view draws

A registered view may draw the children of one contract itself - a map's
markers. Its registration names their contract and what of each it realizes
(`Registration.children`), so the realization holds that element and those
members. Such a child is mounted like any other, with its patches and its
handlers, and has no view of its own (`isDrawnByParent`). Whenever a patch
changes the parent's children - the first, one added, moved, taken away, or
one's values - the host hands the view every such child in the tree's order
(`applyDrawnChildren`). Each is the same `HostChild` for as long as the child
lives, so the view keeps what it drew for one and lets go of what it is no
longer handed. A child's values reach the view at rest: a display frame moving
one does not.

## A control's content

A control holding content (`ControlContentElement.showsContent`) stands one
view in place of its words and picture: the first element under its
`ControlContent` slot that shows a view of its own (`controlContent`).
The slot has no view (`viewlessTypes`) and no layout
places it (`slotTypes`). Every host stands that view in one layout of its own
inside the native control, padded as the control is, so the content is
measured and arranged by the arithmetic every stack uses and the control is
as large as its content and its padding ask. A control is made for content
from the patch it is made from (`ControlContent.shows(made:)`): the differ
makes it anew as content comes or goes. Its words, out of sight, name it to
assistive technology by the rule that names an element showing its picture
alone (`wordsOutOfSight`); the content is out of a reader's way and deaf to
the hand by the values the tree gives it, so the hand and the reader meet the
control.

Its picture is none: a button or a toggle standing content presents no
picture of its own to its registration - `icon` and `offIcon` are nil in
`MountedElement.presented` - so no host decides it again, and a native
control is never handed a picture to put beside the content. A menu's entry
and a bar's item made of the same control keep theirs: they are other
elements, and the content is never made there. Where a host's control holds
its words and its picture in the one child the content takes (WinUI's
`Content`, GTK's child), the host still writes no words over the content.

## Standing values

An integer member is read through its contract's `Int(memberValue:)`, also
offered by `MountedElement.whole`. A number outside `Int`, infinity or NaN
reads as absent, so the member's ordinary fallback applies. A host does not
repeat the cast: a finite `Double` can still be outside `Int`. The numeric
contract retains its precision limit above 2^53; this checked read does not
make that transport exact.

An animation starts where the value stands, never where the tree last said it
was. A running animation's value comes first; then what the toolkit reads off
the control - a window's live frame, a slider's position, a view's opacity;
then the bound or described value. Where none exists but the toolkit animates
the property, the property's resting value is the start: no margin, no turn,
a scale of one, a corner radius of the target's shape, and no padding around
what only StateUI pads. A button untold stands in its toolkit's own padding,
which no resting value names: its first padding is put there at once - a
platform look left for a style of the application's - and no zero is made up
for it to grow from.

A transform the tree stops stating - a pressed state's scale as the press
lets go - travels back to the identity under its motion, as it traveled out
from it, and stands untold once there: no turn, no shift and a scale of one are
what every host draws for a transform it is told none of. Nothing else taken
away travels: a margin, a padding or a line's width untold is the platform's
own, which no resting value names.

## Leaving

An element leaves by every road out of the tree - dropped from an arrangement,
replaced, a new root - and everything under it leaves with it. Its life has
three stands (`MountedElement.lifecycle`), and leaving is the two steps
between them:

```text
  active    in the tree: measured, laid out, reached by input and by the application
     │ deactivate()   the whole subtree exiting first, then each element lets go
  exiting   the application's no more: nothing it hears, tells or reports has an effect
     │ release()      its presentation ends
  released  nothing of the host holds its view
```

Deactivating, an element lets go of the states it wears, so a channel's
last wearer takes the channel with it once it lands; its property and
layout animations end, its layout and interaction programs go, and its
native half detaches what it attached outside the tree
(`NativeElement.deactivate`): observers, recognizers, a scroller's hold on
the frame clock. The subtree is marked exiting before any of it is let go,
so nothing a detaching tells finds part of it active. Each step said again
does nothing. A child no longer held is deactivated and released one after
the other in the same transaction (`leave`), and nothing keeps a control
alive after the tree drops it - but a view kept as it leaves, between the
two steps ([a view kept as it leaves](#a-view-kept-as-it-leaves)).

An element says whether its view goes on being drawn as it is deactivated
(`staysDrawn`): it is kept as it leaves, or stands under one that is. A
host whose toolkit takes a view away only by letting it go - the Web's,
where a DOM element off the page is the element released - reads it there,
keeps the view, and lets it go when told the presentation is over
(`NativeElement.releasePresentation`), which only such an element is told,
once. A host whose arrangement takes the view out has nothing to do then.

What an element answers by itself is guarded by its life, once, where the
effect begins: `hear`, `send` - a link's own opening and a return's handing
the keyboard on with it - a user's change carried into a state, a scroll, a
frame and the focus reported. A toolkit's callback already on its way as
its view left has no effect; the core refuses the handler it would call by
its number, and the host layer refuses what it does with no handler.

The trap is one flag for two things. A view fading out because it is being
hidden (`isFadingOut`) keeps its place in the tree and its state; it is
active, deaf to input meanwhile by its own rule
([showing and hiding](motion.md#showing-and-hiding)), and no leaving.

## A view kept as it leaves

A child dropped from an arrangement may go on being drawn while the exit
its transition declares runs ([transitions](../views/transitions.md)). It is
the application's no more at once - deactivated, as any leaving - and only
its release waits. The tree alone keeps it; no host has a pool of its own.

An element so has two orders of what it holds:

```text
  arrangedChildren    the active: measured, laid out, reached by input and by the application
  presentedChildren   the active and those kept as they leave, each after the view it stood after:
                      what stands in the native view, and the order it is drawn in
```

Whether a child is kept is decided once, as it is dropped
(`MountedElement.exit(from:)`):

```text
  it declares a transition whose exit changes something
  what holds it keeps a view that left      NativeElement.keepsExits
  its own motion, else the application's, animates - and the user asked for no less
  the message makes nothing again           MountedTree.remakes
  no engine of its own runs under it        NodeType.engineTypes: a web view, a map
  the window's budget holds                 RetainedExits
```

A host lets a leaving view go in two steps. Deactivated, it hears and says
nothing: handlers and attachments go, and a list stands still where it is,
its glide ended, as a row coming in now would find nobody to fill it. What
it is drawn with - a list's rows, an arrangement's frame, a dialog on its way
out - goes as the tree is done with it (`NativeElement.releasePresentation`):
at once for a view that is not kept, at its release for one drawn on
(`staysDrawn`). Let go with its handlers, it would leave a panel fading empty.

Else it leaves at once, as ever. A view keeps none unless it says so: a
host whose layout drops what it is not handed keeps nothing, and its
dropped views go at once.

A kept child stays found by its mount, so a frame's values reach its view -
as do the keyed views in it while they go along for their partners, and what
fades out beside them - and nothing else of the tree finds it. Each number its exit touches -
opacity, the move across and down, scale - sets out from where it is drawn
now, a motion on its way going on from there, and travels to what the
effect says by the road a property's own animation takes - an effect out of
its room, as far as takes it wholly out, by the place and the room read as
it leaves, before its layout forgets them. A number that landed stands at
its end while the others travel - a spring brings a fade home sooner than a
move - and never as the view declared it. As the last
lands its exit ends: what kept it forgets it, the element is released, and
what kept it arranges its views without it - the arrangement that takes its
view out, so a host has nothing more to be told.

An exit ends once, as one of (`ExitResult`):

```text
  finished      it came where its effect leads
  interrupted   the same view came back as it left
  limited       the budget ended it: the window kept too many, or it ran past its time
  cancelled     what held it left first
  detached      a message made the tree again
```

An element that leaves owns the leavings under it. Gone at once, it takes
them with it. Kept itself, they are its own exit's part: each stands as it
is drawn, ends no exit of its own - its motion's end releases nothing - and
is released with it.

The trap is a layout a program places. Its program is let go with the
rest of what ties it to the runtime, yet a host stands its children by the
layout's run (`MountedElement.placements`) each time it presents the layout,
the frames of the exit's own numbers included: with no run it would stand
them as a stack does, every child across the whole room. So a kept layout
keeps the places its program last showed, and its children stand and are
drawn there until it is released.

The budget is a window's (`RetainedExits`): thirty-two views leaving at once,
two thousand and forty-eight mounted elements under them, two seconds a
view. Past it the oldest end as limited until it holds, a view past its
time ends on the frame that finds it so, and a subtree larger than the
whole budget is not kept at all.

A web view or a map is never kept, nor what holds one: its engine - a
process, a network - would run on for as long as its view is drawn, with
the application that started it gone from it.

The trap is keeping the view and letting its element go. A native half
reads its element for as long as it draws; the tree keeps the whole mounted
element until the release, and nothing of a host may hold a view the tree
released.


## A page popped

A stack whose view draws its own pages - the Web's - keeps the page a pop
takes away as it leaves, as it keeps a view whose transition declares an
exit: the page is the application's no more at once, is drawn on by the
move the stack's view gives it (`NativeElement.poppedPageExit`), and is
released as that move ends. A pop is one move back however many pages go,
so the top page alone leaves so; the pages under it go at once, as does any
page a replacement drops. A user who asked for less motion sees the page go
at once (`TravelingLayouts.allowed`), and a toolkit whose own stack moves
its pages says no exit. No layout places a stack's page, which fills its
stack's room: a move out at an edge is counted off the stack's own frame
(`ownRoom`), not a place nobody gave it - read off none, the move was
nothing, and the page was released before it set out.


## A sheet closing

A window that draws its own sheets - the Web's - keeps the page of a sheet
that closes as the window moves the sheet out
(`NativeElement.keepsClosingSheets`): a `.sheet` stays in the tree as its
presenter has it, so what closes is its page, dropped from it. The page is
the application's no more at once, is no presented sheet any more - no
title, no way back, no shortcut (`presentedSheets`) - and stands in the
sheet's `retainedExits` (`closingSheets`) until the window says it went
(`sheetWent`), or the window's budget lets it go (`RetainedExits`, two
seconds at most). A window whose toolkit closes its sheets itself keeps
nothing, and a user who asked for less motion sees the sheet go at once.

## The same view coming back

A view that comes back while the one of its identity is still leaving takes
that one's place in the drawing - a line toggled off and on again does not
stand twice, nor jump (`MountedElement.takeBack`):

```text
  the patch brings a child      known by the id of one its holder keeps leaving, and of its type
  the leaving one               is read: each number its exit moved, where it is drawn and how fast
                                ends, interrupted - its view goes as the patch arranges the holder
  the new child                 another element: its own handlers, its own state, nothing of the old
  at its first place            goes on from those numbers, at their speeds, onto what it declares
                                its move from where the old one stood, should its layout place it elsewhere
```

The trap is a view drawn from a shared presentation
([a shared presentation drawn by both](motion.md#a-shared-presentation-drawn-by-both)).
An icon's square kept as its app grows out of it, and made again in its tile as
the app closes before it lands, would be taken back - comes back by its own
numbers, asks no partner - and the app, its partner, would wait for one that
never comes and go at once. So a leaving view drawn from a presentation is
never taken back: the new one meets it through the presentation, which is sent
on from where it is (`SharedPresentationsTests.testAViewClosedAsItOpensGoesBackAlong`).

A view is known by the id its render says it returns as, else by its own
(`MountedElement.returnID`, read off `MountedTree.returnsAs` as the element
is made): a name is the same id in every life, and for any other authored
identity - a number, a UUID, a list's item - the differ names the id the
one that left is known by
([an identity that comes back](../core/identity-and-diffing.md#an-identity-that-comes-back)).
Nothing is matched by position, and a view of the same identity and another
type is an exit and an entry apart. The holder is the scope: a holder made
again keeps no leaving view, so nothing of it is found.

The trap is bringing the old element back. Its handlers were revoked as it
left and its state let go; the continuity is in what is drawn - the place,
the opacity, the scale and their speeds - and in nothing else.

## Drawn over its place

How an element's view is drawn over the place its layout gave it is put
together once (`MountedElement.drawingTransform`): moved, turned and scaled,
`scale` multiplying both axes on top of their own, turned about its middle
where the tree names no pivot. A layout whose program places its children -
a placing run - keeps its measure: the run moves its children without the
layout measuring again.

## A frame arranges what moved

A frame presents what moved on each element touched, deepest first, and says
what that asks of the elements around it (`FrameImpact`): the element
arranges its children again where a value moved that is more than its own
run of places and what is drawn over it - a custom layout's run is put by the
element's presentation, each host setting it on its layers view, so a run
moving every frame builds no child's layout item again, and its parameters,
walked every frame on the host's channel, moves the children only through
the places the run gives them, so it arranges none of them; its opacity, its
drawing and its transform (`drawnOverProperties`) are read by nothing it
holds, so a row fading in arranges none of its words, while a text's color
reaches its runs, which a host writes as it arranges them; a child whose
place moved arranges its parent,
passed up through an element with no view; a window's chrome is composed
again where it shows what moved (`WindowChrome.follows`).

## A patch arranges what moved

A patch that changes a child somewhere below an element names the element too,
and it is applied with nothing of its own changed. Whether its children are
arranged again is the host layer's word (`childrenNeedArranging`): a new
arrangement, a child made anew or drawn by the element, a page's own values -
its title on a tab - and a child's place, size or drawing order changed, or
anything its measure reads - its words - ask it (every property but
`unmeasuredProperties`); a change only drawn, or inside a child, does not. The
trap is a child's words taken for a change in its place: they size it anew, and
a layout not arranged again lets it jump to its new size where its siblings
would travel. A toolkit measuring its own views is told a
size by the element whose size changed (`measuredUpward`), not by its parents.
A host whose arranging costs - the Web's places every child again - leaves its
children as they stand where the word is no.

## What every element realizes

What the host layer's own rules realize on every element - a view's place in
its layout and its depth among the siblings it overlaps, its drawing over that
place, where it stands as the tree reads it, what the user does to it, a drag
between views and the files dropped on it - is declared once, as groups a
host's registry names (`everyElementTakesItsPlace`,
`everyElementIsDrawnOverItsPlace`, `everyElementMeetsAssistiveTechnology`,
`everyElementHearsTheUser`, `everyElementDragsAndDrops`,
`everyElementTakesDroppedFiles`): a host realizing them through those rules
says so in one line each, and the control dictionary reads the members as
every host alike.

## Held by number

What crosses C, Java or JavaScript by number - a view a toolkit's callback
names, the callback a signal carries, the answer a dialog or a script hands
back - is held by its number in the host layer: a view weakly (`LiveViews`),
anything else until it is taken out or let go (`NumberedTable`). Every number comes
from the process's one count (`HostNumbers`): none is given twice, a number
left over from one table finds nothing in another, and a number given later is
greater, so a view's number is also the order the display's frames serve it
in. A test counts what a table holds to see everything let go. The Web relay's
listeners are the one exception: they are the JavaScript relay's own 32-bit
numbers, as a 64-bit one reaches JavaScript as a `BigInt`.

## A window shown

A window shows the first arrangement of pages among its children - a page, a
stack of them, tabs, a sidebar view, an anchor's standing in its place - and over
it the pages its views present as sheets, in the order they showed
(`MountedTree.presentedSheets`) - a sheet's arrangement an anchor holds
standing in the anchor's place, as the window's does; the overlays laid over
them ([the overlays of a window](pages.md#the-overlays-of-a-window)); and
whether its scene hides it ([the
application's phase](runtime.md#the-applications-phase)), and says each to
its host only when it changed (`ShownWindow`). Every window is one
of its own: none belongs to another. The page the user sees hears it is
shown
([a page's phases](pages.md#a-pages-phases)), then the window hears, once,
that it was made - in their turn, before the host first shows the window,
and so before it hears it came to the front. The host shows them in its
toolkit's window.

## A window's frame

A window's place and size are four requests in DIPs, each alone
(`WindowFrameRequest`): one the tree changes is said, and one it keeps or takes away
says nothing, so the window stays where the user put it or sized it. A place
is counted from the corner of the work area of the screen the window stands
on; a size that is not a finite number of at least nothing asks for none.
Its bounds (`WindowSizeLimits`) are said the first time and where they change:
nil leaves the toolkit's own, and a greatest size below the least is the
least. The host turns each into its toolkit's units and calls.

## A window's traits

What a window is - whether the user may maximize and minimize it, whether the
desktop shows through it, and whether it floats over the application's other
windows now, which it does only while the application is in front - is said
the first time and where it changes (`WindowTraits`). A button the element
says nothing of is the toolkit's own; the rest are false until said.

## The windows a tree holds

Every host but Android, which shows the first window in its activity, keeps
the windows alike (`WindowRoster`): each window element under the root, in
the tree's order - a window holds none - with the host's controller of it. A
window the tree keeps keeps its controller, one it no longer holds has its
controller closed - the last first - and one new has one made; the first
window's coming is said, since the screen is known only once there is one. A
window is told apart by the element itself, since two scenes may each name a
window alike.

## Runs of words

A text's spans are runs of its words, put together once
(`MountedElement.textRuns`): each span's words in its own case, else the
label's, and its own look - size, weight and slant, color, what stands
behind it, its lines, whether it follows the user's text size - in the
contract's terms (`TextLook`). A run's look stands over its label's: where the
run says nothing, the label's says it, and a run scales only where neither it
nor its label says no. None is something said: a run given an upright slant,
no space between its letters or no lines stands so in a label that gives them
(`attributesGiven`, `letterSpacingGiven`, `decorationsGiven`). A host turns the finished look into its toolkit's
attributes and nothing more. A label shown with no runs and given none
writes nothing again: its own words stand already.

An element showing words - a text, a button - reads the
text tiers the same way on every host (`TextMembers`): its words in their
case where the words or the case changed, and the look its font, its
scaling and its color give them where one of those did - the members a look
is made of named once (`TextMembers.lookMembers`), so a host's own list of a
field's or a picker's members takes them whole. A shape's line, fill and
corners (`ShapeMembers`) and a layout's box and a stack's spacing
(`LayoutMembers`) are named once the same way. A break keeps the words on one line unless
it wraps - word and character wrapping do - and wrapped words stand on as
many lines as the tree allows, any number where it allows none or fewer than
one (`LineBreak.lines`), the last of a limited number ending with an ellipsis
so the reader sees there is more (`LineBreak.endsWithEllipsis`); a truncating
break cuts them with an ellipsis. On UIKit, whose label ends a line with an
ellipsis only by its own break, words held to some lines wrap at words. A
toolkit spacing letters in ems is handed the space as a share of the font's
size.

## A text role

A text role is a step of the platform's own type ramp - `.display`,
`.title`, `.subtitle`, `.headline`, `.body`, `.caption` - and each host maps
it to its toolkit's own: AppKit's and UIKit's text styles, Android's Material
type scale, WinUI's text block styles, libadwaita's style classes, and the
Web's ramp. The rule every host follows is the host layer's
(`TextLook.standing`): the size and the weight the tree gives stand over the
role's, and with no role the host's own stand. A weight crosses as
`FontWeight` and is weighed by its number, 400 to 700
(`FontWeight.number`); a font a toolkit reports reads as the weight nearest
its number, the lighter of two as near. A label takes a new look's font,
scaling and color whole (`TextLook.adopt(fontAndColorOf:)`), keeping its own
spacing, lines and decorations.

## A font's family

A look's family is one of three things (`TextLook.family`, a `FontFamily`):
a family by its name, the platform's own font said, or the platform's family
of letters one width. Said, the platform's own font is not the same as no
family: a run that says it stands in the platform's font inside a label set
in a named family, where a run saying none takes its label's.

A host whose toolkit makes a font by meaning asks for it so - a system font,
a system font of letters one width. A host whose toolkit takes a family by
its name asks the host layer for the name (`TextLook.familyName`), handing it
the toolkit's own two names, so the three cases are decided once and a host
holds only its two words. A name the platform holds no font for is drawn in
the platform's own.

## What assistive technology meets

What an element says for assistive technology is put together once, the same
on every host: its identifier, its label, its hint, its kind, its value, the
actions it offers, its level as a heading, and whether it is met at all - left out with everything in it where it says
so, else left out itself where it is hidden, its children still met, else met
where it says it is not hidden - or, saying nothing of it, where it says words
of its own, a label standing for all it holds, a hint, a kind, a value, an
action or a heading, or answers a tap - and as its view is of itself otherwise. A host puts those words on its
view in its platform's terms, and puts them again whenever any of them
changes; one the tree stops saying anything of stands as its view is again.
What a screen reader does to an element is input like a tap, heard by the
same rule (`MountedElement.hear`): an action it performs reaches the element
only where the element offers one of those words, a step only where it hears
steps, and neither reaches a disabled branch.
Whether a view is an element to assistive technology is one rule
(`AccessibilityDescription.isElement(standing:)`): as its presence says, else as
the view stood of itself before any word reached it - never as the last word
left it. An element left out alone keeps met only the elements the tree shows
in it (`holdsShownElements`): a slot - a button's menu, its context menu -
stands in no element, so a button holding only its menus, left out alone,
leaves out all its toolkit draws of it.

Where a toolkit's screen reader reads a row by its name alone - a list's
container - the row is named by what its entry says (`spokenWords`): an
element's label stands for all it holds; else its own words, a text's runs
whole, then its children's, apart by commas; what is left out says nothing,
and an element hidden by itself says nothing of its own - not its label, not
its words - while what it holds still speaks, as it is still met.


## An element moving between parents

A scoped identity can arrive under a new parent in the same patch that removes
its old parent. The tree identifies these transfers before applying either
arrangement and holds each moving mount for its destination. Its native view
remains the same object. After the new parents have arranged their children,
a toolkit that dropped the keyboard focus during the move can restore it in
a visible, enabled destination. The last visible rectangle is taken in window
coordinates before the move.
The destination layout converts it to its coordinates on its first placement.
An in-flight move keeps its velocity. A hidden opening reappears directly at
the new position. Removing the logical opening releases its layout motion and
native subtree through the regular lifetime path.
