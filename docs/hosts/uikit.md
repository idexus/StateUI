# UIKit host

The UIKit host renders a StateUI application with UIKit controls on iOS and
iPadOS. It is Swift, in the application's own process, beside the application
module and the library: it applies the typed sparse patches of the
[host contract](../internals/host-contract.md) directly, over the runtime every host
shares.

It presents StateUI's controls, arrangements and pages - the
[platform contract](../platform-contract.md#control-creation) says which, member by
member - and shows any other control's name in red where the control belongs,
so a gap is visible rather than silent.

```text
lib/StateUI/StateUI.UIKit/
  Sources/    StateUIUIKit: the runtime, scenes and windows, pages, controls and the registry
  Tests/      the host's suite - an application of tests, run on a simulator
apps/<App>/Platforms/UIKit/
  main.swift        the application's UIKit head
  Host/             what this host answers for the application
```

## Requirements

The host builds on macOS with Xcode, for iOS and iPadOS 26.4 or newer, and runs
on a simulator or on an iPhone or iPad paired with the Mac; `resvg` 0.50.0
(`brew install resvg`) draws the application's pictures and icon. The `stateui`
tool builds it with the Swift it builds every head with against the
simulator's SDK, for `arm64-apple-ios26.4-simulator`, or against the
device's, for `arm64-apple-ios26.4` - two builds of their own in
`.build/uikit`. A device runs with Developer Mode on, and its build is
signed with a development profile of this Mac's that provisions it - one
Xcode makes for a team once the device is added - and a certificate of the
keychain's that the profile names: the tool picks them as Xcode does, an
exact application identifier before a wildcard, before it builds.
`stateui devices --host uikit` lists the iPhones and iPads paired and the
simulators, each with what names it.

## The head

An application's UIKit head is `Platforms/UIKit/main.swift`. It registers the
application, says what this host answers for it, then starts the host, which
never returns - here the Gallery's:

```swift listing uikit.md.head
// Platforms/UIKit/main.swift
import GalleryUI
import StateUI
import StateUIUIKit

GalleryApp.register()

// What this host answers for the application, said before it runs: the
// controls it realizes, the acts it performs, and the pushes it reports. Each
// lives in Host/ beside this file.
GalleryControls.register()
GalleryActs.register()
GalleryEventSources.start()

UIKitHost.run()
```

The bundle the tool makes carries the application's `Resources/Images`
in `Images/`, every SVG drawn three times over as PNGs, which
`Image("mark.png")` finds as it finds the SVG on every other host, and the
StateUI libraries in `Frameworks/`. Its icon is drawn from
`Resources/AppIcon`: `appicon_bkg.svg` over the whole of a 1024-pixel square
and `appicon_mark.svg` in its middle, opaque, which iOS rounds itself. Its
`Info.plist` says the application supports many scenes.

An application's own keys - the reason it asks for the local network, a
capability the device must have - stand in `Platforms/UIKit/Info.plist`,
which the bundle's `Info.plist` takes in, the application's value where both
name one key. The head's target, in `Platforms/UIKit/Package.swift`, leaves the
file out, as a head leaves out anything that is not its Swift:

```swift quote
.executableTarget(
    name: "NotesUIKit", dependencies: head, path: ".", exclude: ["Package.swift", "Info.plist"])
```

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>NSLocalNetworkUsageDescription</key>
    <string>Notes reaches its server on this network.</string>
</dict>
</plist>
```

The trait `UIKit` is what makes a build a UIKit one: the head's own package,
`Platforms/UIKit`, makes the executable and enables the trait on the
application, which defines the `UIKIT` compilation condition for every module
of the application, and on `lib/StateUI.Head`, which brings the `StateUIUIKit`
host to the head. Swift written for this host alone stands under `#if UIKIT`.

A new application - **StateUI: New Application** in the editor, or
`stateui new Notes` - has a UIKit head, as HelloWorld does.

## Scenes and windows

Each StateUI window stands in a window scene of its own. On an iPad the
application opens as many scenes as its windows ask for, and the user moves
between them and closes them as between any application's windows: a window
hears it is activated, put in the background and closed by the user as its
scene is. A window the application closes leaves the one the user was in
before in front of them. On an iPhone one scene stands, and a second window
has none to stand in.

A window's pages are UIKit's own controllers - a navigation controller for a
`NavigationStack`, a tab bar controller for a `TabView`, a sidebar view
controller for a `SidebarView` - and its sheets are presented over it, the user's
swipe down taking the top one away. The menus the page the user sees declares
with `.menuBar` stand in the iPad's main menu.

## Controls, acts, and events registered in Swift

An application extends the host from its UIKit head. Registrations run before
`UIKitHost.run`, on the main thread. Registering a contract or an act again
replaces the earlier registration.

**A host in the same process registers BY TYPE.** Every registration is
written against the same `ElementContract` the application's own views are
written against, so the compiler refuses a property of the wrong type and a
performer whose arguments are not the act's. A property or an event of a
contract the element does not wear compiles; the registration refuses it and
says so once. The application's contracts are `public`, for the host's
module to see them. The UIKit halves of the Gallery's own are in
`apps/Gallery/Platforms/UIKit/Host/`.

### A control

`StateUIControls.add` says what an application's own element IS on screen:

```swift quote
public static func add<Realized: ElementContract, Made: UIView>(
    _ contract: Realized.Type,
    create: @escaping @MainActor (ControlReports<Realized>) -> Made,
    members: @MainActor (UIKitRegistration<Realized, Made>) -> Void = { _ in })
```

- **`create`** makes the view once per element, and wires what the view
  reports: `reports.raise(Contract.member, values)` for an event of the
  element's own or of a tier it wears, and `reports.report(property, value, as: event)` for a value
  the USER changed - which lands on the state the value is carried in and
  raises the event with it.
- **`members`** registers what the view takes: `property(_:_:)` hands a value
  over as the type its contract declares, `nil` where it is no longer
  described, and `declares(_:)` records an event the view raises.

```swift listing uikit.md.control
// Platforms/UIKit/Host/TrafficLightView.swift
extension TrafficLightView {
    /// Adds the light for `TrafficLightContract`: `create` makes the view once
    /// per element and wires the tap it reports, and `property` puts the
    /// described signal on it. Said once, before the application runs.
    @MainActor
    static func register() {
        StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
            let light = TrafficLightView()
            light.onLampTapped = { index in
                reports.raise(TrafficLightContract.lampTapped, index)
            }
            return light
        }) { light in
            light.property(TrafficLightContract.signal) { view, signal in
                view.signal = (signal ?? .stop).rawValue
            }
            light.declares(TrafficLightContract.lampTapped)
        }
    }
}
```

The host asks a registered view how big it is with `sizeThatFits(_:)`, as
UIKit asks any view it lays out, so a view of the application's own answers
there. It keeps the view between renders by identity and applies the shared
view properties around it: margins, alignment, opacity, sizing, gestures,
focus, and frame reports. A registered view draws however it likes, the GPU
included: the Gallery's `Cube3D` is an `MTKView` drawing with Metal, and its
loop pauses in `didMoveToWindow` once no window shows it. A registered element
is a leaf here: it draws the children of a contract it names itself, as the
next section says, and no other child is shown.

### Properties taken together

A view that must take properties together - a rating bar its stars and its
rating, a web view its agent before its page - names them with `applies`, and
is handed them whole whenever any of them changes: each as the type its
contract declares, and whether it changed (`ControlValues`). Each `property`
alone comes in no promised order. The Gallery's rating bar also reports the
rating the user taps, with `reports.report`:

```swift listing uikit.md.applies
// Platforms/UIKit/Host/RatingBarView.swift
// The bar, added for its contract: its stars and its rating put on it together, a tapped star reported.
StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
    let bar = RatingBarView()

    // A tapped star is the USER's change: it lands on the state the
    // value is carried in, and raises the event with it - so an
    // application hears it once, whether it holds the rating in a
    // state or in a handler.
    bar.onRatingChanged = { rating in
        reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
    }
    return bar
}) { bar in
    // The stars and the rating come together: a rating stands within
    // the stars, whichever of the two changed.
    bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { view, values in
        view.show(
            rating: values[RatingBarContract.rating] ?? 0,
            of: Int(values[RatingBarContract.maximum] ?? 5))
    }
    bar.declares(RatingBarContract.ratingChanged)
}
```

### Children a control draws

A view may draw the children of one contract itself - a map draws its markers.
`children` names their contract and what of each the view realizes, and hands
it every such child, in the tree's order, whenever the element's children
change: one added, moved, taken away, or given another value. A child is a
`ControlChild` - its values read as the types its contract declares, and its own
`reports` to raise its events on it - and stays the same child for as long as
it lives, so the view keeps what it drew for one by it. Such a child has no
view of its own. The Gallery's [Web](web.md#children-a-control-draws) and
[Android](android.md#children-a-control-draws) heads register a map this way.

This host draws a `Map` with MapKit itself. A library element a host does
not realize - a `Map` on a platform with no map of its own - is registered
the same way, with the provider and the key it needs.

### An act

`StateUIActs.add` registers a function the application calls by its act, and
`StateUIActs.add(_:on:_:)` one aimed at the application's own element, handed
that element's view:

```swift listing uikit.md.acts
// Platforms/UIKit/Host/GalleryActs.swift
StateUIActs.add(GalleryContract.log) { line in
    Logger(subsystem: "com.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
}

StateUIActs.add(GalleryContract.batteryLevel) {
    battery()
}

// Platforms/UIKit/Host/RatingBarView.swift
// Aimed at one bar: the place its handle sent is turned back into the
// view this host made, and the performer is handed that view.
StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
    bar.flash()
}
```

A performer runs on the main thread, takes the act's own types and answers
its own. A thrown error, an act naming no element, and an act nobody registered each
fail the call with the reason, named. The Swift half is under
[Host-extension actions](../interface/interaction-and-actions.md#host-extension-actions).

### An event without a control

`StateUIEvents.raise` pushes an event of the application's that belongs to no
element, and `StateUIEvents.declares` declares it where its source is wired -
here the Gallery's battery:

```swift listing uikit.md.event
// Platforms/UIKit/Host/GalleryEventSources.swift
/// Declares what the gallery raises and starts watching. Said once,
/// before the application runs.
static func start() {
    // What the host raises, declared where its source is wired: a handler
    // listening for an event nothing raises is told so.
    StateUIEvents.declares(GalleryContract.batteryChanged)

    UIDevice.current.isBatteryMonitoringEnabled = true
    for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { report() }
        })
    }
    report()
}

/// Raises the battery's reading, where it has changed and there is one.
private static func report() {
    let (level, charging) = GalleryActs.battery()

    guard level > 0 else { return }
    guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

    lastSaid = (level, charging)
    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
}
```

`raise` is one door in from any thread, as a post is: the subscriptions hear
it on the UI thread soon after, in the order raised; a raise nobody hears is
an ordinary one. The Swift side subscribes with
`HostEvents.on`; see
[Host-extension events](../interface/interaction-and-actions.md#host-extension-events).

## Running

```bash
stateui run --project apps/HelloWorld --host uikit --device "iPhone 18 Pro"
stateui run --project apps/Gallery --host uikit --device "iPad Air 13-inch (M4)"
stateui run --project apps/Gallery --host uikit --device "My iPhone"
```

`stateui run` builds the head, installs the application, starts it and
follows what it prints until it ends; Ctrl+C ends the application and
everything its start began. Where it goes is a device's name, its identifier
or its UDID, or a simulator's name or UDID; with none named it is the
simulator booted, else an iPhone. A simulator is booted where it is not
running and the Simulator opened; a device is reached over USB or Wi-Fi, its
build signed for it. `stateui build` builds and bundles without running.
Every `STATEUI_` variable of the shell that runs it reaches the application,
on a simulator and on a device:

```bash
STATEUI_TALLY=1 stateui run --project apps/Gallery --host uikit --configuration release --device "iPhone 18 Pro"
```

In VS Code, choose **UIKit** as the host and an iPhone, an iPad or a
simulator, and press **F5**; the application's output is in **StateUI Run**,
and the notification that follows it stops it.

## Debugging

**StateUI: Debug** runs the application held until a debugger attaches and
attaches `lldb-dap` to it: a breakpoint in the application, in StateUI or in
the host stops it from the first line, with its source, its stack and its
variables. Ending the debug session ends the application. In a terminal,
`--debugger` starts it held and says its process; a simulator's process is
one of this Mac's, a device's is reached through the device:

```bash
stateui run --project apps/Gallery --host uikit --device "My iPhone" --debugger
lldb -o "device select <the device's identifier>" -o "device process attach --pid <the process said>"
```

Only a debug build can be debugged.

## Packaging

```bash
stateui package --project apps/Gallery --host uikit --device "My iPhone" --output artifacts/Gallery/UIKit
```

`stateui package` builds an application's head for release as an
application bundle for the device named - a simulator, by its name or UDID,
or an iPhone or iPad, the bundle then signed for it - and lays the bundle,
`<App>UIKit.app`, in the folder named, made anew. **StateUI: Package** in the
editor does so for the application and the device chosen, and lays the
bundle in `artifacts/<application>/UIKit` of the application's workspace -
the folder of the stateui-workspace.json listing it, a checkout's or a project
group's.

## Testing

A view exists only in an application's process, so the host's suite is an
application of tests, run in its own scene on a simulator:

```bash
stateui repo test --suite host:uikit --device "iPhone 18 Pro"
stateui repo test --suite host:uikit --device "iPad Air 13-inch (M4)"
stateui repo test --suite host:uikit --filter testSlider
```

Each test and each conformance case says as it ends where the run stands, and
the run ends with *Executed N tests, with M failures*; then the facade and
`StateUITesting` are held to their API records. `--filter` runs the tests
whose name holds one of its comma-separated names. Every verdict is held to
the marks recorded, nothing written. The suite runs with the simulator's
accessibility on, as VoiceOver stands, so UIKit's accessibility answers for
its controls as it does for a VoiceOver user, whatever ran before.

A run's verdicts are held to `lib/StateUI/exports/marks/uikit`; `stateui repo conformance run --host uikit --record` writes them instead
- `--all` every family and what the host declares, `--changed` the families
whose verdicts stand at another revision or at none, `--family <name>` the
ones named - each verdict file under the revision its family stands at in
`lib/StateUI/StateUI.Conformance/revisions.txt`, then renders the
[platform contract](../platform-contract.md#reading-the-matrix) and
[the control dictionary](../controls/README.md) from them;
`stateui repo conformance status --host uikit` says where they stand, and
`stateui repo api record --host uikit` writes the API records:

```bash
stateui repo conformance run --host uikit --all --record --device "iPhone 18 Pro"
stateui repo conformance run --host uikit --changed --record --device "iPhone 18 Pro"
```

In the editor, with UIKit and a simulator chosen, **StateUI: Conformance - Rebuild all**
and **Rebuild changed** run the same.
