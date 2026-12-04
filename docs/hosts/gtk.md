# GTK host

The GTK host renders a StateUI application with GTK 4 and libadwaita on
Linux. It is Swift, in the application's own process, beside the application
module and the library: it applies the typed sparse patches of the
[host contract](../internals/host-contract.md) directly and calls GTK and libadwaita
through their C API, with nothing beneath it in another language.

It presents StateUI's controls, arrangements and pages over the runtime every
host shares - the [platform contract](../platform-contract.md#control-creation) says
which, member by member. Each page stands under a header bar of its own that
slides with it, a sidebar beside the detail or over it in a narrow window,
tabs selected by a switcher in a bar of its own beneath the header bar, as
GNOME's applications stand. Opacity, sizes and transforms animate, a turn in
depth included, a stack's children travel to their new places, and a child the
tree hides fades out first. A layout paints its own box and cuts what it holds
to it. It shows any other control's name in red where the control belongs, so
a gap is visible rather than silent. It looks as the desktop's own
applications do: libadwaita's widgets, and the light or dark style the desktop
is set to.

```text
lib/StateUI/StateUI.GTK/
  Sources/StateUIGTK/        the host: its runtime, elements, registrations, layout and window
  Sources/CStateUIGTK/       GTK's and libadwaita's headers, found by pkg-config, and GLib's flags
                             by names every GLib resolves: the C module a head imports too
  Testing/                   a package of its own: the host's suite, run by stateui repo test, in
                             Tests/, and the driver every conformance run on GTK goes through
apps/<App>/Platforms/GTK/
  main.swift                 the application's GTK head
  Host/                      what this host answers for the application
  link-schemes               the schemes of the application's links, one a line, which its desktop entry takes
```

## Requirements

The host builds on Linux, on arm64 or x64:

- Swift 6.4 from swift.org - for Debug, its `lldb-dap` has to start: a
  toolchain's LLDB takes the Python library of the distribution it was built
  for, so on another one install that library (a toolchain built for UBI 9
  takes `libpython3.9`, `python39` from the AUR on Arch);
- GTK 4.20 and libadwaita 1.5 or newer, with their headers and pkg-config -
  on Ubuntu 26.04 or newer, `libgtk-4-dev` and `libadwaita-1-dev`;
- gdk-pixbuf's SVG loader, through which GTK reads a vector picture -
  `librsvg2-common`, which a desktop has and a minimal system may not; from
  gdk-pixbuf 2.44, which reads pictures through glycin, glycin's loaders
  (the `glycin` package on Arch);
- WebKitGTK 6.0 with its headers - `libwebkitgtk-6.0-dev` on Ubuntu,
  `webkitgtk-6.0` on Arch - for the web view's backend,
  `lib/Backends/WebView.GTK`: an application showing a web view depends on it
  from its GTK head and calls `GTKWebViewBackend.register()` before the host
  runs, and the host's own tests register it to prove the web view;
- a desktop session to show the windows in, the test suite's included.

On Ubuntu one command installs the packages of that list, with Git, which
fetches Swift packages, and the libraries Swift links - the package lists
updated first, as a new system's may name packages gone from the archive:

```bash
sudo apt-get update
sudo apt-get install -y git gnupg2 libcurl4-openssl-dev libpython3-dev libxml2-dev libncurses-dev libz3-dev pkg-config zlib1g-dev libgtk-4-dev libadwaita-1-dev libwebkitgtk-6.0-dev
```

## The head

An application's GTK head is an executable. Its `main` names the application
and hands the thread to the host, under the application's reverse-DNS name;
the host ends the process with the code GTK ended with - a start GTK refused
fails it. The Gallery's head:

```swift listing gtk.md.head
// Platforms/GTK/main.swift
import GalleryUI
import StateUI
import StateUIGTK
import StateUIWebViewGTK

// Name the gallery to the host, then say what this host answers for it before it runs: the controls it realizes,
// the acts it performs, and the pushes it reports - each in Host/ beside this file.
GalleryApp.register()
// Each control's own register(), at the end of its file: its widget, and any act on it.
GalleryControls.register()
GalleryActs.register()
GalleryEventSources.start()
// The backends the Gallery shows a library element through: the web view, over WebKitGTK.
GTKWebViewBackend.register()
// Then GTK holds this thread until the last window closes.
GTKHost.run()
```

The identifier in the application's `stateui.json` - which the tool lays
beside the program, and the host reads as it starts - is the one the desktop
knows the application by, its entry and icon named by it; its name and
version are what `app.info` tells. GTK keeps one instance of it: launched
again, the running application brings its window forward.

The trait `GTK` is what makes a build a GTK one: the head's own package,
`Platforms/GTK`, makes the executable and enables the trait on the
application, which defines the `GTK` compilation condition for every module of
the application, and on `lib/StateUI.Head`, which brings the `StateUIGTK`
host to the head. Swift written for this host alone stands under `#if GTK`.

A new application - **StateUI: New Application** in the editor, or
`stateui new Notes` - has a GTK head,
as HelloWorld does.

## Controls, acts, and events registered in Swift

An application extends the host from its GTK head. Registrations run before
`GTKHost.run`, on the main thread. Registering a contract or an act again
replaces the earlier registration. Every registration is written against the
application's own contracts, so they are `public`: the host lives in a module
of its own and must see them. The Gallery's GTK halves are in
`apps/Gallery/Platforms/GTK/Host/`.

### A control

A control of the application's own is an object that makes and holds the GTK
widget it shows, a `GTKControl`; `StateUIControls.add` says which contract it
realizes:

```swift quote
public static func add<Realized: ElementContract, Made: GTKControl>(
    _ contract: Realized.Type,
    create: @escaping @MainActor (ControlReports<Realized>) -> Made,
    members: @MainActor (GTKRegistration<Realized, Made>) -> Void = { _ in })
```

- **`create`** makes the control once per element, and wires what it reports:
  `reports.raise(Contract.member, values)` for an event of the element's own
  or of a tier it wears, and `reports.report(property, value, as: event)` for
  a value the USER changed.
- **`members`** registers what the control takes: `property(_:_:)` hands a
  value over as the type its contract declares, `nil` where it is no longer
  described, and `declares(_:)` records an event the control raises.

```swift listing gtk.md.control
// Platforms/GTK/Host/TrafficLightWidget.swift
extension TrafficLightWidget {
    /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
    /// reports, and `property` puts the described signal on it. Said once, before the application runs.
    @MainActor
    static func register() {
        StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightWidget in
            let light = TrafficLightWidget()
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

The host places, sizes and shows the control's widget as it does its own -
margins, alignment, opacity, gestures, frame reports - and measures it by the
widget's own measure. A registered control is a leaf: it draws the children
of a contract it names itself, as the next section says. A control that runs a
loop of its own - the Gallery's `Cube3D`, a `GtkGLArea` drawing with OpenGL 3.3
core through libepoxy - turns on its widget's tick callback, which GTK calls
only while the widget is on screen, so nothing turns behind a page the user has
left; a value changed while it is stopped still asks for the one frame it
needs. The same `Cube3D` is drawn with Metal on AppKit: one declaration, each
host drawing it in its own way.

### Properties taken together

A control that must take properties together - a rating bar its stars and
its rating, a web view its agent before its page - names them with `applies`,
and is handed them whole whenever any of them changes: each as the type its
contract declares, and whether it changed (`ControlValues`). Each `property`
alone comes in no promised order. The Gallery's rating bar also reports the
rating the user taps, with `reports.report`:

```swift listing gtk.md.applies
// Platforms/GTK/Host/RatingBarWidget.swift
StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarWidget in
    let bar = RatingBarWidget()
    // A tapped star is the USER's change: it lands on the state the value is carried in, and raises the event
    // with it.
    bar.onRatingChanged = { rating in
        reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
    }
    return bar
}) { bar in
    // The stars and the rating come together: a rating stands within the stars, whichever of the two changed.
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
widget of its own. The Gallery's [Web](web.md#children-a-control-draws) and
[Android](android.md#children-a-control-draws) heads register a map this way.

A library element a host does not realize - a `Map` where the platform has no
map of its own - is registered the same way, with the provider and the key it
needs.

This host leaves `Map` and its `MapMarker` to the application: the platform has
no map of its own, and a map needs a provider and its key, so the host makes
neither (`byApplication` in `GTKRealization.swift`), and the
[platform contract](../platform-contract.md#reading-the-matrix) marks them 🧩.
What the user sees there is the application's own registration. The
`WebView` is a backend, as [Requirements](#requirements) says: the GTK head's
manifest, `Platforms/GTK/Package.swift`, depends on the package
`lib/Backends/WebView.GTK` by its path from the head and its executable on that
package's `StateUIWebViewGTK`, and the head calls
`GTKWebViewBackend.register()` before `GTKHost.run`, as the Gallery's does. Until then the host realizes no web view.

### GTK from a head

A head calls GTK through `CStateUIGTK`, the host's C module, imported beside
`StateUIGTK`: GTK 4's and libadwaita's headers as Swift imports them, and
GLib's flags under `STATEUI_` names every GLib resolves. From 2.86 GLib marks
its flags as flag enumerations, which Swift imports as option sets naming their
members itself, so `G_SIGNAL_MATCH_DATA` is no name a head can count on and
`STATEUI_SIGNAL_MATCH_DATA` is. The module is part of what the host offers a
head, and its header says what it holds.

### An act

`StateUIActs.add` registers a function the application calls by its act, and
`StateUIActs.add(_:on:_:)` one on the application's own element, handed
that element's control:

```swift listing gtk.md.acts
// Platforms/GTK/Host/GalleryActs.swift
// A performer is handed the arguments its act declares and answers the values it declares.
// GLib's own log, where journalctl reads it.
StateUIActs.add(GalleryContract.log) { line in
    g_log_default_handler("Gallery", STATEUI_LOG_LEVEL_MESSAGE, line, nil)
}

// Platforms/GTK/Host/RatingBarWidget.swift
// An act on one bar: the place its handle sent is turned back into the control this host made.
// The performer is handed that control, and flash() dims it and brings it back with libadwaita's animation.
StateUIActs.add(RatingBarContract.flash, on: RatingBarWidget.self) { bar in
    bar.flash()
}
```

A performer runs on the main thread, and may await, the call answered once it
returns. Its arguments and answer
are the act's own types; a call carrying anything else fails with the reason. A thrown error
fails the act, and so does an act naming no element; an act nobody registered is
refused by name.

### An event without a control

`StateUIEvents.raise` pushes an event of the application's that belongs to no
element, from any thread; `StateUIEvents.declares` declares it before the host
runs, so a handler listening for one no source raises is told so.

```swift listing gtk.md.event
// Platforms/GTK/Host/GalleryEventSources.swift
/// Declares what the host raises and wires its source. Said once, before the application runs.
@MainActor
static func start() {
    // A handler listening for an event nothing declared is told, once, that it will not hear it.
    StateUIEvents.declares(GalleryContract.batteryChanged)

    // UPower's display device signals each change of its properties, the battery's among them.
    guard let device = GalleryPower.device else { return }
    // A C callback carries no context; the report is named in full.
    let changed: @convention(c) (OpaquePointer?, OpaquePointer?, OpaquePointer?, gpointer?) -> Void = { _, _, _, _ in
        MainActor.assumeIsolated { GalleryEventSources.report() }
    }
    g_signal_connect_data(
        UnsafeMutableRawPointer(device), "g-properties-changed", unsafeBitCast(changed, to: GCallback.self), nil,
        nil, GConnectFlags(rawValue: 0))
    report()
}

@MainActor
private static func report() {
    let (level, charging) = GalleryPower.battery()
    // Nothing is raised without a battery, nor for a notice that left it as it was.
    guard level > 0, lastSaid?.level != level || lastSaid?.charging != charging else { return }

    lastSaid = (level, charging)
    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
}
```

## Running

```bash
stateui run --project apps/HelloWorld --host gtk
stateui run --project apps/HelloWorld --host gtk --gdb
```

`stateui run` builds the head, installs it for the user, stops a running
copy and starts it, its output in the terminal; Ctrl+C ends it. A build
publishes the head beside its libraries and its pictures; installing writes
what the desktop shows the application by: its icon,
`Resources/AppIcon/appicon_gnome.svg`, and an entry starting that build,
both named by the application's ID, in `~/.local/share/icons` and
`~/.local/share/applications` - `stateui install --artifact <folder>` writes
them for a build alone. GNOME finds a window's icon through that entry.
`--configuration release` builds the optimized head; `--gdb` runs it
under gdb, the stack of every GTK critical and of a crash said as it comes,
the application going on past a critical, the run ending with its status;
`--debugger` holds it for LLDB, saying the commands that reach it. Every `STATEUI_` variable of the
shell that runs it - `STATEUI_TALLY=1`, `STATEUI_INSPECT=1` - reaches the
application.

In VS Code, with **GTK** chosen in the status bar, **StateUI: Debug** has the
tool build and install the head and starts it under `lldb-dap`, so a
breakpoint in the application's Swift holds from the first line.

## Packaging

```bash
stateui package --project apps/Gallery --host gtk
```

`stateui package` builds an application's head for release and lays it in
`--output`, else `artifacts/<application>/GTK`, made anew: the head, the
StateUI libraries it links, and its pictures in `Images/`. It lays nothing the
system provides - GTK, libadwaita, WebKitGTK: the machine that runs the folder
has them installed. **StateUI: Package** in the editor does so for the
application chosen, and lays the head in `artifacts/<application>/GTK` of the
application's workspace - the folder of the stateui-workspace.json listing it,
a checkout's or a project group's.

## Testing

```bash
stateui repo test --suite host:gtk
stateui repo test --suite host:gtk --filter GTKConformanceTests/testButton
```

The suite is XCTest. GTK's widgets stand on the test thread with no main loop
running: the suite starts libadwaita once, registers an application for its
windows, and turns GLib's loop itself where GTK lays out and draws. The
windows open on the desktop's display, so the suite runs in a desktop
session. Unfiltered, the foundation's own Linux tests run first, and the
host's facade and its web view's backend are held to their API records last.

The suite runs the conformance families too, one test a family -
`GTKConformanceTests/testButton` - with the web view's backend registered.
On Wayland an application owns the selection and the clipboard only while a
window of its is active: a selection made, or words put on the clipboard,
before its window first comes active are lost as it does, in a GTK
application of any kind. So a case of the families writing either - TextInput
and Application - waits until its window is active, at most three seconds.
A run holds what it says to `lib/StateUI/exports/`: what the host declares to
`gtk.txt`, and each family's verdicts to `marks/gtk/<Family>.txt`; a run that
says otherwise fails. `stateui repo conformance run --host gtk --record` writes them instead
- `--all` every family and what the host declares, `--changed` the families
whose verdicts stand at another revision or at none, `--family <name>` the
ones named - each verdict file under the revision its family stands at in
`lib/StateUI/StateUI.Conformance/revisions.txt`, then renders the
[platform contract](../platform-contract.md#reading-the-matrix) and
[the control dictionary](../controls/README.md) from them;
`stateui repo conformance status --host gtk` says where they stand, and
`stateui repo api record --host gtk` writes the API records:

```bash
stateui repo conformance run --host gtk --all --record
stateui repo conformance run --host gtk --changed --record
```

In the editor, with GTK chosen, **StateUI: Conformance - Rebuild all**
and **Rebuild changed** run the same.
