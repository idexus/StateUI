# WinUI host

The WinUI host shows your application on Windows with WinUI 3's own controls.
The head that starts it is `Platforms/WinUI`, which `stateui new` makes.

| You want to | Write |
| --- | --- |
| see what this machine lacks | `stateui doctor --host winui` |
| run the application | `stateui run --host winui` |
| debug it | choose **WinUI** in VS Code's status bar and press **F5** |
| build a folder to give to others | `stateui package --host winui` |
| do it from a Mac | add `--device "Windows 11"`, a guest's name ([Every host from one Mac](every-host-from-a-mac.md)) |

Run the commands in your application folder, beside `stateui.json`.
From elsewhere, [specify the application with `--project`](README.md#the-commands-on-every-host).

## Requirements

Windows 10 1809 or newer, on arm64 or x64:

- swift.org's Swift 6.4.2 toolchain, `swift-6.4.2-RELEASE`, with the Python its
  installer lays beside it, which the debugger loads;
- Visual Studio 2026 with *Desktop development with C++* for the machine's
  architecture, and the Windows SDK 10.0.26100;
- for a [WebView](../controls/WebView.md) alone, the WebView2 runtime, which
  Windows 11 has.

The tool fetches the Windows App SDK, C++/WinRT and the WebView2 SDK itself,
the first time it builds. `stateui doctor --host winui` says what of this the
machine has.

**Keep the application near the root of a drive**, such as `C:\src\Notes`.
Under a deep path the Swift compiler stops with *the filename or extension is
too long*.

## The head

A head is two statements. HelloWorld's, whole:

```swift quote
import HelloWorldUI
import StateUI
import StateUIWinUI

HelloWorldApp.register()
WinUIHost.run()
```

`register` names the application to the host; `run` hands WinUI the thread and
never returns: the process ends when the last window closes. The program opens
no console of its own, and started from a terminal it writes there.

What the application adds to the host goes between the two. The Gallery's
head registers its own [controls, acts and
events](#controls-acts-and-events-registered-in-swift), the web view, and the
scheme of its links:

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

### A web view

WinUI ships no web engine of its own, so the web view is a package apart, a
backend. An application that shows one adds three things to its head:

1. in `Platforms/WinUI/Package.swift`, the package among `dependencies`. Its path
   is the one the manifest has for `StateUIRoot`, with
   `/lib/Backends/WebView.WinUI` after it; for the folders of
   [Getting started](../getting-started.md):

   ```swift quote
   .package(name: "StateUIWebViewWinUI", path: "../../../../StateUI/lib/Backends/WebView.WinUI"),
   ```

2. in the same file, its product among the executable target's dependencies:

   ```swift quote
   .product(name: "StateUIWebViewWinUI", package: "StateUIWebViewWinUI"),
   ```

3. in `main.swift`, `import StateUIWebViewWinUI`, and
   `WinUIWebViewBackend.register()` before `WinUIHost.run()`.

Without it the web view's name is in red.

## Running

From the root of the StateUI checkout, run HelloWorld in PowerShell. Choose the
first command for the native architecture or the second for x64.

```powershell
stateui run --project apps\HelloWorld --host winui
stateui run --project apps\HelloWorld --host winui --architecture x86_64
```

A copy of the application still running is stopped first, as it holds its own
program. An ARM64 machine builds and runs an x64 head too, emulated.

## Debugging

In VS Code, choose **WinUI** and press **F5**. A breakpoint in your code, in
StateUI or in the host holds from the first line.

From a terminal, `--debugger` holds the head for the toolchain's `lldb-dap`
and says where it listens:

```powershell
stateui run --host winui --debugger
```

A debugger follows the machine's own architecture alone, so an x64 head on an
ARM64 machine runs without one.

## Packaging

```powershell
stateui package --host winui
```

For an application named Notes, this creates `artifacts\Notes\WinUI` with
the program, StateUI, the Windows App SDK, the Swift and C++ runtimes and
the pictures. Each run replaces that folder. To keep builds for two
architectures, choose separate output folders. **StateUI: Package** in
VS Code does this for you.

```powershell
stateui package --host winui --architecture arm64 --output artifacts\Notes\WinUI\arm64
stateui package --host winui --architecture x86_64 --output artifacts\Notes\WinUI\x64
```

Before sharing a build, check the following requirements.

| For | What is left to do |
| --- | --- |
| a user expecting an installer | the tool makes a folder: no installer, no MSIX, no entry in the Start menu |
| a machine that trusts signed programs alone | nothing in the folder is signed by you: sign it with your certificate |
| a web view on Windows 10 | the WebView2 runtime has to be on that machine |

## What is Windows' own

**Windows.** `openWindow` opens a window beside the others. The application
ends with its last window.

**The bar and the menus.** A window is under WinUI's `TitleBar`, over
Mica: the page's title, the way back, the sidebar's toggle and the page's
actions are in it, and tabs are beneath it. A sidebar is beside the
detail in a window at least 1008 points wide, and slides over it in a
narrower one. A page's `.menuBar` is a menu bar in the window
([Toolbars and menus](../interface/toolbars-and-menus.md)).

**A link of your own scheme**, `notes://note/7`, is named as the host starts,
and registered for the user then:

```swift quote
WinUIHost.run(linkSchemes: ["stateui-gallery"])
```

Naming any makes the application one instance: a second start hands its link
to the first. The page hears it with
[`.onLinkOpened`](../interface/application-and-sessions.md#links-into-the-application).

**Permissions**: a program outside a package declares none.

**Pictures** are used as they are, SVG included. **The icon**: the tool gives
the program none, so it shows Windows' own.

**Swift for this host alone** goes under `#if WINUI`.

## Controls, acts, and events registered in Swift

Write the element's contract and view first, with [Extending
StateUI](../interface/extending.md#an-element-of-your-own); the words used
below are explained [once for all hosts](README.md#a-control-an-act-and-an-event-of-your-own).
The Gallery's native halves are in `apps/Gallery/Platforms/WinUI/`: Swift in
`Host/`, C++ in `Relay/`.

### A control

Swift does not call WinRT. So a control has two parts here: a relay of your
own, C++/WinRT behind plain C functions, which makes the element, and a Swift
object holding it, a `WinUIControl`:

```swift quote
@MainActor
public protocol WinUIControl: AnyObject {
    /// The WinUI element the control shows: a `UIElement`'s default interface, `AddRef`'d, as the host's own handles
    /// are.
    var element: OpaquePointer { get }
}
```

The Swift part of the Gallery's traffic light, whole:

```swift listing InteropControlSample.WinUI.swift
// Platforms/WinUI/Host/TrafficLightControl.swift
/// Three lamps in a housing, one lit at a time - a XAML Border of three Ellipses the gallery's relay makes, which
/// knows nothing of StateUI.
///
/// `register()`, at the end of this file, adds it for `TrafficLightContract`, and that registration is the whole
/// bridge. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
@MainActor
final class TrafficLightControl: WinUIControl {
    // The relay's Border, made by C++/WinRT behind C functions: a WinUIControl is the object holding the element it
    // shows.
    let element: OpaquePointer

    /// A lamp was tapped; the argument is its index, top to bottom. The control does not switch itself: it reports,
    /// and whoever owns the state decides.
    var onLampTapped: ((Int) -> Void)?

    /// Which lamp is lit.
    var signal = TrafficSignal.stop {
        didSet { if signal != oldValue { gallery_traffic_light_set_signal(element, signal.rawValue) } }
    }

    private let number: Int64

    init() {
        // The relay tells a tap by the number the control makes its element with.
        number = GalleryControls.reserve()
        element = gallery_traffic_light_make(number)!
        GalleryControls.hold(self, as: number)
    }

    isolated deinit {
        GalleryControls.forget(number)
        gallery_winui_release(element)
    }

    /// The relay says lamp `index` was tapped.
    func tapped(_ index: Int) {
        onLampTapped?(index)
    }
}

// MARK: - Registration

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

The relay's functions are declared in a C header, and each names the control
by the number Swift made it with:

```c
GalleryObjectRef gallery_traffic_light_make(int64_t control);
void gallery_traffic_light_set_signal(GalleryObjectRef light, int32_t signal);
void gallery_winui_release(GalleryObjectRef object);
```

`GalleryControls.register()` hands the relay the functions it calls back, once,
before any control is made:

```swift quote
var told = GalleryWinUICallbacks(
    lampTapped: { control, lamp in
        MainActor.assumeIsolated { (GalleryControls.control(control) as? TrafficLightControl)?.tapped(Int(lamp)) }
    },
```

The relay is a C++ target of the head's own manifest. It includes the
projection the host generated, and defines what lets Visual Studio's library
take the Swift toolchain's Clang:

```swift quote
.target(
    name: "CGalleryWinUI",
    path: "Relay",
    // Design: docs/design/platforms/winui/relay.md#the-compiler-the-library-expects
    cxxSettings: [
        .unsafeFlags(["-I", Context.packageDirectory + "/../../../../lib/StateUI/StateUI.WinUI/.projection"]),
        .define("_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH"),
    ],
```

The whole of it: `Relay/Controls.cpp`, `Relay/include/CGalleryWinUI.h`,
`Host/GalleryControls.swift` and `Package.swift`. The host sizes the element by
its own measure.

An element that draws with the GPU is registered the same way: the Gallery's
`Cube3D` is a `SwapChainPanel` drawn with Direct3D 11.1.

### Properties taken together

A rating stays within the bar's stars, whichever of the two changed, so the
Gallery's rating bar takes both at once. It also reports the rating the user
taps:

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

`children` hands a control the children it draws itself, as a map draws its
markers. Windows has no map of its own that needs no key, so a
[Map](../controls/Map.md) is the application's here: until the head registers
one, the map's name is in red. The Gallery registers a map on
[Android](android.md#children-a-control-draws) and on
[the Web](web.md#children-a-control-draws); on Windows it is registered the
same way.

### An act

A performer is handed what the act's contract declares and answers what it
declares. It runs on the main thread, may await, and may call Win32 itself
through `WinSDK`. One on a control is handed that control:

```swift listing winui.md.acts
// Platforms/WinUI/Host/GalleryActs.swift
// The log needs no relay: Swift calls Win32 itself - OutputDebugStringW, which a debugger reads.
StateUIActs.add(GalleryContract.log) { line in
    line.withCString(encodedAs: UTF16.self) { OutputDebugStringW($0) }
}

// Platforms/WinUI/Host/RatingBarControl.swift
// An act on one bar: the place its handle sent is turned back into the control this host made.
StateUIActs.add(RatingBarContract.flash, on: RatingBarControl.self) { bar in
    // A Storyboard in the relay fades the bar's opacity down and back, twice.
    bar.flash()
}
```

The application calls both as [Extending
StateUI](../interface/extending.md#host-extension-actions) shows. What a
performer throws, the call throws, as `StateUIError.notPerformed` with the
reason.

### An event without a control

Declare the event where its source is wired, and raise it as the platform
reports - here the battery, which Windows tells on a thread of its own:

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

A raise nobody listens to is nothing wrong, so wire the source always. The
application hears it with `.onHostEvent`
([Host-extension events](../interface/extending.md#host-extension-events)).
