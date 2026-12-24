# Bindings

A property whose value moves can be handed a state instead of a value. The
value modifier takes a value; its binding twin takes the state as `$x`, and
the host carries it. Which properties take a state too is said by their
overloads - `isEnabled` and a field's `isReadOnly` do - and a few take a value
alone, as a text's `isSelectable`. A property whose value moves is then never a reason to build the
view again. This is the second of the core's two reactive paths: a value
reaches a native control with no rebuild, and the user's change comes back
into the state.

## Binding twins

What the host does with a carried state follows from the value and the
member it is for:

```text
  animated  a number, a color, a thickness,     the host animates the property there under the
            an inset, a point, for a member      law declared for the binding; $x.motionChannel
            that travels                         commands it, and .motionLaw(.none, for: $x) lands
                                                 it at once. Reading the state answers where the
                                                 value is going.

  plain     a Bool, an Int, a member of a        the host sets the property as the value stands,
            closed vocabulary, and a number      on its own frames, with nothing animating
            for a member that does not travel:
            a range's ends, a step

  words     a String                             the host writes the text, as it writes a
                                                 driven text
```

Each twin is one line over `twin(_:by:)` - or `twin(_:carrying:)`, where the
state carries another type than its member's, a radius into its corners - or
over `words(_:by:mode:)` for text, and stands beside its value form, in the
file of the tier or the control it belongs to. `twin` reads the member's
`travels` fact: a value the host can animate, for a member that travels, is
animated, anything else is plain - the contract decides, once, and
`testEveryTwinIsDecidedByItsContract` refuses a twin written straight over
`animated` or `plain`. A control's own value carried both ways (`mode: .inOut`)
and a scroller's offset stand apart. A picker's `isOpen($x)` goes both ways
through its events: `opening(_:by:opened:closed:)` is the twin with the
picker's `opened` and `closed` writing the state, which every host raises.
A composed view's twins read the state in its content instead: a
`PositionDots`'s row is built again as the state changes.
`twin` takes a `LaneValue` and `words` a `String`, so text cannot take the
door for numbers ([what a host reads lanes as](../core/state.md#what-a-host-reads-lanes-as)).
`testEveryValueModifierHasABindingTwin` holds the two forms together, file by
file - a twin stands beside its value form, so one control's twin never hides
another's missing one: a value modifier added without its twin is named there. The few allowed out are listed
with their reason - a value the host cannot be handed whole (a brush, a
picture, a date, a shape, a transform, a law, a run of numbers), a name rather
than a value (a style key), a rectangle, and the
tiers no view wears.

A bundle of several members has no twin of the whole: a font is handed
whole only as a value, and a member of it that follows a state is named by
its label, `.font(size: $size)`, each labeled form a twin of its one member
([fonts](../types/fonts.md#a-part-from-a-state)). The same test holds them
together: a bundle's value form is matched by the labeled forms beside it,
one for each member a state drives.

## The image never the value

A registration takes the state's image - the storage the host carries it on -
and never reads its value. Taking the image asks the host to carry the state
and reads nothing at build, so handing `$x` to a control does not make the
body a reader: a write renders only a body that reads the state somewhere
else, and a value moving many times a second rebuilds nothing.

After the registration no message mentions the property. The host reads it
off the image on its own frames: the state's value says where it is going,
and a movement under `.none` through its channel puts it there at once. A value moving
under a finger costs the arithmetic and nothing else.

A part of a state (`$room.width`) is a binding too: what a registration takes
of it is the image of the part's source, which follows the owner's record and
writes a report back into it (core/state.md#a-parts-source).

## Element side only

The twins sit on the element-side tiers - `VisualElement`, `View`, `LayoutElement`,
`Stack`, `Shape`, `TextInput`, and the control itself where the property is
one control's own - and never on the `…Properties` protocols the value forms
sit on. A `Styling` wears every property protocol there is, so a twin written
there would appear inside `Style<Text>`, where it would compile and mean
nothing: a style is driven by nothing. The mixins have no element half, so
their twins are written `where Self: VisualElement`.

## Modes

No twin takes a mode, because an argument that cannot change lies. The mode is
`.inOut` for every property the host animates: a channel's `value` means where
the value is, so a carried property has to report where it got to, and `.out`
would refuse what the platform reports and make the value untrue.

The other modes are stated by whoever knows. A placement and a caption are
`.out`: there is nothing to report. A frame is `.in`: the host tells the state
where the layout put the view. A field's text is `.inOut` with nothing
animating, what the user types landing on the state. An application
registering a control of its own picks the passage on the public
`setValue(_:on:as:)`, because only it knows whether its property is one the
platform answers: a `StatePassage`, whose four ways - animated, one way,
two ways, a feed - each name a mode and a door, so a mode and a door that
make no sense together cannot be written. The passage is generic over the
state's value: the animated way stands only for a value the host can animate, a feed
only for one of numbers, and words take one way or two through the one door
they have.

## A later modifier wins

Of two modifiers setting one member the later wins, whichever road each took -
a value, a state the host carries (`driven`), a state read as the element is
described (`readsWhenDescribed(writing:)`) - one rule on the node, which every
road calls. A value stated later gives up every earlier road
(`Node.givesUp`): `.width($w).width(100)` stands at 100, no channel follows
`$w` and a write of it describes nothing again. A state later takes over the
states an earlier modifier carried or read the member from (`Node.takesOver`):
`.splitLength($a).splitLength($b)` reads `$b` alone. A handler that writes the
binding back says whose member it writes (`GatedHandler.binding`) and goes
with it, so the user's move lands on the later state alone; what the author
hears and a report `into:` a state say none and stay. What a parent writes on a
composed view comes after the view's own body, member by member. A style's
value stands under the control's own, so it never takes a member a state
carries; a read the library makes for itself - a page's language, a split's
sizes - names no member and takes none.

## A stated value beside a driven one

A value stated before a state on one property stays beneath it:
`.opacity(dim).opacity($fade)`. A change of the stated value crosses as a value
like any other and a write to the state crosses as nothing; while the state is
carried the host shows the state's value, the stated one standing only where
the state has none. A state the control is in that sets the property covers
it instead ([a state over a binding](styles.md#a-state-over-a-binding)).

## Driven text

Text cannot be interpolated, so nothing animates it: the host writes a text
property when its state is dirty and its bytes differ from what it last wrote.
That makes a driven text the way to show a moving number - a slider, an engine
following it, a label - for no render at all. What it costs is measuring the
label again on the frame the words change, which any changed caption costs.

There is no driven `text` on the `TextualElement` tier, though the value form sits
there. A Text's, a Button's and a Toggle's text is `.out`, written by the
host and reported by nobody. The text of a `TextField`, a `TextEditor` and a
`SearchField` goes both ways: the user types into it, and the typed words land
on the state whole as the host's own write. The two directions differ per
control, so the driven text is written per control.

## Two way controls

A control the user changes - a switch, a check box, a radio button, a picker,
a slider, a stepper, the date, time and color pickers, the text fields - takes
its value one of two ways, each its own type:

```text
  $x of a @State or @Binding      handed over: the host sets the control from the state on
                                  its own frames and lands the user's change on it as its
                                  own write. The control is no reader of the state, and
                                  what a change costs is decided by who reads the state.

  a value                         described: the value read at build goes into the
                                  description, and the user's change comes as the control's
                                  event, for the application to write. The closure that
                                  wrote the control is a reader of what it read.
```

Every selection, presentation and toggle that only reads and writes - a tab or
a stack's path, a sheet or popover's `isPresented`, a menu or toolbar toggle,
a list's selection, `isFocused` - takes a `Binding`. A slider and a stepper
carry their state on a channel, so `$volume.motionChannel?.move(to:)` moves
the thumb.

A value the library works out itself takes the described road inside it, fed
by the library alone: a picker's selection crosses as its place in the list,
worked out again at each build, and a sheet is described - the view presenting
it builds its page as it changes - as is a popover shown for an item. Nothing
an application hands over takes that road but a value.

A color picker's color is animated too, as a fill, a background
or a text color does: one channel is every receiver's (core/state.md#two-images-side-by-side),
so one state both takes what the user chooses and paints whatever wears it -
`ColorPicker($tint)` beside `Rectangle().fill($tint)`. A color given as a
value is described, its user's choice coming as `onColorChanged`.

The date and time pickers carry their value as its numbers, a lane each: year,
month and day, or hour, minute, second and the millisecond no field shows. A value the platform cannot show - a day
outside the picker's range, a time longer than a day - is shown as the host
layer holds it - a day past an end of the range at that end, a time added up
from midnight round the day (`CalendarArithmetic`) - while the state keeps what
was written; the user's next choice lands the value shown.

For a two-way property computed during description, the event registration
keeps the value the host last showed. The renderer tracks that registration
as a read of this element. A report updates it before event admission, so a
picker selecting an equal value at a different index can stay silent and
still ask for reconciliation. The patch includes a correction when the final
value differs from the report. An accepted change still updates the normal
property record. Separate mounts of the same view have separate registrations.

## The purpose value is the initializer's

A control's purpose value - a switch's state, a slider's value, a field's text,
a picker's selection - is given in its initializer alone, as a value or as a
state - a picker's selection as a state alone, the one its user's choice lands
in: `Toggle($wifi)`, `TextField($name)`, `Slider(0.5)`,
`Picker(sizes, selection: $size)`, and a text's words or its runs,
`Text { TextSpan("let ") }`, and what a control cannot be without - a
button's action, `Button("Save") { save() }`. No modifier writes it a second
way, and no control is made without it but `Surface()` and `Map()`, each with
a meaning of its own; `Toggle($a).isOn($b)` does not compile. One
control's purpose value is a member every view has: a surface is made of its
background, so `Surface(.gray)` and `Surface().background(.gray)` write one
member, and a later `.background` value replaces a value the surface was
made of; a surface made of a state keeps showing the state, as any carried
value wins over one stated beside it
([a stated value beside a driven one](#a-stated-value-beside-a-driven-one),
`SurfaceTests`). The
initializer of a state builds on an internal modifier, so there is one body.
A control's caption is its initializer's too - a button's, a switch's, a check
box's, a link's, a bar's or a menu's item's - so a control says its words one
way. A button, a switch and a check box take it from a value or a state
(`Button($caption) { … }`, `Toggle($label, isOn: $wifi)`); a link, a bar's item and a
menu's item from a value, and a link's address from either
(`Link("Docs", address: $address)`). Everything else about a control is a
modifier.

## A report lands before its handler

A control's report lands on a carried state before its event handlers run,
wherever the binding is written in the chain, so a handler reads the value
already in the state. What a control's side works out itself - a picker's
selection translated to a place in its list, a tab, a list's selected items, a
setting in a menu - is written as the event is admitted ([an event that changes
nothing](../core/runs.md#an-event-that-changes-nothing)), so every handler sees
it too, and none runs where the state took it nowhere.

## A value chosen

A hand that moves a value has it stand under it: a slider's report lands, value
and destination at once. A value chosen among others - a picker's, a tab, an item
of a list, a setting in a menu - was never moved there, so it is a destination
as the application's write is (`WriteOrigin.choice`), and what the state drives
travels to it under its law: `Picker([100, 200], selection: $width)` beside
`.width($width)` glides, and so does one over a conversion of it. The way back of
a value worked out from others takes it as the user's all the same, round trip
or none ([the way back](../core/channels.md#the-way-back)).

## Feeds

A feed is a value only the platform knows, written into a state:
`.isFocused(into: $focused)` writes whether the control has the focus. Nothing
this side writes reaches the platform through it, and it reads nothing at
build. Where a view stands is no feed: its frame is a property it shows, read
by its key ([a frame read by key](../host/runtime.md#a-frame-read-by-key)).

A value the hand moves is no feed: `.interaction(_:)` hands the host a
program naming the state's channel and its lane
([interaction](interaction.md#what-the-host-is-handed)), and the hand holds
the lane there - the state is carried on its channel, the program's writes and
the hand's hold on one value.

## Sampling an animating value

A state is at its value the moment it is written: `fade = 0.1` puts the
destination on the state at once and the host animates the control there, so
reading `fade` answers where it is going from the first frame to the last.
Where it has got to is the channel's sample, which an engine sampling it is
handed with no build. `.samples(_:into:_:)` reads what a view shows of it:
some of those frames, copied into an ordinary state that renders under the
ordinary rules while the source goes on costing nothing.

A reading copies only what changed, so a landed value writes nothing, and the
host stops sending once the state channel stops moving. The last frame of an
animation is booked for the end of its window rather than dropped, so the
sample ends where the value did. The copy reads the lanes directly rather than
through the channel's own read: a reading is not a view depending on the
value, and a read recorded mid-render would make whatever element is being
built a reader of a state it never mentions. Several views may read one source
into several states at several rates; each reading has its own window.

## A finger takes a moving thumb

A slider or a stepper carries its `Double` animated. An assignment
(`volume = 1`) sends the thumb there under the law declared for the binding,
and `.motionLaw(.none, for: $volume)` lands it at once. A drag is written onto the
channel's value and destination together, so nothing aims the thumb out from
under the hand holding it; a report raised inside the host's own write is the
host hearing itself, and is dropped. A finger that takes a thumb already moving
ends the old animation where the user put it: its first report zeroes the
velocity and resumes an awaiting move with `.superseded`.

A reading that keeps up with every report is a text an engine following
`$volume` writes, or `$volume.convert { … }`; a body that prints `volume`
renders once per report.
