# WinUI host

The WinUI host renders a StateUI application with WinUI 3 on Windows. It is
Swift, in the application's own process, beside the application module and the
library: it applies the typed sparse patches of the
[host contract](../internals/host-contract.md) directly and calls WinUI through a C++/WinRT
relay behind plain C functions.

A window stands as a Windows application's does: its content under WinUI's
`TitleBar` over a Mica backdrop, the title bar carrying the visible page's
title, the way back, the sidebar's toggle and the page's actions. A
`NavigationStack` shows its top page; a `SidebarView`'s sidebar stands in
WinUI's navigation pane, beside the detail in a wide window and over it in a
narrow one; a `TabView`'s tabs stand beneath the title bar.

It presents StateUI's controls, arrangements and pages over the runtime every
host shares - the [platform contract](../platform-contract.md#control-creation) says
which, member by member. A layout paints its box - its background,
outline and shape - and cuts what it holds to it; a scroller reports where the
user moved it on the display's frames and moves where its state says; a state's channel moves every control
tied to it on the display's frames, a property's transition and a layout's
children animate, a motion layout's placement run stands and draws a ZStack's
children, and a user who turns Windows' animation effects off sees
everything arrive at once. Any other control shows
its name in red where it belongs, so a gap is visible rather than silent.

```text
lib/StateUI/StateUI.WinUI/
  Sources/StateUIWinUI/      the host: its runtime, elements, registrations, layout and window
  Sources/CStateUIWinUI/     the relay: C++/WinRT behind the C functions its header declares
  Testing/                   a package of its own: the host's suite, run by stateui repo test, in
                             Tests/, and the driver every conformance run on WinUI goes through
lib/Backends/WebView.WinUI/
  Packaging/runtime.txt      what the web view's backend lays beside an application depending on it
apps/<App>/Platforms/WinUI/
  main.swift                 the application's WinUI head
  Host/                      what this host answers for the application
  Relay/                     its C++/WinRT relay, a target of its manifest, where it has one
```

## Requirements

The host builds on Windows 10 1809 or newer, on arm64 or x64:

- Swift 6.4 from swift.org, `swift-6.4.2-RELEASE` - for Debug, its `lldb-dap`
  loads the Python the installer lays beside the toolchain, which
  `lldb-dap --check-python` names;
- Visual Studio 2026 with the C++ tools for the machine's architecture, and
  the Windows SDK 10.0.26100;
- nothing else to install: the stateui tool fetches C++/WinRT, the Windows
  App SDK and the WebView2 SDK from nuget.org the first time, each checked
  against nuget.org's own hash, and generates the C++/WinRT projection the
  relay includes.

The web view is a backend, `lib/Backends/WebView.WinUI` - WinUI's `WebView2`
over the system's WebView2 runtime, which WinUI does not ship: an application
showing a web view depends on it from its WinUI head and calls
`WinUIWebViewBackend.register()` before the host runs.

## Architectures and a deployed head

A head is built for the machine's own architecture. An ARM64 machine builds
an x64 head too, which Windows runs emulated: `--architecture x86_64` builds
it in a scratch folder of its own and lays the x64 Swift runtime beside it,
from the merge module the Swift installer keeps in its `Redistributables`.
`stateui package` - **StateUI: Package** in the editor - builds a head for
release and lays it in a folder of its own with StateUI, the Windows App SDK
and the Swift and C++ runtimes of its architecture: a folder that runs on a
Windows machine with nothing of them installed. The editor lays it in
`artifacts\<application>\WinUI\<architecture>` of the application's
workspace, asking on an ARM64 machine whether for ARM64 or x64. A debugger
here follows the machine's own architecture alone.

```powershell
stateui package --project apps\Gallery --host winui --architecture x86_64 --output artifacts\Gallery\WinUI\x64
```

A backend whose engine needs files beside an application - the web view's,
WebView2's component and loader - declares them in its
`Packaging/runtime.txt`, a line a file: the NuGet package, its path there
(`{architecture}` for `arm64` or `x64`), and its path beside the
application. Only an application depending on the backend gets them.

## The head

An application's WinUI head is an executable. Its `main` names the
application and hands the thread to the host; the host ends the process with
the code WinUI ended with - a start that failed fails it. The Gallery's head:

```swift listing winui.md.head
// Platforms/WinUI/main.swift
import GalleryUI
import StateUI
import StateUIWebViewWinUI
import StateUIWinUI

// Name the application to the host, then say what this host answers for it before it runs: the controls it realizes,
// the acts it performs, and the pushes it reports - each in Host/ beside this file, the elements made by the gallery's
// relay in Relay/. Then hand WinUI this thread until the last window closes.
GalleryApp.register()
// Before WinUIHost.run(): every control - RatingBarControl.register() among them - and every act.
GalleryControls.register()
GalleryActs.register()
// Before WinUIHost.run(): the pushes this host raises, their source wired.
GalleryEventSources.start()
// The backends the Gallery shows a library element through: the web view, over WebView2.
WinUIWebViewBackend.register()
WinUIHost.run(linkSchemes: ["stateui-gallery"])
```

The application's `stateui.json` - which the tool lays beside the program,
and the host reads as it starts - gives its identifier, name, version and
build, which `app.info` tells.

The trait `WinUI` is what makes a build a WinUI one: the head's own package,
`Platforms/WinUI`, makes the executable and enables the trait on the
application, which defines the `WINUI` compilation condition for every module
of the application, and on `lib/StateUI.Head`, which brings the `StateUIWinUI`
host to the head.
The executable links as a windowed application - `/SUBSYSTEM:WINDOWS` with `/ENTRY:mainCRTStartup` -
so started by itself it opens no console; started from a terminal it writes
there. Swift written for this host
alone stands under `#if WINUI`.

A new application made in `apps/` - `stateui new Notes` - has a WinUI
head, as HelloWorld does.

## Controls, acts, and events registered in Swift

An application extends the host from its WinUI head. Registrations run before
`WinUIHost.run`, on the main thread. Registering a contract or an act again
replaces the earlier registration. Every registration is written against the
application's own contracts, so they are `public`: the host lives in a module
of its own and must see them. The Gallery's WinUI halves are in
`apps/Gallery/Platforms/WinUI/`: Swift in `Host/`, its C++/WinRT relay in
`Relay/`.

### A control

A control of the application's own is an object holding the WinUI element it
shows, a `WinUIControl`. Swift never calls WinRT itself: the element is made
by a relay of the application's own - C++/WinRT beside its head, behind C
functions, a C++ target of the head's package that includes the projection
the host generated and defines `_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH`, as
the host's relay does, since Visual Studio's C++ library refuses the Swift
toolchain's older Clang without it - and handed over as the host's own
handles are, a
`UIElement`'s default interface, `AddRef`'d. `StateUIControls.add` says which
contract it realizes:

```swift quote
public static func add<Realized: ElementContract, Made: WinUIControl>(
    _ contract: Realized.Type,
    create: @escaping @MainActor (ControlReports<Realized>) -> Made,
    members: @MainActor (WinUIRegistration<Realized, Made>) -> Void = { _ in })
```

- **`create`** makes the control once per element, and wires what it reports:
  `reports.raise(Contract.member, values)` for an event of the element's own
  or of a tier it wears, and `reports.report(property, value, as: event)` for
  a value the USER changed.
- **`members`** registers what the control takes: `property(_:_:)` hands a
  value over as the type its contract declares, `nil` where it is no longer
  described, and `declares(_:)` records an event the control raises.

```swift listing winui.md.control
// Platforms/WinUI/Host/TrafficLightControl.swift
extension TrafficLightControl {
    /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
    /// reports, and `property` puts the described signal on it. Said once, before the application runs.
    @MainActor
    static func register() {
        StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightControl in
            let light = TrafficLightControl()
            light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
            return light
        }) { light in
            // Handed back typed - a TrafficSignal, not its number.
            light.property(TrafficLightContract.signal) { control, signal in
                control.signal = signal ?? .stop
            }
            light.declares(TrafficLightContract.lampTapped)
        }
    }
}
```

The host takes a reference of its own to the element and places, sizes and
shows it as it does its own - margins, alignment, opacity, gestures, frame
reports - measuring it by the element's own measure. A registered control is
a leaf: it draws the children of a contract it names itself, as the next
section says. The application's relay tells its Swift half what the user did by a
number the control gave its element, through a table of C callbacks the head
hands it before it runs. A control that draws with the GPU is an element
like any other: the Gallery's `Cube3D` is a `SwapChainPanel` its relay draws
into with Direct3D 11.1, following WinUI's frames only while it spins and
stands on screen - the same declaration Metal draws on AppKit and OpenGL on
GTK.

### Properties taken together

A control that must take properties together - a rating bar its stars and
its rating, a web view its agent before its page - names them with `applies`,
and is handed them whole whenever any of them changes: each as the type its
contract declares, and whether it changed (`ControlValues`). Each `property`
alone comes in no promised order. The Gallery's rating bar also reports the
rating the user taps, with `reports.report`:

```swift listing winui.md.applies
// Platforms/WinUI/Host/RatingBarControl.swift
// The bar, made once per element, reporting the rating its user chooses; its stars and its rating taken together.
StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarControl in
    let bar = RatingBarControl()
    bar.onRatingChanged = { rating in
        reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
    }
    return bar
}) { bar in
    bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { control, values in
        control.show(
            rating: values[RatingBarContract.rating] ?? 0, of: Int(values[RatingBarContract.maximum] ?? 5))
    }
    bar.declares(RatingBarContract.ratingChanged)
}
```

### Children a control draws

A control may draw the children of one contract itself - a map draws its markers.
`children` names their contract and what of each the control realizes, and hands
it every such child, in the tree's order, whenever the element's children
change: one added, moved, taken away, or given another value. A child is a
`ControlChild` - its values read as the types its contract declares, and its own
`reports` to raise its events on it - and stays the same child for as long as
it lives, so the control keeps what it drew for one by it. Such a child has no
element of its own. The Gallery's [Web](web.md#children-a-control-draws) and
[Android](android.md#children-a-control-draws) heads register a map this way.

A library element a host does not realize - a `Map` where the platform has no
map of its own - is registered the same way, with the provider and the key it
needs.

This host leaves `Map` and its `MapMarker` to the application: the platform has
no map of its own, and a map needs a provider and its key, so the host makes
neither (`byApplication` in `WinUIRealization.swift`), and the
[platform contract](../platform-contract.md#reading-the-matrix) marks them 🧩.
What the user sees there is the application's own registration. The
`WebView` is a backend, as [Requirements](#requirements) says: the WinUI head's
manifest, `Platforms/WinUI/Package.swift`, depends on the package
`lib/Backends/WebView.WinUI` by its path from the head and its executable on
that package's `StateUIWebViewWinUI`, and the head calls
`WinUIWebViewBackend.register()` before `WinUIHost.run()`, as the Gallery's
does. Until then the host realizes no web view.

### An act

`StateUIActs.add` registers a function the application calls by its act, and
`StateUIActs.add(_:on:_:)` one aimed at the application's own element, handed
that element's control:

```swift listing winui.md.acts
// Platforms/WinUI/Host/GalleryActs.swift
// The log needs no relay: Swift calls Win32 itself - OutputDebugStringW, which a debugger reads.
StateUIActs.add(GalleryContract.log) { line in
    line.withCString(encodedAs: UTF16.self) { OutputDebugStringW($0) }
}

// Platforms/WinUI/Host/RatingBarControl.swift
// Aimed at one bar: the identity the aim sent is turned back into the control this host made for it.
StateUIActs.add(RatingBarContract.flash, on: RatingBarControl.self) { bar in
    // A Storyboard in the relay fades the bar's opacity down and back, twice.
    bar.flash()
}
```

A performer runs on the main thread, and may await, the call answered once it
returns. Its arguments and answer are the act's own types; a call carrying
anything else fails with the reason. A thrown error fails the act, and so does
an aim at nothing; an act nobody registered is refused by name. A performer
may call Win32 itself through `WinSDK` - the Gallery's log does.

### An event without a control

`StateUIEvents.raise` pushes an event of the application's that belongs to no
element, from any thread; `StateUIEvents.declares` declares it before the host
runs, so a handler listening for one no source raises is told so.

```swift listing winui.md.event
// Platforms/WinUI/Host/GalleryEventSources.swift
/// Declares what the host raises and wires its source. Said once, before the application runs.
@MainActor
static func start() {
    // A handler listening for an event nothing declared is told, once, that it will not hear it.
    StateUIEvents.declares(GalleryContract.batteryChanged)

    // The gallery's relay asks Windows for each change of the battery's charge and of the power source
    // (PowerSettingRegisterNotification). A raise nobody hears is an ordinary answer, so it is wired regardless.
    gallery_battery_watch(batteryChanged)
    report()
}

@MainActor
fileprivate static func report() {
    let (level, charging) = GalleryPower.battery()
    // Windows tells more than a level change: no battery, or a reading unchanged, raises nothing.
    guard level > 0, lastSaid?.level != level || lastSaid?.charging != charging else { return }

    lastSaid = (level, charging)
    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
}

/// What Windows calls as the battery's charge or the power source changes - on a thread of its own, and once as the
/// watch begins: the report is the main actor's.
/// It stands outside the main actor, as a closure written inside `start()` would be the main actor's.
private let batteryChanged: @convention(c) () -> Void = {
    Task { @MainActor in GalleryEventSources.report() }
}
```

## Running

```powershell
stateui run --project apps\HelloWorld --host winui
stateui run --project apps\Gallery --host winui --architecture x86_64
```

`stateui run` stops a copy of the head still running - it holds its
executable - builds the head, lays the Windows App SDK beside it and starts
it, passing on what it writes; Ctrl+C ends it. A build publishes the head in
the application's `.build\stateui\artifacts`, and SwiftPM's work stays in
its `.build\winui`. The application carries the Windows App SDK itself - no
package, no installer: its runtime, a manifest registering its classes and
`resources.pri` stand beside the executable. `stateui build` builds without
starting. Every `STATEUI_` variable of the shell that runs it -
`STATEUI_TALLY=1`, `STATEUI_INSPECT=1` - reaches the application.

Keep an application's folder near the root of a drive: the Swift compiler on
Windows fails with "the filename or extension is too long" under a deep path.

## Testing

```powershell
stateui repo test --suite host:winui
stateui repo test --suite host:winui --filter WinUIConformanceTests.testButton
stateui repo test --suite host:winui --filter WinUIConformanceTests
```

The suite is XCTest, in `lib\StateUI\StateUI.WinUI\Testing`. WinUI's
controls stand on the test thread with no loop of WinUI's running, and a test
lets the thread's messages run where WinUI lays out. The test runner is given
the Windows App SDK as an application is, before the run. Unfiltered, the
foundation's own Windows tests run first, and the facade and the web view's
backend are held to their API records last.

Every test runs in a process of its own, one after another, as WinUI keeps
GDI objects of every window a test closes and a process holds only so many.
The conformance families - one test a family,
`WinUIConformanceTests.testButton`, the longest in parts - run only where
`--filter` names them: all of them take some fifteen minutes.

A run holds what it says to `lib\StateUI\exports\`: the host's own tests what
it declares to `winui.txt`, and each family its verdicts to
`marks\winui\<Family>.txt` - a family run in parts to
`marks\winui\<Family>-<part>.txt`, one file a part; a run that says
otherwise fails. `stateui repo conformance run --host winui --record` writes them instead
- `--all` every family and what the host declares, `--changed` the families
whose verdicts stand at another revision or at none, `--family <name>` the
ones named - each verdict file under the revision its family stands at in
`lib/StateUI/StateUI.Conformance/revisions.txt`, then renders the
[platform contract](../platform-contract.md#reading-the-matrix) and
[the control dictionary](../controls/README.md) from them;
`stateui repo conformance status --host winui` says where they stand, and
`stateui repo api record --host winui` writes the API records:

```powershell
stateui repo conformance run --host winui --all --record
stateui repo conformance run --host winui --changed --record
```

In the editor, with WinUI chosen, **StateUI: Conformance - Rebuild all**
and **Rebuild changed** run the same.
