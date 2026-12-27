# Motion

A change animates by default: assign a state and the control animates to its
new value. `MotionLaw` is the whole of what an author says about how, and the
same vocabulary answers everywhere it is said.

## One vocabulary in four places

```text
  application.motionLaw = ...                  what every value uses by default
  .motionLaw(.none)                            what this element does instead
  .motionLaw(.none, for: $x)                   what this state does instead, wherever it is shown
  $fade.motionChannel?.move(to: 0.1, .spring())  what this one movement does instead
```

The tree describes where the interface is going; the host is how the screen
catches up. The renderer resolves these choices into a `HostDescribedMotion`
beside each changed property, or a `HostLayoutMotion` for a layout's
children, and a native host animates the presentation on its display frames
while the tree keeps the destination.

## Three laws

A motion has one of three shapes. An eased motion takes as long as it is told,
whatever the distance: the right law for something whose distance the author
knows, such as a fade, a page sliding in, or a card turning over. A spring
has no duration: it answers as quickly as its response says and settles when
it is done, so one whose destination changes carries on from the speed it
had rather than starting again. That is the right law for anything the user
can interrupt, such as a card being dragged or a value still being chosen. A
glide goes on from the speed it was handed and slows onto where it is sent,
no longer than its longest: the law of a throw let go (below).

## Every law arrives

Every law arrives at what the tree said, a glide too. A law with no
destination - a throw, bled off, coming to rest wherever its speed runs out -
would leave the screen showing a value nothing described, and because an
absent field means unchanged, nothing could ever put it right. A throw
names where it comes to rest first, and glides there.

## A glide

A glide sets out at the speed the value has and slows onto its destination
on `cubicOut`, as long as that speed takes there - three times the way over
the speed, where the curve sets out at the value's own speed - never shorter
than 80 milliseconds nor longer than its longest; held to either, it is bent
to set out at its speed as an eased lane already moving is. A lane setting
out still, or away from its destination, takes half its longest. Each lane
glides by its own way, and the glide rests when the last lane does. It is
the law a custom layout's throw goes on by, the input's eased motion going on
from the hand's speed, and an application's (`MotionLaw.glide(longest:)`); on
the image it is `[5, longest, 0]`. It glides on `cubicOut` alone: a glide's
length is the one that sets the curve out at the value's speed, which a curve
setting out flat - every `In` and `InOut` - cannot give.

## Where a throw reaches

How far a value going at a speed carries on under a law alone
(`MotionLawArithmetic.carried`) is its speed for the law's length over how steeply
the law sets out (`MotionLawArithmetic.setsOut`): an eased law on its curve's first
slope, never under a tenth; a glide and a spring as `cubicOut` does - a
spring's length its response. A law that does not animate carries it
nowhere. `MotionSample.reach(_:)` is that, lane by lane, from where the sample
says the value stands at the speed it has - the sample's own numbers, kept as
they were, so it answers the same after its view left; nil only for
`.inherited`, which names no law a sample knows. A custom layout's throw finds
the snap it goes on
to by the same rule, so a value an application throws and a run the hand
throws reach alike.

## An engine animates a state of its own

An engine is not a third law but a third animator. The host animates
nothing, and an engine of the application - the one mounted for the state
with `.engine(animating:)` - says where the value is and how
fast it is going, frame by frame, toward a destination the state still
holds. It is said where the engine is mounted, as a law for a binding is,
and lasts while its view stands - so no `MotionLaw` spells it, and no place
taking a law can be handed one that means nothing there. The state's image
carries it as a law of its own, `custom`, which only the host's side names;
the host never sees it: what crosses is `.none` over the value the engine
wrote, so the host wears each frame as it comes, and the state takes no
law
([an engine that animates](../core/channels.md#an-engine-that-animates)).

## Inherited and none

`.inherited` is what a write means when it says nothing about motion,
resolved where the change lands. A property an element describes takes the
element's own motion, else the application's, else the standard one. A state
takes the law declared for its binding (`.motionLaw(_:for:)`), else the
application's, else the standard one - never a receiver's own
`.motionLaw(_:)`, since its channel is every receiver's. It is what makes
`move(to:)` without a motion and a plain assignment agree about the motion;
the move answers a run that can be awaited, and starts only on a state
something consumes (`.notStarted(.noConsumer)` else). `.none` applies a change at once, and an
ordinary property that snaps carries no `HostDescribedMotion` beside its value.

Each is a kind of its own: a motion is one of five kinds - inherited, none,
eased, spring, glide - and only the last three carry numbers, an eased one
its length and curve, a spring its response and damping, a glide its longest
time. An
eased motion of no time is `none`, so nothing has two spellings, and a host
asks a motion whether it animates (`animates`) rather than reading flags
that could disagree. On a carried state each kind crosses as itself, the
first of a law's three lanes naming which, and an inherited law is resolved
on its way out, against the application's motion.

## The standard motion

`MotionLaw.standard` is one 200-millisecond eased motion on `.cubicOut`, used
for ordinary changes and for a scroller's landing unless the application
says otherwise.

## Spring numbers

A spring's two numbers are held in one place, whatever runs it - a motion
(`MotionLaw.spring(response:damping:)`), a layout body
(`LayoutBody.onChange(response:damping:)`, `.followsLayout(response:damping:)`):
a response to the millisecond and at least 1, a damping of at least 0.05, a
damping that is no number 1. Each of the three hands the pair to the
library's own `Spring`, a type no application writes, so two springs written
alike move alike wherever they are used.
A damping of 1 comes to rest without overshooting. Below 1 a spring
overshoots and oscillates, which is a deliberate choice and never a default:
half a card's worth of wobble is what a user reads as a mistake.

The trap is a second place holding the pair: an entry point that kept its
own floors for `(response:damping:)` would drift from the others.

## Easing curves

An easing is a curve from 0 to 1: given how far through its time an
animation is, it says how far through the change it should be. `.linear` is
the straight line, and every other curve is worth having only because it is
not. `In` curves start slowly, `Out` curves end slowly and `InOut` curves do
both, which is why `.cubicOut` suits something arriving on screen and
`.cubicIn` something leaving. The curves and the three laws - eased, spring
and glide - are
[closed vocabularies](vocabularies.md#the-numbers-belong-to-stateui).

## Groups of values

`MotionValues` names groups rather than single properties, because that is
how a user thinks about what they are watching: where a view sits, how big
it is, its shape, its colors. A motion written on a view applies to all of
them unless it names some. A panel whose content changes shape says
`.motionLaw(.none, .size)`: its children move to their new places and take
their new size at once, since a view growing out of nothing is the one
movement a user reads as a fault. How big a view is and how it is drawn stay
apart: `.size` is its width and height, `.shape` its path geometry, corner radius and the
width of its outline, so a panel's size can arrive while its corners travel.

The member's `moves` decides the group when specified. Otherwise the value
supplies it, including the color group for a structured brush. This order
matters because a path also uses structured records. See
[moves](../contracts/member-facts.md#moves).

A selective law steers the properties the tree describes. What a host
decides with no property of its own - where a layout puts its children,
showing and hiding - follows the plain
`.motionLaw(_:)`. A child's placement is also split into `.place`, `.width` and
`.height`, so a law can snap those parts alone.

## A plan per view

`.motionLaw(_:)` and `.motionLaw(_:_:)` build a `MotionPlan`: one base answer and
the exceptions to it, in writing order. The last law that names a value
answers for it, as a modifier written later does everywhere else. A plan
written on a view goes over the plan the view is made of: its base replaces
the view's own, and its laws come after, being the later word. The plan
stays in the core, and only its resolved `MotionLaw` answers reach a host.

## Layout lanes

A host works out where a child sits from native measurement, so a placement
is not an ordinary property and cannot carry a property transition. A layout
sends `HostLayoutMotion` instead: its motion, and which lanes of a place
animate (`MotionLanes`: x, y, width and height). Reading a frame changes none of
them: a layout whose children are to take their sizes at once and animate only
their place says `.motionLaw(.none, .size)`; one whose place alone snaps,
`.motionLaw(.none, .place)`, keeps its own law for the sizes.

A layout that animates the way the application does says nothing at all:
`.inherited` is what it is until told otherwise, on both sides, so the
common case never reaches a host. What is said is an override, and its
going away.
