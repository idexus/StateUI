# Dates and time

What a person writes on a form - a birthday, an opening hour - is one thing, and
a moment everybody shares is another. Choose the type by what you keep, and the
rest follows: the picker, what is saved, and what a journey to another time zone
changes.

## A day, a time of day, or a moment

| You keep | Type | From | Its picker |
| --- | --- | --- | --- |
| a birthday, a day off | `LocalDate` | StateUI | `DatePicker($day)` |
| an alarm, an opening hour | `LocalTime` | StateUI | `TimePicker($time)` |
| a visit, by the clock on that wall | `LocalDateTime`, with a `TimeZoneName` beside it | StateUI | one for its `date`, one for its `time` |
| a meeting, one moment for everybody | `Date` | Foundation | both, on the one `Date` ([One moment in two pickers](#one-moment-in-two-pickers)) |
| a delay, a length of time | `Duration` | Swift | - |

A date on a form is not a moment. Four types say what a person writes down,
each a whole value and none of them holding a time zone:

- `LocalDate` is a calendar day: year, month and day - a birthday, a day off;
- `LocalTime` is a time of day: hour, minute, second and millisecond - an
  alarm, the hour a shop opens;
- `LocalDateTime` is the two together, `date` and `time` - a visit written in
  the surgery's own clock;
- `TimeZoneName` is a zone by its IANA name, `"Europe/Warsaw"`, kept beside
  a value that needs one.

```swift
let due = LocalDate(year: 2026, month: 9, day: 30)
let alarm = LocalTime(hour: 7, minute: 30)

VStack {
    DatePicker(due)
    TimePicker(alarm)
    Text("Due \(due.text) at \(alarm.text)")
}
```

**Local** says whose clock the value is written in: the one on the wall where
it is read. The value holds its numbers alone, with not so much as an optional
zone, so nothing about it changes when the device's zone does. Carry a phone
from Warsaw to New York and a stored birthday is still 1 June, and the alarm
still 07:30. A meeting is another matter: everybody joins it at the same
moment, which is Foundation's `Date`, and that moment is another hour in New
York, sometimes another day:

| Kept as | In Warsaw | The same value in New York |
|---|---|---|
| `LocalDate(year: 1990, month: 6, day: 1)` | 1 June 1990 | 1 June 1990 |
| `LocalTime(hour: 7, minute: 30)` | 07:30 | 07:30 |
| `Date`, 1 June 2026 at 22:30 UTC | 2 June, 00:30 | 1 June, 18:30 |

What reads the clock follows the device: `application.clock.today()` and
`now()` asked again after the move answer in the new zone.

The three `Local` types compare by their numbers in order, `LocalDateTime` by
its date first. Which of two moments in different zones comes first is a
question for two `Date`s. `@State` holds any of them, and a picker takes a
`LocalDate` or a `LocalTime` with no formatter between. Their text forms are
invariant:

- `LocalDate.text` is `YYYY-MM-DD`;
- `LocalTime.text` is `HH:MM:SS` and omits milliseconds.

The string initializers of `LocalDate` and `LocalTime` accept those forms
(`LocalTime` also accepts `HH:MM` and `HH:MM:SS.sss`) and return `nil` for
another shape. Initializers do not validate whether the numbers form a real
day or a normalized time. Validate authored or external data before handing it
to a native picker.

A picker shows and sets no millisecond. A time handed to one stays whole, its
millisecond with it, until the user picks another; one picked has a
millisecond of 0.

### Kept and sent as text

All four are `Codable`, and each is one string wherever it is encoded: no
field's name and no language of the device shows in the data.

| Type | Written | Read as well |
|---|---|---|
| `LocalDate` | `"2026-06-01"` | `"2026-6-1"` |
| `LocalTime` | `"07:30:00"`, `"16:30:15.237"` | `"07:30"` |
| `LocalDateTime` | `"2026-12-24T14:30:15.237"` | either part as it reads alone |
| `TimeZoneName` | `"Europe/Warsaw"` | any name, a zone this device has never heard of included |

The milliseconds are written where there are some, so a value read back is the
value written. Text of another shape, a zone's suffix such as `Z` or `+01:00`
included, fails the decoding and names the field; a value no such text says -
a negative hour, a thousand milliseconds - fails the encoding.

```swift
import Foundation
import StateUIFoundation

struct Visit: Codable, Equatable, Sendable {
    var startsAt: LocalDateTime
    var timeZone: TimeZoneName
}

let visit = Visit(
    startsAt: LocalDateTime(
        date: LocalDate(year: 2026, month: 12, day: 24),
        time: LocalTime(hour: 14, minute: 30, second: 15, millisecond: 237)),
    timeZone: "Europe/Warsaw")

// {"startsAt":"2026-12-24T14:30:15.237","timeZone":"Europe/Warsaw"}
let saved = try JSONEncoder().encode(visit)
let read = try JSONDecoder().decode(Visit.self, from: saved)
let isSame = read == visit
```

Three texts of one time are three things: `text` for a line the application
composes, a picker's `.format(_:)` for the user's own way of writing it, and
the encoded string for data.

## One moment in two pickers

A [DatePicker](../controls/DatePicker.md) edits a day and a
[TimePicker](../controls/TimePicker.md) a time of day. A meeting is one moment
for everybody who joins it, wherever they are, and its type is Foundation's
`Date`. Hand the same `Date` to both. The model needs no field for the day and
none for the hour, and knows nothing of StateUI:

```swift
import Foundation
import StateUI

struct Appointment: Codable, Sendable {
    var startsAt: Date
}

struct AppointmentEditor: View {
    @State private var appointment = Appointment(startsAt: Date())

    var body: some View {
        VStack {
            DatePicker($appointment.startsAt)
            TimePicker($appointment.startsAt)
        }
        .spacing(8)
    }
}
```

For a birthday, an alarm or an opening hour, which are the same wherever the
device goes, keep a `LocalDate` or a `LocalTime`: [a day, a time of day, or a
moment](../concepts/dates-and-time.md#a-day-a-time-of-day-or-a-moment) says
which to choose.

The two show the day and the time the moment falls at in the device's time
zone. Each writes the one `Date`:

- **A day picked keeps the time,** to the fraction of a second, and a time
  picked keeps the day. A field that sets hours and minutes keeps the seconds
  too; the Web's shows the seconds where the moment has some, and sets them.
- **Two picks in a row both land.** The second goes into the moment the first
  made, whether or not anything was drawn between.
- **Each hears its own user.** `.onDateChanged` is given a `LocalDate` and
  `.onTimeChanged` a `LocalTime`, after the moment is written. The other picker
  follows and says nothing.
- **A new time zone moves the pickers, not the moment.** They show it in the new
  zone and no event is called. macOS, iOS and Android do so at once; on Windows,
  on Linux and in a browser the pickers follow as the application comes back to
  the front.
- **The moment may live in a class.** `DatePicker($model.startsAt)` edits a
  property of an `@Observable` model, through its setter.

Where clocks are turned, a time of day may not exist, or may come twice:

| Picked | What happens |
| --- | --- |
| a time the clock skips that day - 02:30 in Warsaw on 29 March 2026 | refused: the moment stays as it was, the picker goes back to what it showed, no event is called, and the log says why |
| a time it shows twice - 02:30 there on 25 October 2026 | the one at the same distance from UTC as the moment had; where neither is, the earlier |
| the day or the time it already shows | nothing moves, in a repeated hour either |

So the moment you hold is always a real one. `.minimum` and `.maximum` take a
`LocalDate` on a picker of a `Date` too.

### Editing in another zone than the device's

Both pickers of a `Date` use the device's zone, and setting
`Localization.timeZone` does not change them. To edit an appointment in Tokyo
from Warsaw, keep the moment and the zone's name, hand the pickers a
`LocalDateTime`, and go between the two with Foundation's `Calendar` in that
zone. This editor sets the minute; saved with nothing changed, the moment stays the
one it was, its seconds and its place in a repeated hour included:

```swift
import Foundation
import StateUI

struct ZonedEditor: View {
    @State private var startsAt = Date()
    @State private var draft = LocalDateTime(
        date: LocalDate(year: 2026, month: 12, day: 24), time: LocalTime(hour: 9, minute: 0))
    @State private var problem = ""
    private let zone = TimeZone(identifier: "Asia/Tokyo")

    var body: some View {
        VStack {
            DatePicker($draft.date)
            TimePicker($draft.time)
            Button("Save", action: save)
            Text(problem)
        }
        .onCreated { show(startsAt) }
    }

    private var calendar: Calendar? {
        guard let zone else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private func show(_ moment: Date) {
        guard let calendar else { return problem = "This device does not know the zone." }
        let read = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: moment)
        draft = LocalDateTime(
            date: LocalDate(year: read.year ?? 1970, month: read.month ?? 1, day: read.day ?? 1),
            time: LocalTime(hour: read.hour ?? 0, minute: read.minute ?? 0))
    }

    private func save() {
        guard let calendar else { return }
        let asked = DateComponents(
            year: draft.date.year, month: draft.date.month, day: draft.date.day,
            hour: draft.time.hour, minute: draft.time.minute)
        func isAsked(_ moment: Date) -> Bool {
            calendar.dateComponents([.year, .month, .day, .hour, .minute], from: moment) == asked
        }
        guard !isAsked(startsAt) else { return problem = "" }
        // A time the clock skips that day is no moment: the calendar would move it.
        guard let moment = calendar.date(from: asked), isAsked(moment) else {
            return problem = "The clock skips that time there."
        }
        (startsAt, problem) = (moment, "")
    }
}
```

Test the two days the zone turns its clocks. A time that comes twice is one of
two moments: say which one you mean, or keep the distance from UTC it had.

## Host clock and time zones

The zone the user is in is a fact of the locale, `locale.timeZone` - an IANA
name the host keeps, nil until it has said. The clock is the application's,
`application.clock`, a `SystemClock`: its acts ask the host, which owns the
clock and the zone database, so the answer is the same on every platform:

```swift
struct WorldClock: View {
    @Environment(\.application) private var application
    @Environment(\.locale) private var locale
    @State private var said = ""

    var body: some View {
        Text(said).onCreated {
            var today = try await application.clock.today()
            var now = try await application.clock.now()
            // Midnight passed between the two readings: the hour is read anew.
            let after = try await application.clock.today()
            if after != today { (today, now) = (after, try await application.clock.now()) }
            let here = try await application.clock.utcOffset()
            let winter = try await application.clock.utcOffset(
                of: locale.timeZone, on: LocalDate(year: 2027, month: 1, day: 15))
            said = "\(today.text) \(now.text) · \(here.components.seconds) seconds from UTC, "
                + "\(winter.components.seconds) in winter"
        }
    }
}
```

`utcOffset(of:on:)` returns a `Duration`, negative west of UTC. With a day it is
the offset at noon there on that day, with none the offset now; with no zone it
is the user's own. Do not convert a time of day by it: on a day the clocks turn,
01:30 and noon have different offsets.

`now()` and `today()` are two readings, so around midnight they may fall on two
days. A view that shows both asks for the day again after the hour, as above.

These calls throw: for a zone the platform does not know, which a name kept in
a model may be, and where the host does not implement the act. Say so rather
than putting a guess in the answer's place:

```swift
struct OfficeHours: View {
    let zone: TimeZoneName
    @Environment(\.application) private var application
    @State private var said = ""

    var body: some View {
        Text(said).onCreated {
            do {
                let offset = try await application.clock.utcOffset(of: zone)
                said = "\(zone) is \(offset.components.seconds / 60) minutes from UTC"
            } catch {
                said = "No offset for \(zone): \(error)"
            }
        }
    }
}
```

## Which module to import

StateUI is built on `StateUIFoundation`, a small module of its own package: the
platform's C library behind one import, and the four types above. Apple's
Foundation is the application's to add. The library takes one type of it,
`Date`, for the two pickers that edit a moment.

Choose by the job. Where a file needs two imports the table names both.

| What you are writing | Import | Types |
|---|---|---|
| Arithmetic in a model, an animation or a layout: `sin`, `cos`, `exp`, `pow`, `atan2` | `StateUIFoundation`, on every platform | `Double` |
| A model in a package with no interface | `StateUIFoundation` | `LocalDate`, `LocalTime`, `LocalDateTime`, `TimeZoneName` |
| The device's clock and a zone's distance from UTC | `StateUI` | `application.clock`, `locale.timeZone`, `Duration` |
| A zone's name kept in a model | `StateUIFoundation` | `TimeZoneName` |
| A zone's own rules | `Foundation` | `TimeZone(identifier: name.identifier)`, nil where the environment does not know it |
| Saving and reading a model | `Foundation` where the coder is called | `JSONEncoder`, `JSONDecoder`; the model stays with its own import |
| An address, bytes, an identifier, money | `Foundation` | `URL`, `Data`, `UUID`, `Decimal` |

`import StateUI` shows the four types by itself. It does not show the C
library, so a view that calls `sin` says `import StateUIFoundation` too.

### The product and the import

A package names a product once, in its manifest; a file names a module where it
uses one. An application depends on `StateUI`, which holds `StateUIFoundation`
as well - on the Web on `StateUIStatic`, as the application's template writes
it. It adds no second product for the types or for the arithmetic.

A package of models depends on `StateUIFoundation` alone, and builds no
interface with it:

```swift quote
.package(url: "https://github.com/idexus/StateUI.git", exact: "0.9.0")

.target(
    name: "BusinessModels",
    dependencies: [.product(name: "StateUIFoundation", package: "StateUI")])
```

An application that depends on that package and on StateUI has one copy of
each type in its process, so a value of the package's goes into a picker as it
is. Two places need care:

- **A Windows application.** Swift 6.4 does not share a module between two
  products on Windows, and the link stops at a duplicate symbol. There the
  package takes the types from `StateUI`, which carries them - whenever it is
  built on Windows, by itself as well, so a server there links the library
  beside its models. A package no Windows application takes in keeps to
  `StateUIFoundation` everywhere:

  ```swift quote
  dependencies: [
      .product(name: "StateUIFoundation", package: "StateUI",
               condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .linux, .android, .wasi])),
      .product(name: "StateUI", package: "StateUI", condition: .when(platforms: [.windows])),
  ]
  ```

- **`--build-system native`**, which SwiftPM is taking away. Under it the package
  and the library each carry a copy, and the two are different types, with
  nothing said at the build. Keep to the default, Swift Build.

### Arithmetic

```swift
import StateUIFoundation

func displacement(time: Double, damping: Double, angle: Double) -> Double {
    exp(-damping * time) * cos(angle)
}
```

`sin`, `sqrt`, `pow`, `log`, `hypot` and the rest are there the same way, by one
line on every platform. Do not import Foundation for one of them. On the Web it
can bring its calendars and languages into the module with it, several times
the size of a small application.

### A model with no interface

```swift
import StateUIFoundation

struct Office: Codable, Equatable, Sendable {
    var openedOn: LocalDate
    var opensAt: LocalTime
    var closesAt: LocalTime
    var timeZone: TimeZoneName
}

let office = Office(
    openedOn: LocalDate(year: 2020, month: 5, day: 1),
    opensAt: LocalTime(hour: 8, minute: 0),
    closesAt: LocalTime(hour: 16, minute: 30, second: 15, millisecond: 237),
    timeZone: "Europe/Warsaw")
```

The client that saves it imports Foundation for the coder, and writes:

```json
{
  "openedOn": "2020-05-01",
  "opensAt": "08:00:00",
  "closesAt": "16:30:15.237",
  "timeZone": "Europe/Warsaw"
}
```

### Dates beside the interface

An application may import Foundation for its models, its files and its calendar
arithmetic. At the interface keep to what the host answers alike everywhere:

- `UserLocale` for the language, the region, the clock's convention, the units
  and the zone;
- `Localization` for words, messages and formats in the user's language
  ([Localization](localization.md)), written in Swift on every platform;
- `application.clock` for the time and a zone's offset;
- `Task.sleep` or `Ticker` for timing, not Foundation's `Timer` or `RunLoop`;
- `MainActor` for work on the UI thread, not `DispatchQueue.main`, which the
  compiler does not check and the Web does not have.

### What it weighs on the Web

Declaring a type `Codable` asks for no coder: the coder is the application's
choice, and its weight. What an application weighs is decided by every
import it links, its packages' included: one `import Foundation` in a dependency
counts for the whole module. `FoundationEssentials` is Foundation without the
calendars' names, the languages and the zones, and holds `Date`, `JSONEncoder`
and `UUID`. Measure rather than guess: build the head in release and compress
the module as a server would.

```sh
stateui package --project apps/HelloWorld --host web --output /tmp/hello
gzip -9 -n -c /tmp/hello/HelloWorldWeb.wasm | wc -c
```
