# What a member says about itself

Beside its name, its layer and its value's type, a property says three
things the differ acts on: whether a change animates (`travels`), whether a
value an element stops writing is put back to the control's default
(`cleared`), and which group of a view's values it belongs to (`moves`).
They are arguments of `ElementProperty`, written in the contract files, and
each defaults to the common case.

```text
  static let maximumLines = ElementProperty<Self, Int>("maximumLines", layer: .native, travels: false)
  static let region       = ElementProperty<Self, MapRegion>("region", layer: .provider, travels: false, cleared: false)
  static let fontSize     = ElementProperty<Self, Double>("fontSize", layer: .native, moves: .text)
```

## Travels

A change to a property animates to its new value unless its member says
`travels: false`, which the library says where there is no half way. A
host still snaps a transition it cannot interpolate; this keeps the ones
StateUI knows are meaningless out of the patch.

```text
  a place or a count       gridRow, gridColumn and their spans, tapCount, panTouchCount,
                           selectedIndex, selectedTab, selection,
                           maximumLength, maximumLines, zIndex; an items view's items,
                           layout, selection mode, selected items and end distance
  a range or a region      a slider's and a stepper's minimum and maximum, a stepper's step,
                           a map's region, a marker's location
  a placement              area: the layout's own
                           motion carries a child from one place to the next
  a state's number         scrollOffset
  a list drawn whole       a polygon's or a polyline's points, a stroke's dash pattern
  a gesture's threshold    swipeThreshold
  what the hand is let do  a custom layout's item drag; the keys a control takes
                           (keysTaken)
  where the host puts it   a toolbar item's placement, a toolbar group's side and order,
                           whether a toolbar item shows its text, a menu bar's order
```

`testAPlaceOrACountNeverTravels` holds that the differ honors every member
that says so; which members say it is the contracts' own word. A property
that should animate never says it.

## Cleared

A value an element stops writing is named to the host, which puts that one
property back to the control's default, so a modifier that stops being
written costs that property alone. Where no default answers for a value,
its member says `cleared: false`, and losing it builds the whole element
again instead:

```text
  a gesture's settings           allowsDrop, isDraggable, dragText, droppedFileTypes, tapCount,
                                 panTouchCount, longPressDuration, swipeDirections, swipeThreshold:
                                 they belong to the recognizer
  a list's items                 a picker's options, which are data
  where the host puts an item    a toolbar item's placement, a toolbar group's side and order,
                                 whether a toolbar item shows its text, a menu bar's order
  a choice                       selectedIndex, selectedTab: clearing would move it
  what keeps a platform window   windowKind, windowValue, floatsOnTop, hidesWhenInactive
  where a map opens              region
```

Every host agrees with the members that say so, or the difference is found
only on a screen.

## Remakes

A value a host makes its control by says `remakes: true`: another value is
another element, made anew like another kind of view
([another kind of view](../core/identity-and-diffing.md#another-kind-of-view)),
so a toolkit that shows the value in another control makes that control,
and one that sets it in place sees it set from the start. Words the user can
select (`TextContract.isSelectable`) remake their text: a text of one
toolkit selects nothing, and its selectable words stand in a text view.
The edge of a bar's group (`ToolbarGroupContract.barEdge`) remakes the group
with its items: another bar holds them in views of its own.
A remaking member takes no binding twin: a state the host carries past the
tree never reaches the patch the element is made from, so it is written by
value and read in the body (`testNoRemakingMemberHasABindingTwin`).

## Moves

`moves` names the group of values a property is in, for `.motionLaw(_:_:)`,
where its value alone cannot say: opacity, a size, a place, a transform,
spacing or text. A color says its own group through its value, so no color member
names one. A width or a height worked out from a measurement moves as the view
does; `.motionLaw(.none, .size)` gives it at once, where it is to follow the
measurement ([sizes worked out from a
measurement](../views/measured-layouts.md#sizes-worked-out-from-a-measurement)).

## One key one set of facts

The differ and the hosts hold a property as a token - a key, a name and its
number - and read what it says by that key: `PropertyKey.facts` looks it up in
`LibraryContracts.facts`. A key is its member's alone - its owner's name, a
dot, and its own - so two members of one name, a window's width and a view's,
are two keys, each with its own facts. A key no library contract declares,
an application's own, travels, is cleared, and says nothing of motion.
