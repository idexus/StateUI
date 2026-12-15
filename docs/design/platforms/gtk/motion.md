# Motion on GTK

How the GTK host moves what the host layer's motion elements say
([motion](../../host/motion.md)): which properties it draws on the way, how a
widget is moved, turned and scaled, and when every animation arrives at once.
The frames come from the window's tick callback ([runtime](runtime.md#one-frame)).

## What moves

A host moves only a value it draws: the GTK host moves what the host layer's
surface names ([what travels](../../host/motion.md#what-travels)), less what
GTK paints only at rest - what a class of the host's style sheet paints, a
class a value, which a value on its way would add to the sheet every frame
and parse it whole each time: every widget's background, room and accent
but a layout's (`GTKTravelingProperties.classPainted`), a button's box, the
words of a field, a picker and a date, the bars' colors; and a window's
place and size, which the desktop keeps. Those arrive at once - a state
animated on one of them as well: its registration reads it where
the movement lands (`Registry.apply(_:to:presenting:atRest:)`,
`GTKTravelingProperties.paintsOnlyAtRest`), and the bars their resting colors
(`restingBarColors`). Only those: a member the surface does not move as a
property of its own - a stepper's value - still follows a state's channel
frame by frame, as every control bound to that state does. A layout and
a page arrangement draw their own box in their snapshot
(`GTKTravelingProperties.drawsItsOwnBox`), which moves frame by frame.

A property's animation begins where the element stands: the opacity the host
last wrote, the value a slider's thumb shows. GTK keeps a widget's opacity in
256 steps, so what it draws is the nearest step; the animation runs on the
host's own number, exactly.

A label or a button whose place travels is allocated at the frame the host
layer gives it, its words laid out where the box is bound - a button's cut
by the box on the way, a label drawing no ground allocated at its words'
frame, whole: GTK breaks a text's words at the width it is allocated
([words on the way](../../host/motion.md#words-on-the-way)).

## Moved, turned and scaled

A widget's transform is part of its allocation: its parent hands GTK the place
and the transform together. The host draws the place's corner, then the widget's
own transform drawn under a placing run's by the host layer's rule
(`HostDrawingTransform.under`) - the core's matrix for the size allocated,
handed to GSK as it is, since both act on row vectors. So the translation, the turn in the plane, the
tip in depth about either axis - seen from the core's perspective distance -
and the scale all pivot where the core says, and moving one never moves the
layout's arithmetic. A transform the tree changes asks the parent for a new
allocation, which draws it. A matrix that stays in the plane - a move, a turn
in the plane, a scale - is said to GSK as one in the plane, CSS's
`matrix(a, b, c, d, e, f)`: GSK's cairo renderer, which draws where there is
no GL, draws a matrix of no known kind as hot pink. Only a tip in depth is
handed over as the whole matrix.

## Less motion

A user who turns the desktop's animations off - GTK's `gtk-enable-animations`
false, which GNOME's Reduce Animation sets - asks for less motion, and StateUI
hears it so: every animation arrives at its destination at once, and a
movement's waiter hears it arrive.

## Joining and leaving

A stack is a traveling layout: when a patch reaches it, its children travel
to their new places ([layout motion](../../host/motion.md#layout-motion)). The
display's frame writes each traveling child's place before GTK lays the frame
out, and the place lands in the allocation it asks for
([a place between passes](layout.md#a-place-between-passes)); that
allocation asks for the same places and keeps the running animation.

By the host layer's rule ([showing and
hiding](../../host/motion.md#showing-and-hiding)), a child that joins a
standing stack fades in while the others make room. A
child the tree hides fades out first, still holding its room, and only then
goes: the stack closes over it as over a row a patch removed. A child shown
again comes up from nothing, or, shown again on its way out, from where the
fade has reached. Under a layout that moves nothing, or with less motion, it
goes and comes at once.
