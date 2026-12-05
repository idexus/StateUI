# State

`@State` is the one declaration of mutable state (State.swift).
Where it is used decides its role: read in a body, it rebuilds that body when
written; handed to a control or a driven modifier as `$x`, the host carries it
and no body is rebuilt for it. This note covers how a state is stored,
borrowed, carried, kept and provided.

## Storage and box

```text
  @State var count        a State box, rebuilt with its view every render
        |
        v  adopt(from:) - the differ hands a fresh box its predecessor's storage
  State.Storage           the value, its name, its image, its posts; the one
                          object that means "this state" across renders
        |
        v  once a host carries it
  CarriedImage            the value as bytes both sides read (the image)
```

The value lives one level deeper than the box, and that is load-bearing. A
view is rebuilt every render, so its `@State` comes back as a new box holding
the initial value; the differ makes the new box adopt the old one's storage, so
every box that ever stood for this state points at one storage. A handler that
captured last render's box then writes where this render reads. Copying the
value instead of sharing the storage would lose the write of a handler
suspended across a render.

The posts waiting for the UI thread live on the storage, not the box, because
two boxes sharing a storage must share them: posts through either land in one
order. The storage is internal so tests can hold its invariants directly; no
public signature names it.

A binding made from a box lends the box's state as the box holds it, not the
storage it held when the binding was made: one made in a view's initializer,
before the box adopted its predecessor's storage, lends the adopted state - its
tie to the host on its number, its channel, a control's report. What is made
from it reaches the state the same way: a part reads and writes the adopted
whole, keeping the elements it does not write, and a conversion - of one source
or several - holds the storage each source's binding was made from and asks it,
each time, for the storage it stands for: itself, or the one it was given up
for at an adoption while that stands. So a conversion works out from the
adopted state and writes a report back into it, whether made before the
adoption or kept past the box it was made from - a view's conversion kept
across its builds follows the state the box built last holds - and does
nothing once the state is gone. A storage a later box adopted is one the
element keeps, and is given up for nothing from then on, itself least of all:
a view instance rendered again after another adopted its state holds that
state still, and a box standing in two places keeps each place's own. The
storage given up sends what is posted to it on to the
adopted one's queue, what waited there with it: every post has its place in
the order posted, across queues, and the two queues are merged step by step
in that order, a value replacing what waited before it for its part - so the
last post stands whichever queue it waited in; a storage whose queue nobody
made has nothing to send.

A read and a write of a value the host does not carry are `@inlinable`, down
to the storage's fields: the application's module, which knows `Value`,
compiles them for its own type. Called unspecialized across the module
boundary, a read pays for the generic machinery - the value's metadata, its
copies - several times over the read itself; the storage's fields that path
touches are `@usableFromInline` for that reason alone. A carried value's road
stays a call.

## The initial value waits

The expression beside a declaration is held as a closure until a storage nobody
adopted is first read. Evaluated eagerly, it would run on every render of every
view described and be thrown away by the adoption. The value is kept as an
optional one level deeper than `Value`, so a state holding `nil` is told apart
from a state with no value yet.

## The UI thread's state

A state belongs to the UI thread: `State`, `Binding`, `MotionChannel` and everything
that reads or writes them are `MainActor`'s, so a write from another thread
does not compile. On the UI thread a handler's lines run with nothing between
them - `counter += 1` is one step - and a write made while a render runs, by
what it builds, is kept for the next one. A write and the save it records happen together, so
the newer value of a kept state is the one that reaches the store.

## Posting

`$x.post(v)` and `$x.post { … }` are the one door in from another thread. A
post records itself in the state's mailroom and books one job on `MainActor`
for the whole state unless one is booked already; the job takes what waits and
writes it entry by entry, in the order posted, each through a binding to its
part. A value posted to a part drops what waits for that part and for every
part of it, and goes last: the last one posted stands, whenever the job runs -
a title posted after the whole lands over it, the whole posted after a title
replaces it. It drops them back to the last change waiting of a whole the
part belongs to, and no further: that change reads what was posted before it
- `title.post("one")`, a change of the record copying its title, then
`title.post("two")` copies "one" (`Mailroom.drop`, `PartRecordTests`). A
change goes on the last entry when that is its own part's, and
runs over what the one before it left, so a hundred tasks counting with
`post { $0 + 1 }` count every one, in one write. A post is deferred on every
thread, the UI thread too: it is a message rather than a write, and nothing
reads it before its job runs. Its value crosses threads, so it is `Sendable`.

The mailroom is made on `MainActor` the first time the state is lent, and
every binding to the state carries it; its entries wait under its lock.
Coalescing is what makes a value posted ten thousand times from a loop cost one
write and one render.

An entry holds the binding it writes through until the job takes it: kept in
the state's own mailroom, it is a ring only while it waits, and the state is
freed once the job has run. The job is the library's own task, so it belongs to
no handler's run: what it writes may have been posted by several runs, and the
run that booked it being superseded refuses none of it - a superseded run's own
post is refused as it is posted.

## Bindings

Two words say how a view holds a state - `@State` owns it, `@Binding` borrows
it, with the host's reactive channel: the whole of it, or one part. Every
member takes a value, read where the body is built, or a `Binding`, carried
by the host.

A `Binding` holds two closures - read and write - and what it lends
(`Lending`): a box's state as the box holds it now, a storage no box holds (a
conversion's result), or one part of another state (`LentPart`). `$counter`
builds a new binding every time it is written, so two spellings of one state
are two values; the storage is how they recognize each other (`storage`). A
view's inputs compare by it (`lends`), the host's image, the channel and an
engine's following all hang off it, and a post through it waits with the
state's.

A projected binding retains its state storage and can outlive the view or
model that declared it. An application session's state hooks keep the session
weakly: when it is gone, its retained theme or accent binding still changes
its state, while the hook performs no host effect.

`$` lends a capability: a borrower may write the whole value or one property of
it, and a model lent this way may be edited or replaced outright. Handing over
less is done by handing over less - the value to read it, the object to edit
what it holds, one field's binding to edit that field, `$` to do everything
the owner can. A class of `@State` properties is lent the same way; there is
no second wrapper for it.

## Parts of a state

`$profile.name` and `$rows[2]` are bindings to one part of a state - a
property, an element - reached from a `Binding` by a member or an index, and
again from that. There is one type for whatever is lent: a second one would be
taken, or refused, by every member that takes a state.

```text
  Binding<Part>
      |  lends
  LentPart                 whose it is, and the road to it
      |-- LentWhole        the owner's storage as its binding lends it WHEN
      |                    ASKED - after an adoption, the adopted one
      `-- PartRoad         every step from the state: how the part is read out
           |               of the owner's storage and a value sent back in
           `-- PartPath    the road's identity
```

The owner's record is the one truth. A read, a write and a post through a
part go through the owner (`PartRoad.get`, `put`): a write reads the record as
it stands - without recording a read, at every depth - writes the part and
puts the record back, once, so two parts written one after the other keep
each other's values. A road holds no state, only key paths and indices, so the
owner's own storage may keep one without a ring; the owner is asked for each
time, never kept from the moment the binding was made, which is what lets a
part's binding made in a view's initializer reach the state its box adopts.

`PartPath` is the road's identity. Properties written one after another are
one key path, so `$a.b.c` and `$a[dynamicMember: \.b.c]` are one part, while
`$rows[0].title` and `$rows[1].title` are two: a post to one lands in its own
entry, and a child handed the second is described again rather than carried
with the first. The steps as written stay beside it for a post, which
replaces what waits for a part only where the cover shows - a part reached by
other steps than its whole's keeps its place in the order instead, and a
change waiting for a part not shown to be one of the posted part's own - its
whole, perhaps, written `$a[dynamicMember: \.b]` - stops the drop as a change
of its whole does: it is owed what was posted before it.

A road past an object - `$basket.note`, a class's property, or a struct's
that holds a class - writes straight into the object both sides hold (Swift
prefers that overload wherever both fit, and a key path handed as a value's
is asked whether it is an object's). Who says that a part changed is the
road's `hearing`: the owner, for a part of its record; the object, where it is
observable ([an observable model](#an-observable-model)); nobody past any
other object - a read then records the owner's own read, and what a property
of a `@State`-declaring class reads - and nobody under a conversion's result,
which is worked out, not kept.

## A part's source

A control, a driven modifier, a conversion, an engine, a channel and a body
that reads while a build records all need more of a part than its value: an
image, a stamp, readers. That is the part's source - a `State<Part>.Storage`
like any state's, so everything that takes `binding.storage` takes a part
unchanged - made at the first use that needs one and found by the owner's
storage and the road (`Parts`, on the owner). Two views, two lines and a
rebuild meet one source, one image, one number.

```text
  owner's storage ---- Parts ----(weakly)---- PartSource ---- part's storage
        ^                                                        |
        |   refuses: the owner's word on the record with the part replaced
        `-- keep:    the record written once ---------------------'
```

Who holds it: the element being built, as a conversion's derived state is
(`DerivationScope.hold`). The part's storage keeps its source
(`Storage.ofSource`), the owner's table knows the source weakly and the source
knows its owner weakly, so neither outlives what uses it - and a row's last
element, which the source's road keeps to answer a read once the row is gone,
goes with the field's last user (`PartRecordTests`). A source asked for
outside every build has nobody to hold its storage: the source keeps it, and
the owner's table the source.

One part is one source, however its road is written - with one exception. A
source made for a spelling that hears nothing
(`$holder[dynamicMember: \.model.title]`, a struct's key path through an
object) writes nothing back and follows nothing; the spelling that hears
(`$holder.model.title`) finds it under the same identity and takes its place
in the table, and the next build hands the first control the source that
hears too (`Parts.source`).

Every value the owner takes for good ends in one place, whichever road it
came by - a write, a snap, a host's report, a movement's destination, a
conversion's publication, a kept value landing (`Storage.taken`). There each
part with a source takes what the record now holds of it: nothing where it
compares equal, so its lanes, speed and stamp stay; a destination under its
own motion for a program's write; at once and still for a landing. A part
whose type does not compare is written and its readers asked. Whether a
part's type compares is asked at run time, of the type as `Any.Type`, in a
function never inlined (`PartSource.swift`): asked of a type the optimizer
knows, the cast is folded into the caller's specialization, and the Windows
toolchain's compiler, built with assertions, dies on that in a release
build. A write that
names the part - `$draft.progress.wrappedValue = x`, a `@Binding` - is the
part's write even where equal, so an engine following it wakes;
`draft.progress = x` hands the wrapper the whole record and wakes only the
parts that changed.

Every value the source takes by another road than the binding's write - a
control's report, a channel's move, a conversion's way back - reaches the
owner through the source's own `refuses` and `keep`: the owner's validator is
asked about the whole record with the part replaced, the record is written
once, and the source then stands at what the owner holds of it - a setter
that rounds is heard. A record refused leaves the source, and its control,
where they stood.

A part that follows nothing has a source too, for a control to show: the
value as it stood when the build handed it on, laid again at each build,
written back nowhere - and said once.

## A field that is an axis

A state of several numbers the host animates - a `LayoutParameters` - is one
channel of a lane an axis. A field of it that is one of those axes,
`$table.zoom`, is that lane, not a state of its own: what moves the field
moves the layout on the whole, frame for frame, and a write of another field
takes its own lane and leaves this one where it is.

```text
  $table                 the owner's storage, animated lane by lane
  $table.zoom            LentPart: the road \.zoom from the owner
      Binding<Double>.axis
          the road is properties alone from the state itself  (PartIdentity.properties)
          the owner's storage is an AxisOwner                 (its value a LayoutParameters)
          the owner's axes name that key path                 -> StateAxis(owner, lane)
          anything else                                       -> the binding's own state, its one lane
```

The road is compared as one key path, so an axis a field deep
(`\.arm.length`) is found whether it is written step by step or in one. What
is no axis keeps its own source and its own channel: a field the axes do not
name, a field of a record the host animates no lanes of, a position, a field of
a conversion's result.

A layout may be placed by one such field - `MotionLayout(…, parameters:
$pair.zoom)` - and then that lane is the layout's one axis: registered on the
owner's image with the lane as any property is, asked by the host at that
lane's number (`MountedElement.programSamples`), resting by that lane alone,
and moved by a hand's value of the same state and lane
(`MotionLayout.owned`). A sibling field is no axis of that layout.
A mapped axis measures the front view along the
translation direction the host requests, including for a hand on a wrapper.
A layout placed by a computed field outside `axes` uses the field's own
source. A hand on an owner lane can still move that lane in points, while
the layout reads its scalar parameter from the computed field.

The parameters are their axes. Carried, the state lives on its lanes and is
rebuilt of them (`LayoutParameters.init(carried:)`): a field no axis names is
one worked out of the axes, never a stored one, which the lanes could not
say. A value that holds more than its lanes is said as the host comes to
carry it, and in a debug build at each write after (`saysWhatItsLanesLose`).

Everything that would carry the field carries the owner's lane instead:

- **A hand** - `.value($table.zoom, gesture:)` - holds that lane.
- **A control or a driven property** - `Slider($table.zoom)`,
  `.width($table.zoom)` - is registered on the owner's image with the lane
  (`StateAttachment.lane`, told the host as `HostStateAttachment.lane`). The
  axis is asked before the field's storage is reached: reaching it would make
  the field a source and a channel of its own. The property reads its one
  lane as a number, which is what every lane of such a state is.
- **A command through the field's channel**, `$table.zoom.motionChannel`, is
  the owner's movement with that number alone sent on
  (`AxisOwner.move(lane:to:under:)`), under the law declared for the
  field, and a stop stops that number alone. Sent where it is going already,
  that number alone begins again: the other axes' destinations are not said
  again, so a hand holding one keeps it. An engine's movement is one
  movement: the stop of an axis it moves stops it whole, the owner's fields
  following where it stands, and the stop of an axis at rest stops nothing
  (`AxisCommandTests`).
- **A law**, `.motionLaw(_:for: $table.zoom)`, is that lane's
  ([a law for a binding](channels.md#a-law-for-a-binding)).

The field has no channel of its own: `$table.zoom.motionChannel` commands that
lane of its owner's channel, since nothing shows the field apart from its
owner.

## An element gone

A binding to a collection's element - `$rows[2]`, `$rows[2].title` - may
outlive the element: a handler keeps it while the list shrinks under it.
Every road through it answers alike, said once: a write and a post are
dropped, and a read answers the element as it stood the last time the road
reached it - at its making or at any read since (`LastElement`) - so the
caller carries on, as with any value the library could not use. A binding
made for an index the collection never had has nothing to answer: its read
stops the program, naming the part. Its source stands as it stood while the
position is gone - a control's report for it is refused as a value its owner
refuses is, said once, and the control put back (`PartRoad.lost`) - and takes
what stands there once the collection has the position again. What stands
there then is another element: the source is renewed as a property of an
exchanged model is ([an observable model](#an-observable-model)), so what
the host says before it heard is of the element before and is refused. An
index is a position, never a row: handing an element's
identity rather than its index is what keeps a binding from going stale.

## Reading without recording

`Binding.standing` reads the value without recording a dependency - a
part's through its road. It is what
the machinery of a write uses - `move`, `stop` and a put under `.none` read
what they are about to change - because a write reading its target
is not a view depending on it. Recording would be worse than useless: a
completion answered while a render runs resumes the handler inside that build,
so the read would land in whatever element's scope is open and make it a reader
of a state it never mentions.

## Model state

A `@State` declared inside a class is reached through the wrapper's
enclosing-instance subscript: Swift routes the property through the wrapper's
type with the instance in hand. The value is the storage's, read and written as
`wrappedValue` would, so `profile.visits += 1` rebuilds the closures that read
`visits` and none that read `name`.

The instance buys the name. The reflection walk that names a view's states
stops at a reference, so the first access through any of a model's states
reflects the instance once and names every state it holds by its property;
every access after that is one nil check. The subscript is declared in the
class body, not in an extension: the compiler looks it up on the wrapper's own
declaration and silently passes over one in an extension, and the property then
goes through `wrappedValue` unnamed.

The model's own `$name` is the property's state - carried by the host when a
control is handed it. `$profile.name`, through a key path, reaches the
property through the state holding the model: a road past an object
([parts of a state](#parts-of-a-state)).

## Carried state

A state handed to a driven modifier, a feed or a two-way control is carried by
the host on an image (`CarriedImage`, CarriedImage.swift). The image
is made the first time anything asks, from the value as it stands, and kept on
the storage - a box is remade every render, and the number the host quotes the
value by is issued against the image. From then on the value lives on the
image: reads decode its lanes, writes lay theirs, and the box's own hold is
empty, because two homes for one value would be two answers.

A carried state and one only read in bodies cost differently: handing `$x` on
reads nothing at build, so it makes no body a reader, and a value the host
moves sixty times a second costs a render only where a body prints it.

## Two images side by side

An image has one shape: the value's own lanes (a feed, a text, a plain value)
or a channel's (`ChannelLanes`: a driven property, a slider, a scroller). A
state the host animates and also sets as it stands - a width a bar travels to
and a slider's maximum - has both, each with its number: the channel image,
which a presentation receiver is tied to, and the value's own beside it
(`standingImage`), which a discrete receiver is tied to.

The value's image holds the destination. It is handed every destination as
this side comes to know it - a write, a movement, a stop, a snap, the host's
report, a conversion's publication - at the one place that knows it
(`Known.destination`), so the discrete receiver shows where the state is
going at once, while the bar is on its way. What a control reports through it
lands the state: where it is, where it is going, standing still.

Either order of mounting gives the same pair. A value image that stood first
stays the value's, numbered or not, and the channel has an image of its own;
a value image asked for after the channel one is made then. Nothing is reshaped.
Each image counts its own consumers, so a channel stands while a presentation
receiver does - the slider's maximum alone opens none - and a write with
nothing to animate it lands. A model exchanged renews both.

A feed is the exception. The host writes it - what an element's own host
measures - so it stands beside no channel image, and a state handed to both is
refused with a complaint: declare a second state for what is animated.

The trap is one image read as two shapes: a discrete receiver handed a
channel's lanes shows where the value has got to, not where it is going
(`StandingImageTests`, `DiscreteReceiverCycleTests`).

## What a host reads lanes as

A value that lies as numbers is a `LaneValue`, and its type says what a host
reads its lanes as: numbers, a Boolean, a choice, a color or a material
(`LaneKind`). A registration takes the kind from the value it is handed and
the patch carries it beside the state's door, so a value said from a state
reaches the control as the same value said directly - `Toggle($x)` a Boolean,
`.horizontalAlignment($side)` a case, an application's own `Bool` member a
Boolean too. A host reading lanes by the property's name would know only the
names it lists, and any other member would arrive as a number.

Text is no `LaneValue`: it has no lanes, and it goes through the text door
alone. `plain` and the lane form of `setValue(_:on:as:)` refuse it by type;
its own form takes `.oneWay` and `.twoWay` alone - words are never animated and
never fed.

## Three protocols, three capabilities

A value's protocols are what the API refuses it by, each a capability the
compiler checks: `CarriedValue` rides a state - lanes or text, what
`Binding.convert` makes; `LaneValue` lies as lanes - what a lane property and
a twin take, so text cannot reach the lane door; `ChannelValue` has a half way -
what a channel (`motionChannel`), `samples` and `.motionLaw(_:for:)` take, so a
`Bool` asked for its channel does not compile. Folding the first two into one protocol with a
text kind would leave a generic caller to choose the door at run time, by a
value a type decides now. An application's own value conforms to `LaneValue`,
or `ChannelValue` to move on a channel; text is `String`'s alone. Every conversion
reads alike: `carried` and `init?(carried:)`, `memberValue` and
`init?(memberValue:)`, `persistentValue` and `init?(persistentValue:)`.

## What the host writes back

A host write is a write: it ends where this side's do, and the storage decides
by its readers. A host that writes back the value this side last wrote - a
switch reporting where it already stood, an animation landing on the
destination this side sent - asks for nothing. The storage keeps the bytes or
the destination it last knew and compares against them.

On a channel image the host's writes are told apart by lane. A moved
destination is the state's own value moving (a drag, a press): every reader is
asked. A frame of an animation moves only the value and velocity lanes: no
body is asked - an engine sampling the state runs and a reading is told
(channels.md).

## A state nobody wears

While a state has no consumer - before the first element shows it, and again
after the last one leaves - nothing animates it: it has a value and a motion,
no sample and no speed. A state's number stays once issued, so what counts is
its consumers: the differ counts every property of a live element driven by
it and every engine sampling it (`CarriedImage.consumers`), one more as each is described, one fewer as it goes
or its element leaves. With none, a write puts the value at the destination as
well, standing still, so a view described later shows it from its first frame,
and a move answers `.notStarted(.noConsumer)`. A state an engine animates
lands the same way while no engine is registered for it. A move sent while
the state was shown, whose last consumer leaves before a host animates it, ends
as the walk that took the consumer away ends - the value at its destination,
standing still, its waiter told `.detached`: the host's channel went with the
consumer and would answer nobody. A consumer leaving one place for another in
the same walk keeps the move going (channels.md, a channel's life).

## Themed colors on a carried state

A color pair (`Color(light:dark:)`) - or any value wearing the theme, a
material holding one - written into a carried state keeps the
pair on the storage, and the image holds the half in force: lanes are one
color. The state lays the value in the theme in force (`ThemeInForce`),
handed to the value rather than read by it, so a value's conversion depends
on nothing but its arguments; a value's own `carried` is its lanes in the
standard theme - the light half, the application's first accent. Every driven modifier that hands the state on reads the theme as it
does, which makes that element the theme's reader; a theme change builds it
again, and the host animates the color to the other half. A movement sent to
a pair keeps that pair, as a write does; one sent to a single color lets it
go, and so do a stop and the host moving the value somewhere else.

## A material on a carried state

A `Material` lies as lanes of its own width (`LaneKind.material`): its kind -
none, a color, a gradient, a blur, glass - then what that kind is made of,
every color four lanes in the theme it is laid in. A pair lies as its half in force, a
half that is none as nothing; a blur and glass lay the stand-in color of the
theme in force too, so a theme turning changes the bytes and the host shows
the other half. A material, a color pair and the accent are each a value
wearing the theme (`ThemedValue`): the storage keeps it whole and the
element handing it on reads the theme, as for a color pair above. A material
is shown as it stands, never animated: `.background($material)` is a plain
channel, while `.background($color)` stays a channel the host animates.
Lanes that are no material - a kind, a count or a choice that is no whole
number, or none a material has, or more than the lanes hold - read as nil, so
a host shows nothing of them rather than trapping.

## A write that lands

`Binding.land` writes a report - a value the platform measured or the user
moved - so that it lands where it is rather than animating there: value,
destination and a speed of nought together. It is a value coming in like any
other: admitted first (`Storage.admits`), the state's readers asked, and the
storage's `keep` run - a window's value snapped to is the value the window
is about.

## Kept state

`@State(persistentKey: .key)` is an ordinary state that is also kept. Reading
a state is synchronous, so the value has to be in memory as the state is made.
A platform's store is read key by key, each with its kind, and a key says both
- its name, and its value's type - so the store is read by the key itself, the
moment its first state claims it:

```text
  1  the host gives the core its store's reader   HostBoundary.readsKept
     as it starts, before the first render
  2  a state claims its key: the reader is asked  PersistentStore.claim
     by the key's name and kind, synchronously
  3  what it answers lands in the storage before the state is first read
```

A key the store has nothing under reads nil, and the state keeps the value
written beside its declaration - which is where the default can be seen. A key
claimed before the reader came - a state made before the host started - is read
as the reader is given, still ahead of the first view. Nothing lists the keys
in advance, so no key can be left out of a list.

A value whose type lays itself over the standing one (`LaidOverDeclaration`)
does so on every road into a state - a store's landing, the persistent store's
and a scene's alike, and every write - in one place, the storage's `value`,
by a laying the storage sets once as it is made for such a type; no other
type's write pays for it. A workspace's layout read back lands over the
declaration standing there: one kept by an earlier version keeps the openings
today's declaration makes and none it no longer names
([a layout kept](workspace.md#a-layout-kept)). A second state under the key
shares the first's storage, so the value is laid once, over the first
declaration.

A write lands in memory at once and marks the key, whoever makes it: the
program, a control through the state's binding, or the host reporting what the
user typed or moved into the control carrying the state - the key is marked by
the storage itself, on every road a value comes in by, a moving value by where
it is going. The saves go out as one act
per key per take, sorted by name, holding the last value: a key written five
times inside one handler is saved once. It is a collapse per drain, not a
delay. The store asks the host for a turn as it records a save, and a
scene's record as it records a value, as the act queue does for an act sent
(concurrency.md#the-doorbell): whoever holds the work rings, so every road a
value comes in by - a write, a landing, a movement's arrival - wakes the host
alike, and none has to remember to. Waiting saves count as pending work,
because a kept state nobody reads asks for no render and its save must not
wait for the next event.

The hook that marks the key - the storage's `keep`, run on every road a value
comes in by - serves two more states whose every write must leave the core: a
window's value, which retargets its window (scenes.md), and the application's
theme and accent, which reach the host as the acts that set them. A control
handed `application.$theme` writes the state, and the host is told as if
the application had assigned it.

A state may refuse a value before it lands - the storage's `refuses`, asked
through one door, `Storage.admits`, on every road a value comes in by: a
write and a post (`admitsWrite`, once the run's admission is answered), a
movement (`Binding.send`, which starts no channel), a landing
(`Binding.land`), the host's report, and a conversion's way back - a report
two sources share lands on both or on neither, and the derived state goes
back to what they hold (channels.md#conversions). A setter cannot throw, so the
refusal is said once, and the state, its keep and its readers stand as they
were. The host's report is on the board before the storage hears it, so a
reported value the state refuses is put back - the bytes it last knew, a
channel's known destination landed still - which the host hears at the next
cycle as any write: its control returns to the value that stands. A window's
value refuses one another window of its kind is open for (scenes.md).

One key is one piece of state: two views declaring a key share its storage, so
a write in one rebuilds the readers in the other. The first state to claim a key
decides the storage, and only it reads the store.

A key is typed by its value - `PersistentKey<Appearance>` - so a state of
another type than its key's does not compile. Two keys giving one name to
different types stop the application as the second is claimed: one name in the
store holds one value. The
label `persistentKey:` is the argument's own type, lowercased, as `sceneKey:`
is: there is one kind of state, and the brackets say only what else
is true of one. The unlabeled position already means the initial value.

## Scene-kept state

`@State(sceneKey: .key)` keeps a value per scene, handed back with the scene
when the system restores the application's windows. A view is a value made
before the walk decides where it stands, so the state is paired with its scene
by the build that finds it there; one made inside a scene's build - a model a
scene's state creates - claims at once. Each scene record keeps its own
storages, restored values and waiting saves, which go out as one act per key
per take (scenes.md). A scene keeps any `Codable` value - `SceneKey<Value>` -
as its JSON text (`JSONText`), which the host keeps as it is given; a kept
text that no longer reads as the key's type leaves the declared default.

## The environment

`.environment(object)` provides an object to a subtree, and
`@Environment var x: T` on any view below resolves the nearest object of that
type: the annotation is the key, so there is nothing to spell and nothing to
collide. What the library offers is read by its name, `@Environment(\.window)`,
a name for its object's type, so both resolve through the same stack. Nothing
about it crosses to the host.

```text
  .environment(obj)   stored on the node, outside the patch
  the differ          keeps a stack of provided objects as it walks, in both
                      walks, and fills each @Environment slot BEFORE the body
                      builds; refilled on every build - to nothing where no
                      provider stands any more - and never adopted
  invalidation        untouched: reading a provided object's @State records the
                      read as for any object; the provider only passes a
                      reference, so only replacing the object rebuilds it
```

A carried view's inputs cannot see a provider above it replacing its object, so
the differ compares a snapshot of the visible providers too
(identity-and-diffing.md). What the library offers - the device, the locale
and the three sessions - is there
without anybody writing `.environment()`; a slot nothing filled answers the
standard provider of its type, which is what lets the application itself
declare `@Environment`, its `init` and `body` running outside the differ. A
type neither provided nor standard stops the program with its name: an
environment that silently answered nothing would be the failure this library
refuses everywhere. An `@Environment` has no projected value: the object is the
ancestor's to provide, so nothing replaces it from below, and a control is
handed one of its properties as any object's - `context.$note`, where the
class declares `@State var note`.

## An observable model

A model another package owns - Swift's `@Observable` - is held in a `@State`
as it is, and a road past it is heard (`PartSpeaker.object`): the object says
when a property of its own is about to change. Observation is no second way to
say which body is built - a scope armed around a build merges every read made
under it into that build's, so an ancestor would be built for what its
descendants read. It is one more source of changes for a part's source, armed
around the read of that one part alone.

```text
  a consumer takes the part's source      Parts.source -> hear
        |
        v
  ObjectHearing, armed once               withObservationTracking { road.get(owner) }
        |   the model says a property changes (before it does, on the writer's thread)
        v
  a job of the UI thread's, after the setter       ObjectHearing.spoke
        |
        v
  the source takes what the model holds, as a      PartSource.heard: catchUp, then hear again
  program's write is taken, and hears again
```

A hearing is armed only when something takes the part's source, and one
hearing serves a part and the objects its road passes (`PassedObjects`, every
object from the state to the model - `$deck.track.title` passes the deck and
its track): Observation hands back nothing to cancel with, so a hearing armed
stays armed in its objects until one speaks, and a source that comes back to
those very objects before that finds it, whenever it was armed
(`Parts.hearings`, the first of a part's the one it is heard by now) - models
exchanged back and forth are each heard once. It knows the table, the owner
and the objects weakly; spoken to with no source standing, it is dropped and
nothing is armed again. Several writes of one turn are one hearing and one
read, of the last.

The source also takes what the model holds whenever it is asked for
(`Parts.source`), so a conversion read straight after `model.progress = 0.5`,
in the same handler, is worked out from it; the job that follows finds nothing
to publish and only hears again. A part whose type does not compare takes
nothing by being asked: with nothing to tell a change by, the read of a build
would be a write, and the build its own reader's cause. Its model's word is
what says it changed (`ObservedRoadTests`).

A write through the binding, and a control's report, run the property's setter
once (`ObjectRoad.put`); the source is then sent to what the model kept, which
is what a setter that rounds is heard by. A way back into a model's property
is refused before the setter runs: an object has no record to lay the value in
beforehand ([the way back](channels.md#the-way-back)).

The state coming to hold another object is the owner's write: the source reads
the objects its road passes now (`PartRoad.passed`). Where one on the way is
another - a root exchanged for one that holds the same model - the part is
heard through the new one from then on. Where the model itself is another
object it stands at the new model's value at once and still, whatever the old
one held, and hears the new model. The hearing armed on the old model has been
taken the place of: what the old model says afterwards changes nothing. What
moved was the old model's too (`CarriedImage.renew`): whoever waits on a
movement of the part hears `.detached` - where the new model stands exactly
where the old one was going as well - and the cycle's next change of the
state says `renewed`, on which the host ends its animation unanswered and
every hand holding the state lets go
([a write of the program](../host/interaction.md#a-write-of-the-program)).
That change crosses whether or not a lane moved - two models may hold the
same - and until it has, whatever the host reports of the state speaks of the
model before and is refused (`Renderer.hostReported`): a gesture's word made
before the swap and committed with the next frame writes nothing. The host's
word may arrive before the exchange's own - a model exchanged inside its
model says so in a job of the UI thread's - so the source is asked for its
model as the report arrives (`CarriedImage.speaksOfTheModelBefore`). A report
made once the host was told is the user's on the model the control shows. A
setter that puts another model in its own place is the same case, met inside
a write: what was written went to the model it was written to, and the new
one keeps what it held.

A model's reads and writes are the UI thread's. Its word comes before the
write is done, on the writer's thread, so a write from another thread may be
read too early: it is said once, and read all the same. A superseded run's
write past an object is refused before the setter, as a state's own write is
(`LentPart.write`), and so is one made by a conversion's arithmetic, which
reads its sources and writes nothing.

A road written as one key path through two objects -
`$rig[dynamicMember: \.dial.level]` - passes the first alone: a key path
does not say which objects it crosses. The dial exchanged is heard, as a
change of the value; that it is another model is not known, so a movement
goes on and its handle stands. Written step by step, `$rig.dial.level`, each
object is passed and the exchange ends both (`ObservedRoadTests`).

Past an object that is not observable nothing is said, and no part follows;
a `@State`-declaring class's own property is `object.$field`, never a second
channel guessed from a key path.

## Sendable

`State`, `Binding` and `MotionChannel` are `MainActor`'s, which makes each
`Sendable` by its type: a binding handed to a task can be posted to, and
nothing else. Nothing promises more than the compiler checks: what other
threads share - a mailroom's waiting entries, the executor's queue, the
application's events raised and waiting, the complaints said - stands inside a
`Mutex`, and a run's superseded flag is an atomic
(concurrency.md#what-stands-behind-a-lock).
