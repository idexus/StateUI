# Environment and platform facts

What many views need and none of them owns comes from around them: a model of
your application's, and what the library knows of the window, the device and the
user. A view reads it with `@Environment`, and is built again when what it read
changes.

| You want | Write |
| --- | --- |
| a model of yours for a whole branch of views | [`.environment(account)`](#providing-an-application-object) above, `@Environment private var account: Account` below |
| the window: its title, a question to the user, a file | `@Environment(\.window)` |
| the application: its theme, another window, a request, the clipboard | `@Environment(\.application)` |
| the device: battery, network, less motion asked for | `@Environment(\.device)` |
| the user's language, region and zone | `@Environment(\.locale)` |
| whether this platform can do something at all | [`device.honors(…)`](#what-the-platform-honors) |
| another answer for a test or one branch | [`.environment(fake)`](#overriding-one-branch) |

A day, a time and a moment, and the clock, are on
[Dates and time](dates-and-time.md).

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
value for each place. The first place in the tree is the one that counts,
whichever render moved a provider, and the second shows again once the two
agree or the first leaves. Under one provider the same value may appear twice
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
    @State private var saved = 0

    var body: some View {
        Button("Save, \(saved) so far") { saved += 1 }
            .isEnabled(device.connectivity.networkAccess != .none)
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

A `Localization`, the pickers of a `Date` and themed colors follow the real
system, never a fake: to show a branch in Polish, give it
`Localization(AppCatalog.self, language: .polish)`.

## What the library offers

Every tree starts with one process-wide instance of each, read by its name.
The host seeds the facts it knows before the first render and updates changing
facts on its UI thread. Each fact has its own private `@State`, so reading its
public value subscribes to that fact rather than to the whole object.

| Name | Type | What it holds |
| --- | --- | --- |
| `\.application` | `ApplicationSession` | the application's facts (`info`), its `phase` and open `scenes`; its `theme`, `accentColor`, `styles` and `motionLaw`, which it writes; its `clock` and `clipboard`; opening windows, `launch`, `send` and `announce` |
| `\.scene` | `SceneSession` | the scene the view is in |
| `\.window` | `WindowSession` | the window the view is in |
| `\.device` | `Device` | what the device is (`info`), its `display`, `battery`, `connectivity` and the user's `accessibility` settings |
| `\.locale` | `UserLocale` | the user's language, region, zone and conventions |

The facts the host reports, each group a typed value, are part of StateUI's
contract:

| Read as - type | Properties | Meaning and initial fallback |
| --- | --- | --- |
| `device.battery` - `Battery` | `chargeLevel`, `state`, `powerSource`, `energySaver` | charge and power state; the level is nil until reported and where no battery is, enums are `.unknown` until reported |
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

`.internet` is ordinary internet access, `.constrainedInternet` a route behind
a portal or another limit, and `transports` may hold more than one. `.unknown`
is a platform that does not say - the Web always - so refuse work on `.none`,
never because the answer is not `.internet`.

Not every platform tells every fact; what is missing keeps its fallback:

| | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | --- | --- | --- | --- | --- | --- |
| `battery` | yes | yes | yes | yes | through UPower | never |
| `connectivity` | yes ¹ | yes ¹ | with `ACCESS_NETWORK_STATE` in the manifest | yes, never `.bluetooth` | yes | never |
| `display` | as it was at launch | yes | yes | yes | as the first window opened; no `rotation` | never |
| `accessibility` | `textScale` is always 1 | yes | contrast from Android 14 | yes | screen reader from GNOME's setting | motion and contrast alone |
| `info` | yes | yes | yes | yes | yes | `formFactor` and `platform` alone |
| `locale`, `application.info` | yes | yes; `accentColor` is the application's tint | yes | yes | yes | yes |

¹ Never `.constrainedInternet` nor `.bluetooth`.

A machine with no battery says so: `state` is `.notPresent`, `powerSource`
`.ac` and `chargeLevel` nil.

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
            if let width = device.display.width, let density = device.display.density {
                Text("\(Int(width / density)) points wide")
            }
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

The answer is what the running host says it realizes, in full or in part; never
or not realized is false. The [platform contract](../platform-contract.md) says
the rest: what works in part lacks, and what the tests found. A property, an event and an act are
asked alike - `device.honors(MapContract.moveToRegion)`. A tier's member may
work on one element and not another - a picker's list opens where a date's
does not - so it is asked of the element, `on: PickerContract.self`; asked
alone, it is honored where any element wearing the tier honors it.
Use the property, event or act from its declaring contract. An undeclared
member, a different payload type or a receiver that lacks the tier answers
false. Asking for support alone issues no complaint.

Where a platform honors some choices of a property and not others, ask for the
one: `device.honors(member, on: element, value: .choice)`.

## Runtime sessions are environments

The three sessions are read the same way, by name:

| Name - session | Lifetime and ownership |
| --- | --- |
| `\.application` - `ApplicationSession` | one process; its facts, styles, default motion, application phase, open scenes, and the opening and closing of windows |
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
refers to that window. [Applications and
sessions](../interface/application-and-sessions.md) says what each session offers.

## Related contracts

- [State and reactivity](state-and-reactivity.md) covers state ownership,
  bindings, persistence, channels, conversions, samples, and engines.
