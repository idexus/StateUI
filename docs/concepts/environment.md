# Environment, platform facts, and time

`@Environment` reads a shared reference at a view's place. What the library
offers - the application, scene and window sessions, the device the
application runs on, and the user's locale - is read by its name,
`@Environment(\.window)`. An application's own model, supplied to a subtree, is
read by its Swift type.

Environment resolution does not introduce another reactive system. The
resolved object's `@State` properties use the same read tracking, bindings, and
host channels described in [State and reactivity](state-and-reactivity.md).

## Providing an application object

Provide a class with `.environment(_:)` on the common ancestor of every view
that needs it:

```swift
final class Account {
    @State var name = "Guest"
    @State var visits = 0
}

struct AccountBadge: View {
    @Environment private var account: Account

    var body: some View {
        Text("\(account.name) · \(account.visits) visit(s)")
    }
}

struct AccountEditor: View {
    @Environment private var account: Account

    var body: some View {
        TextField(account.$name)
    }
}

struct AccountBranch: View {
    @State private var account = Account()

    var body: some View {
        VStack {
            AccountBadge()
            AccountEditor()
            Button("Visit") { account.visits += 1 }
        }
        .environment(account)
    }
}
```

The type is the key. `AccountBadge` needs no initializer argument, and an
environment of another type cannot collide with it. If several ancestors
provide `Account`, the nearest one wins for its branch.

`@Environment` is resolved for the place the view stands in. One view value
placed under two providers of its type would read one of them from both
places, so it shows at the first place alone, and StateUI says so once; make a
value for each place. The first place in the tree is the one that stands,
whichever render moved a provider, and the second shows again once the two
agree or the first leaves. Under one provider the same value may stand twice
([state](state-and-reactivity.md#owning-a-value-with-state)).

The provider passes a reference without reading its properties. A write to
`account.visits` therefore invalidates bodies that read `visits`, not the body
that merely provides the object. Replacing the `account` held by the provider's
own state rebuilds that provider, after which descendants resolve the new
object.

Custom environment values must be reference types. Give every model property
that participates in the interface its own `@State`; a plain property is not
observed. The environment object itself never crosses the host boundary.

Reading a custom environment that no ancestor provided stops with a diagnostic
naming the missing type. There is no optional, silently empty environment
lookup.

### Editing a provided object

A provided object's `@State` properties are its states, so a control is handed
one as any object's: `account.$name`, as `AccountEditor` does above, borrows the
`@State` declared on `Account.name`, and the host carries it.

`@Environment` has no projected value. The ancestor owns which object it
provides, so nothing replaces it from below; a replacement travels through an
explicit binding owned by that ancestor.

## Overriding one branch

The same rule applies to what the library offers. A test, preview, or
controlled subtree can provide a nearer device:

```swift
struct SavePanel: View {
    @Environment(\.device) private var device

    var body: some View {
        Button("Save") {}
            .isEnabled(device.connectivity.networkAccess == .internet)
    }
}

let offline = Device(connectivity: Connectivity(networkAccess: .none))

SavePanel().environment(offline)
```

Only that branch sees the override. The process-wide provider remains the
answer everywhere else. A fact is the host's to write: the application reads
it, and a fake states its facts as it is made. A fact exposes its value without
a writable `$` projection. Settings the application owns, such as
`application.theme`, expose their bindings as usual.

## What the library offers

Every tree starts with one process-wide instance of each, read by its name.
The host seeds the facts it knows before the first render and updates changing
facts on its UI thread. Each fact has its own private `@State`, so reading its
public value subscribes to that fact rather than to the whole object.

| Name | Type | What it holds |
| --- | --- | --- |
| `\.application` | `ApplicationSession` | the application's facts (`info`), its phase, styles, motion, kept keys and open scenes |
| `\.scene` | `SceneSession` | the scene the view stands in |
| `\.window` | `WindowSession` | the window the view stands in |
| `\.device` | `Device` | what the device is (`info`), its `display`, `battery`, `connectivity` and the user's `accessibility` settings |
| `\.locale` | `UserLocale` | the user's language, region, zone and conventions |

The facts the host reports, each group a typed value, are part of StateUI's
contract:

| Read as - type | Properties | Meaning and initial fallback |
| --- | --- | --- |
| `device.battery` - `Battery` | `chargeLevel`, `state`, `powerSource`, `energySaver` | charge and power state; the level is nil until reported and where no battery stands, enums are `.unknown` until reported |
| `device.accessibility` - `AccessibilitySettings` | `reducesMotion`, `prefersHigherContrast`, `isScreenReaderOn`, `textScale` | what the user asked of the system - less motion, more contrast, a screen reader, larger words; `false` and a scale of `1` until reported, and where a platform cannot tell |
| `device.connectivity` - `Connectivity` | `networkAccess`, `transports` | reachability and every transport in use; `.unknown` and `[]` until reported |
| `device.display` - `DeviceDisplay` | `width`, `height`, `density`, `orientation`, `rotation`, `refreshRate` | main display pixels, pixels per layout point, orientation, rotation, and rate; numbers are nil and enums `.unknown` until reported, the rate nil where the platform does not say |
| `device.info` - `DeviceInfo` | `formFactor`, `platform`, `architecture`, `model`, `manufacturer`, `name`, `platformVersion`, `isVirtual` | form factor, open platform name, the processor architecture the application was compiled for, hardware and system facts, and whether the device is an emulator, a simulator or a virtual machine; text starts empty, closed values `.unknown` and `isVirtual` nil, the architecture compiled in |
| `locale` - `UserLocale` | `language`, `languages`, `timeZone`, `uses24HourClock`, `firstDayOfWeek`, `isMetric`, `writingDirection` | the user's language as a tag (`LanguageTag`: language, script, region) and their languages in order, IANA zone (`TimeZoneName`), clock and calendar conventions, and the way the language is written (a `WritingDirection`, left to right or right to left); the language and the zone are nil and the list empty until reported, the clock starts 12-hour, the week on Sunday, units metric, and the direction left to right |
| `application.info` - `ApplicationInfo` | `name`, `packageName`, `version`, `build`, `libraryVersion`, `theme`, `accentColor` | manifest identity, the StateUI release it runs on, the theme in force and the user's accent, live; text starts empty, theme `.light` and accent `#0A84FF` until reported, the release compiled in |
| `application.phase` - `SessionPhase` | | process-wide visibility state; it starts `.active`, and the host maps lifecycle to `.active`, `.inactive`, or `.background` |

A host may be unable to observe a fact. The documented fallback remains
visible in that case; an empty string or `.unknown` is data, not a reason to
guess. A host reports each fact group as one typed value; a field that does
not change asks for no render. Closed enum values unknown to the runtime
degrade to `.unknown`, a `Weekday` to `.sunday` and a `WritingDirection` to
`.leftToRight`, while open vocabulary, such as `device.info.platform`, stays
authored text.

Each of these is read by its name: `@Environment var device: Device` reads the
same object, and says once that it is read as `@Environment(\.device)`.

The closed vocabulary used by these fields is:

| Type | Cases |
| --- | --- |
| `BatteryState` | `unknown`, `charging`, `discharging`, `full`, `notCharging`, `notPresent` |
| `BatteryPowerSource` | `unknown`, `battery`, `ac`, `usb`, `wireless` |
| `EnergySaver` | `unknown`, `on`, `off` |
| `NetworkAccess` | `unknown`, `none`, `local`, `constrainedInternet`, `internet` |
| `NetworkTransport` | `unknown`, `bluetooth`, `cellular`, `ethernet`, `wifi` |
| `DisplayOrientation` | `unknown`, `portrait`, `landscape` |
| `DisplayRotation` | `unknown`, `none`, `quarter`, `half`, `threeQuarters` |
| `Weekday` | `sunday` through `saturday` |
| `WritingDirection` | `leftToRight`, `rightToLeft` |
| `FormFactor` | `unknown`, `phone`, `tablet`, `desktop`, `television`, `watch` |
| `Theme` | `light`, `dark` |
| `SessionPhase` | `active`, `inactive`, `background` |

No conformance case gives a verdict for the standard facts: each host's page
says which it supplies. A public provider describes the StateUI schema; it
does not imply that every host can produce every fact. Where a host's page
does not name one, rely on the documented fallback.

### Reading platform facts

```swift
struct RuntimeSummary: View {
    @Environment(\.device) private var device
    @Environment(\.locale) private var locale
    @Environment(\.application) private var app

    var body: some View {
        VStack {
            Text("\(app.info.name) \(app.info.version)")
            Text("StateUI \(app.info.libraryVersion)")
            Text("\(device.info.platform) (\(device.info.architecture)) · \(device.info.formFactor)")
            Text("\(Int((device.display.width ?? 0) / (device.display.density ?? 1))) points wide")
            Text("\(locale.language?.identifier ?? "no language said") · \(locale.timeZone?.identifier ?? "no zone said")")
        }
    }
}
```

Two facts come compiled in, never from a host: `app.info.libraryVersion` names
the StateUI release, and `device.info.architecture` the processor architecture
the application was compiled for.

Use `device.info.formFactor` for a semantic form-factor decision, never for
layout: a window can be smaller than its display, and resized. Lay out by the
room a view is given - `.samples(\.layoutFrame)` and `GeometryReader`
([layout](../interface/layout.md)) - and read display points (`pixels / density`) for the
screen itself, whose numbers are nil before the first host report. Use `app.info.theme` only when logic itself branches on the
theme; themed colors resolve through the style and color system directly.

### What the platform honors

A platform may leave a member out where its toolkit cannot honor it - a
picker's list opened by the program, a tooltip on a phone. Writing such a
member changes nothing, so a view asks first and leaves out what asks for it:

```swift
struct SizeChooser: View {
    @Environment(\.device) private var device
    @State private var size = 1
    @State private var showing = false

    var body: some View {
        VStack {
            Picker([1, 2, 3], selection: $size) { "\($0)" }
                .isOpen($showing)
            if device.honors(PopupElementContract.isOpen, on: PickerContract.self) {
                Button("Open the list") { showing = true }
            }
        }
    }
}
```

The answer is the host's own judgment, the one the
[platform contract](../platform-contract.md) shows: in full or in part is
honored, never or not realized is not. A property, an event and an act are
asked alike - `device.honors(MapContract.moveToRegion)`. A tier's member may
stand on one element and not another - a picker's list opens where a date's
does not - so it is asked of the element, `on: PickerContract.self`; asked
alone, it is honored where any element wearing the tier honors it.

`device.connectivity.networkAccess == .internet` means ordinary internet access.
`.constrainedInternet` describes a route with a portal or another constraint,
and `transports` may hold more than one.

## Runtime sessions are environments

The three sessions are read the same way, by name:

| Name - session | Lifetime and ownership |
| --- | --- |
| `\.application` - `ApplicationSession` | one process; its facts, styles, default motion, application phase, kept keys, open scenes, and the opening and closing of windows |
| `\.scene` - `SceneSession` | one application scene; scene phase, its windows, and its close operation |
| `\.window` - `WindowSession` | one native window; lifecycle, title, geometry requests, chrome, translucency, and close operation |

Each scene and window provides its own session nearer than the inert
fallback instance. A descendant therefore acts on the session it is inside:

```swift
struct WindowHeading: View {
    @Environment(\.window) private var window
    @Environment(\.application) private var application

    var body: some View {
        VStack {
            Text(window.title ?? "Untitled")
            Text("\(application.scenes.count) scene(s)")
        }
    }
}
```

Session properties are state. A body that reads `window.phase` follows its
changes, while a handler holding `window` can call `close()` later and still
refers to that window. The application structure and session ownership are
defined in [Architecture](architecture.md#application-sessions).

## Portable calendar values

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

The string initializers accept those forms (`LocalTime` also accepts `HH:MM`
and `HH:MM:SS.sss`) and return `nil` for another shape. Initializers do not
validate whether the numbers form a real day or a normalized time. Validate
authored or external data before handing it to a native picker.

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

`utcOffset(of:on:)` returns a Swift `Duration`, negative west of UTC; omit the
zone for the user's own and omit the day for the offset in effect now.
Supplying a day makes daylight-saving differences explicit. Offset transport
uses signed minutes, so half-hour and quarter-hour zones need no special
representation.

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

## Foundation boundary

StateUI is built on `StateUIFoundation`, a small module of its own package: the
platform's C library behind one import, and the four types above. Apple's
Foundation is the application's to add. The library takes one type of it,
`Date`, for the two pickers that edit a moment.

Choose by the job. Where a file needs two imports the table names both.

| What you are writing | Import | Types |
|---|---|---|
| Arithmetic in a model, an animation or a layout: `sin`, `cos`, `exp`, `pow`, `atan2` | `StateUIFoundation`, on every platform | `Double` |
| A model in a package with no interface | `StateUIFoundation` | `LocalDate`, `LocalTime`, `LocalDateTime`, `TimeZoneName` |
| A view editing a birthday or an alarm | `StateUI` | `DatePicker($birthday)`, `TimePicker($alarm)` |
| A day and an hour with no zone, a visit | `StateUIFoundation` in the model, `StateUI` in the view | `LocalDateTime`, its `date` and its `time` each in a picker |
| A meeting, one moment for everybody | `Foundation` in the model, and `StateUI` in the view | `Date`: `DatePicker($meeting.startsAt)`, `TimePicker($meeting.startsAt)` |
| The device's clock and a zone's distance from UTC | `StateUI` | `application.clock`, `locale.timeZone`, `Duration` |
| A zone's name kept in a model | `StateUIFoundation` | `TimeZoneName` |
| A zone's own rules | `Foundation` | `TimeZone(identifier: name.identifier)`, nil where the environment does not know it |
| Saving and reading a model | `Foundation` where the coder is called | `JSONEncoder`, `JSONDecoder`; the model stays with its own import |
| A length of time: a delay, an offset | none, it is Swift's | `Duration` |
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

## Related contracts

- [State and reactivity](state-and-reactivity.md) covers state ownership,
  bindings, persistence, channels, conversions, samples, and engines.
- [Architecture](architecture.md) defines session ownership and the complete
  two-path model.
- [Host contract](../internals/host-contract.md) defines typed state channels and host
  reconciliation.
- [Platform contract](../platform-contract.md) is the checked implementation
  matrix for controls, properties, events and acts; it lists the standard
  facts, which carry no mark.
