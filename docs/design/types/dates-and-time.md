# Dates and time

`LocalDate` is a day, `LocalTime` a time of day, `LocalDateTime` the two
together, and `TimeZoneName` names a zone: the model's values, declared in
`StateUIFoundation` and seen through StateUI. The application's `clock` asks
the host for the time and a zone's offset, and a picker of a `Date` asks it at
once.

## Values without a zone

A day a person wrote down is no moment: turned into one it needs a zone, and a
birthday then moves when the phone does. So the three `Local` types hold their
numbers and nothing else - no zone, no offset, no hidden `Date` - and compare,
hash and encode by those numbers. A model that needs the zone keeps its
`TimeZoneName` beside the value. A moment is Foundation's `Date`, which
everybody's models hold already.

They stand in `StateUIFoundation`, which imports the C library and nothing
else, so a package of models builds them with no renderer. What makes them a
control's values - `HostRepresentable`, `LaneValue` - is StateUI's to say, in
extensions beside its own protocols.

Turning a date into text for the user needs a formatter, a formatter needs ICU,
and that is the host's: it writes a picker's day in the user's language. The
types write one fixed shape by hand.

## Integers each way

`LocalDate` is a year, a month and a day; `LocalTime` an hour, a minute,
a second and a millisecond. Each crosses as its integers - year, month, day,
or hour, minute, second, millisecond - which is also how a picker reports them
back, so
the two directions say the same thing and nothing has to agree about which
number is the month. A value read back takes the whole number nearest each number
and refuses any other shape, so a report that does not read leaves the
handler alone. On a carried state each lies as its lanes in the same order.

## A day and a time in one

`LocalDateTime` is a `LocalDate` and a `LocalTime`, two fields and no third:
`$visit.startsAt.date` is a binding a `DatePicker` takes and `.time` one a
`TimePicker` does, so neither needs an initializer of its own for the pair. It
is also what a host's clock answers (`ActToolkit.localDateTime`), one sample of
the day and the time together. Its order is the date's, then the time's, as
written; it says nothing of which moment came first.

## One string where it is kept

Each of the four is encoded as one string in a single-value container, by code
of its own: the synthesized form would write the fields' Swift names into the
data. Reading takes what the text initializer takes, so `09:30` and
`2026-8-2` read; writing gives the full shape, the milliseconds where there are
some. `text` leaves the milliseconds out, so the encoder never writes it alone.

A value is written only where its string reads back as that value
(`WrittenAsText.write`): a negative hour or a thousand milliseconds fails the
encoding, rather than coming back as another time. A day that does not exist is
written, since nothing here holds a calendar: `2026-02-31` is a text of the
right shape. A failed reading names the coding path and what the text should
look like. `TimeZoneName` writes and reads any name: whether a zone is known is
the reader's device's to say.

## Nothing checks the values

Neither type checks that its numbers make a real day or time. February 31st
crosses, and the host reads it as no day at all, which leaves the property
unset: a `DatePicker` goes on showing the date it had. A host reads a time
as a length of time since midnight, adding the three numbers up round the
day (`CalendarArithmetic.clock`), so `LocalTime(hour: 25, minute: 99)`
reaches a picker as 02:39 rather than being refused.

## Whole seconds

A `TimePicker` picks hours and minutes on every platform and sets nothing
finer than a second, so a time picked has a millisecond of 0. The time still
crosses with its millisecond, a fourth number no field shows: a carried state
is read back from its lanes, and one lane short would take the millisecond of
a time the user never touched - out of a scene restored, or a window opened
for that time - as its picker was made.

## One moment in two pickers

A picker of a `Date` is the picker of its day or its time: the same node and
the same members, handed a state derived from the moment
(`Binding.edited`, `DeviceMoment`). The derived state is a conversion with two
sources, the moment and the locale's zone, so either changing works both
pickers out again, no body is built and no event raised. It is kept on the
moment's own storage under the part's name, for each place a picker is made
at; the moment is the one source of them all.

The zone turns as the host says so: at once where the platform tells an
application of it - macOS, iOS, Android - and as the application comes back to
the front on Windows, Linux and the Web, which tell nobody
([facts read again at the front](../host/runtime.md#facts-read-again-at-the-front)).

Its way back reads the moment as it stands then, never one caught at a render,
lays the picked part in and hands the source one new moment, through the
transaction every conversion's way back is ([the way
back](../core/channels.md#the-way-back)). That is why a day and an hour picked
between two frames both land, and why a field beside the moment in its record
stands.

`ZonedClock` is the arithmetic, in the core and once: the day and the second of
the day a zone's clock shows at a whole second since 1970, and the moments at
which it shows a given one. It asks the platform one thing, how far the zone is
from UTC at a second, and decides the rest itself:

- **The moments of a local time** are found by trying the distances in force a
  day before and a day after it. One that reads back as the time asked is a
  moment: none in an hour the clock skips, two in one it repeats. No day is
  86,400 seconds long by assumption.
- **A skipped time is refused.** Moving it an hour on would write a time nobody
  picked. The way back proposes nothing (`BackCandidate.impossible`), the
  picker stands at what the moment makes of it, and a report a state refused is
  no event (`CarriedImage.refusals`), so no handler hears a choice that was not
  made. A moment with nothing to show leaves the picker where it stood.
- **A repeated time** keeps the distance the moment had, so an edit of the
  minutes never jumps an hour; where neither moment has it, the earlier.
- **The same part picked again** gives back the very same moment.

The new moment is the old one and a whole number of seconds: its fraction is
never rebuilt from milliseconds, and is the nearest a `Date` so far from 2001
tells inside the second picked, never the next one. The seconds a field does not set are kept, and
the host says which fields do (`HostLocalClock.setsSeconds`, the Web's), since
a reported zero alone cannot be told from no seconds at all.

Seconds since 1970 are `Int64`: an `Int` on the Web has 32 bits.

The question is asked at once rather than as an act: a picker is described with
a day in hand, and each platform answers in a few instructions - `TimeZone` on
Apple, `java.util.TimeZone`, ICU's calendar on Windows, GLib's zone, the
browser's `getTimezoneOffset`. `RuntimeToolkit.localClock` requires it of every
host. A moment outside the years 1 to 9999, or one the platform has no answer
for, moves no picker and is said on the log.

## Text is not a display format

`text` writes one fixed shape, `2026-08-02` or `09:30:00`, for text an
application composes itself. How a picker writes a day for the user is its
`.format(_:)` - a `DateFormat`, short, medium or long - which the host
applies in the user's language and region; a time picker's is its own.

Reading text is strict. A day reads from `2026-08-02`, with or without the
leading zeros, each part digits alone - an empty part, a plus or a letter is
no day - and a year before the first carries a minus before its digits,
`-0005-03-01`, as `text` writes it, read with its sign as one number, so
every day reads back, the year furthest before the first included, whose
magnitude no `Int` holds; a time from `09:30`, `09:30:05` or `09:30:05.123`, the
fraction exactly three digits. `05.12` would be 120 milliseconds wearing a
12, and refusing it keeps a truncated value visible. Any other shape reads as
nil, so text that is not a date shows up where it is read rather than
becoming a silent midnight.

## The clock is an act

Reading a clock is the platform's business, and the core has none of its
own: Foundation's calendar machinery arrives with ICU. The application's
`clock`, a `SystemClock`, asks the host: one act answers the local day and time
of day as seven numbers - year, month, day, hour, minute, second, millisecond -
with nothing formatted or parsed, read into one `LocalDateTime`, of which
`now()` and `today()` each hand on their part. Nothing is kept between two
calls. The
millisecond lets a clock sleep to the next whole second instead of drifting
past it. The clock is a part of the application's session, as the clipboard
is: an act belongs to a session, never to a type's static namespace.

## Time zones come from the host

Foundation's time zones do not answer the same way on every platform the hosts'
toolchains build for. Apple
platforms answer everything themselves. Android detects no zone until `TZ`
names one: its time zone database is packed in a format Foundation does not
read, so `TimeZone.current` comes up GMT, while a named zone resolves from
ICU's own copy. Windows links only FoundationEssentials, which carries no
zone database, so a named zone is nil there and nothing sets it.

StateUI asks the host instead: the user's zone is a fact of the locale,
`locale.timeZone`, which the host reports as it reports the language, and a
zone's distance from UTC is the clock's act, so either is the same answer
everywhere, the way `application.clock.now()` is the same clock everywhere. The
Gallery's Foundation probe sample shows each platform's answers side by side.
On Android, an application that wants Foundation's own zones sets `TZ` to
`locale.timeZone` before its first `TimeZone` use, since the variable is read
ahead of any detection.

## An offset on a day

`utcOffset` answers a `Duration` rather than a `LocalTime`: an offset can be
negative, a `LocalTime` is a time of day, and `Duration` is the standard
library's own, needing no Foundation. The day decides the answer wherever
summer time does, so the host reads the day at noon, away from the night hours
clocks are turned in. With no day the answer is the offset in effect now - what a
clock showing that zone's time needs, also in the night hour a switch has
not yet passed. The zone crosses as text, because an IANA identifier is
text and names nothing the core knows, and a zone or a day left out crosses
as `.nothing`, meaning the local zone and now; an empty name, or a day that does
not read, fails the act rather than being taken for either.
