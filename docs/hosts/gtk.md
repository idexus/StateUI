# GTK host

The GTK host shows your application on Linux with GTK 4 and libadwaita, as
GNOME's own applications look. The head that starts it is `Platforms/GTK`,
which `stateui new` makes.

| You want to | Write |
| --- | --- |
| see what this machine lacks | `stateui doctor --host gtk` |
| run the application | `stateui run --host gtk` |
| find out why it crashed | `stateui run --host gtk --gdb` |
| debug it | choose **GTK** in VS Code's status bar and press **F5** |
| build a folder for release | `stateui package --host gtk` |
| do it from a Mac | add `--device Ubuntu`, a guest's name ([Every host from one Mac](every-host-from-a-mac.md)) |

Run the commands in your application folder, beside `stateui.json`.
From elsewhere, [specify the application with `--project`](README.md#the-commands-on-every-host).

## Requirements

Linux on arm64 or x64, with a desktop session to show the windows in. Of the
Ubuntu releases, 26.04 or newer has the libraries.

| What | On Ubuntu | On Arch |
| --- | --- | --- |
| Swift 6.4, from swift.org | [its installer](https://www.swift.org/install/linux/) | its build for UBI 9 |
| GTK 4.20 or newer | `libgtk-4-dev` | `gtk4` |
| libadwaita 1.7 or newer | `libadwaita-1-dev` | `libadwaita` |
| libsoup 3, for an application's requests | `libsoup-3.0-dev` | `libsoup3` |
| pkg-config | `pkg-config` | `pkgconf` |
| what draws an SVG picture | `librsvg2-common` | `glycin` |
| WebKitGTK 6.0, for a [WebView](../controls/WebView.md) alone | `libwebkitgtk-6.0-dev` | `webkitgtk-6.0` |

On Ubuntu two commands install all of it but Swift, with Git and the libraries
Swift links. The lists are updated first, since a new system's may name
packages that are gone:

```bash
sudo apt-get update
sudo apt-get install -y git gnupg2 libcurl4-openssl-dev libpython3-dev libxml2-dev libncurses-dev libz3-dev pkg-config zlib1g-dev libgtk-4-dev libadwaita-1-dev libsoup-3.0-dev librsvg2-common libwebkitgtk-6.0-dev
```

The debugger, the toolchain's `lldb-dap`, needs the Python of the distribution
the toolchain was built for. On another one install that Python too: a
toolchain for UBI 9 takes `libpython3.9`, `python39` from the AUR on Arch.
`stateui doctor --host gtk` says what of this the machine has.

## The head

A head is two statements. HelloWorld's, whole:

```swift quote
import HelloWorldUI
import StateUI
import StateUIGTK

HelloWorldApp.register()
GTKHost.run()
```

`register` names the application to the host; `run` hands GTK the thread and
never returns: the process ends when the last window closes.

What the application adds to the host goes between the two. The Gallery's
head registers its own [controls, acts and
events](#controls-acts-and-events-registered-in-swift) and the web view:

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

### A web view

GTK ships no web engine, so the web view is a package apart, a
backend. An application that shows one adds three things to its head:

1. in `Platforms/GTK/Package.swift`, the package among `dependencies`. Its path
   is the one the manifest has for `StateUIRoot`, with
   `/lib/Backends/WebView.GTK` after it; for the folders of
   [Getting started](../getting-started.md):

   ```swift quote
   .package(name: "StateUIWebViewGTK", path: "../../../../StateUI/lib/Backends/WebView.GTK"),
   ```

2. in the same file, its product among the executable target's dependencies:

   ```swift quote
   .product(name: "StateUIWebViewGTK", package: "StateUIWebViewGTK"),
   ```

3. in `main.swift`, `import StateUIWebViewGTK`, and
   `GTKWebViewBackend.register()` before `GTKHost.run()`.

Without it the web view's name is in red.

## Running

From the root of the StateUI checkout, run HelloWorld on this Linux desktop.

```bash
stateui run --project apps/HelloWorld --host gtk
```

The tool builds the application and installs its desktop entry and icon
in `~/.local/share/applications` and `~/.local/share/icons`. It then stops
any running copy and starts the new one.

To install a build without starting it, run `stateui build --host gtk`
in your application's folder. The command prints the executable path.
Pass its **containing folder** to `stateui install --artifact <folder>`.
That folder contains `artifact.json`.

With `--gdb` the application runs under gdb, and the stack of each GTK
critical and of a crash is printed as it comes. The application goes on past a
critical.

## Debugging

In VS Code, choose **GTK** and press **F5**. A breakpoint in your code, in
StateUI or in the host holds from the first line.

From a terminal, `--debugger` holds the head for the toolchain's `lldb-dap`
and says where it listens. `--gdb` and `--debugger` do not go together:

```bash
stateui run --host gtk --debugger
```

## Packaging

```bash
stateui package --host gtk
```

For an application named Notes, this creates `artifacts/Notes/GTK` with
the program, the StateUI libraries it links and its pictures. The build
targets this machine's architecture. Before sharing it, check what the
recipient needs.

| For | What is left to do |
| --- | --- |
| a machine without the libraries | GTK, libadwaita, libsoup and, for an application with a web view, WebKitGTK are the system's, and the Swift runtime is the toolchain's: the machine needs all of them |
| a user expecting an installer | the tool makes a folder: no `.deb`, no Flatpak |
| GNOME's overview | the folder holds no desktop entry and no icon; your package installs them |

## What is GNOME's own

**Windows.** `openWindow` opens a window beside the others. The application is
one instance: started again, it brings its window forward. It ends with its
last window.

**The bar and the menus.** Each page has a header bar of its own, which slides
with it. Tabs are in a bar beneath it, and a sidebar beside the detail or,
in a narrow window, over it. A page's `.menuBar` is the header bar's main menu
([Toolbars and menus](../interface/toolbars-and-menus.md)).

**A link of your own scheme**, `notes://note/7`, is a line in the head's
`Platforms/GTK/link-schemes`, one scheme a line:

```text
notes
```

Add the file to the head's `exclude` ([Where each thing
goes](README.md#where-each-thing-goes)). The entry a run installs takes the
scheme, and the page hears the link with
[`.onLinkOpened`](../interface/application-and-sessions.md#links-into-the-application).

**Permissions**: an application outside a sandbox declares none.

**The icon** is `Resources/AppIcon/appicon_gnome.svg`, named after the
identifier in `stateui.json`. Give the application an identifier of its own
before you share it: two with one identifier are one application to GNOME.
Pictures are used as they are, SVG included.

**Swift for this host alone** goes under `#if GTK`.

## Controls, acts, and events registered in Swift

Write the element's contract and view first, with [Extending
StateUI](../interface/extending.md#an-element-of-your-own); the words used
below are explained [once for all hosts](README.md#a-control-an-act-and-an-event-of-your-own).
The Gallery's native halves are in `apps/Gallery/Platforms/GTK/Host/`.

### A control

On this host a control is a Swift object that makes and holds a GTK widget, a
`GTKControl`:

```swift quote
@MainActor
public protocol GTKControl: AnyObject {
    /// The widget the control shows.
    var widget: UnsafeMutablePointer<GtkWidget> { get }
}
```

- Take the widget's floating reference as you make it, `g_object_ref_sink`,
  and let go of it in `deinit`.
- A C callback carries no context. Hand it the control as its data, and enter
  the main actor in it with `MainActor.assumeIsolated`.
- The host sizes the widget by GTK's own measure.

The Gallery's traffic light, whole: the object, then its registration. The file
imports `CStateUIGTK`, `StateUI`, `StateUIGTK` and the application's own module,
`NotesUI` in an application named Notes:

```swift listing InteropControlSample.GTK.swift
// Platforms/GTK/Host/TrafficLightWidget.swift
/// Three lamps in a housing, one lit at a time - a `GtkDrawingArea` that knows nothing of StateUI.
///
/// `register()`, at the end of this file, adds it for `TrafficLightContract`, and that registration is the whole
/// bridge. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
///
/// A `GTKControl` is an object holding the widget it shows.
@MainActor
final class TrafficLightWidget: GTKControl {
    let widget: UnsafeMutablePointer<GtkWidget>

    /// A lamp was tapped; the argument is its index, top to bottom. The control does not switch itself: it reports,
    /// and whoever owns the state decides.
    var onLampTapped: ((Int) -> Void)?

    /// Which lamp is lit.
    var signal = TrafficSignal.stop {
        didSet { if signal != oldValue { gtk_widget_queue_draw(widget) } }
    }

    private static let lampColors: [(red: Double, green: Double, blue: Double)] = [
        (0.898, 0.282, 0.302), (0.961, 0.710, 0.275), (0.275, 0.706, 0.373),
    ]
    private static let lampSide = 44.0
    private static let spacing = 10.0
    private static let padding = 12.0

    private let click: OpaquePointer

    /// The housing and its three lamps, drawn by cairo, and one click gesture read by where it lands.
    init() {
        widget = gtk_drawing_area_new()
        g_object_ref_sink(widget)
        click = gtk_gesture_click_new()
        let area = UnsafeMutablePointer<GtkDrawingArea>(OpaquePointer(widget))
        gtk_drawing_area_set_content_width(area, Int32(Self.padding * 2 + Self.lampSide))
        gtk_drawing_area_set_content_height(area, Int32(Self.padding * 2 + Self.lampSide * 3 + Self.spacing * 2))

        // A C callback carries no context: the control rides along as its data, and lives as long as the widget.
        let me = Unmanaged.passUnretained(self).toOpaque()
        gtk_drawing_area_set_draw_func(area, { _, cairo, width, height, data in
            nonisolated(unsafe) let cairo = cairo
            MainActor.assumeIsolated {
                Unmanaged<TrafficLightWidget>.fromOpaque(data!).takeUnretainedValue()
                    .draw(cairo, width: Double(width), height: Double(height))
            }
        }, me, nil)

        let released: @convention(c) (OpaquePointer?, Int32, Double, Double, gpointer?) -> Void = { _, _, x, y, data in
            MainActor.assumeIsolated {
                Unmanaged<TrafficLightWidget>.fromOpaque(data!).takeUnretainedValue().clicked(x: x, y: y)
            }
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(click), "released", unsafeBitCast(released, to: GCallback.self), me, nil,
            GConnectFlags(rawValue: 0))
        gtk_widget_add_controller(widget, click)
    }

    isolated deinit {
        gtk_drawing_area_set_draw_func(UnsafeMutablePointer<GtkDrawingArea>(OpaquePointer(widget)), nil, nil, nil)
        gtk_widget_remove_controller(widget, click)
        g_object_unref(widget)
    }

    /// Where lamp `index` stands in a widget `width` wide.
    private func lampCenter(_ index: Int, width: Double) -> (x: Double, y: Double) {
        (width / 2, Self.padding + Self.lampSide / 2 + Double(index) * (Self.lampSide + Self.spacing))
    }

    /// The housing, the lit lamp at full color and the others dimmed to embers.
    private func draw(_ cairo: OpaquePointer?, width: Double, height: Double) {
        let radius = 18.0
        cairo_new_sub_path(cairo)
        cairo_arc(cairo, width - radius, radius, radius, -Double.pi / 2, 0)
        cairo_arc(cairo, width - radius, height - radius, radius, 0, Double.pi / 2)
        cairo_arc(cairo, radius, height - radius, radius, Double.pi / 2, Double.pi)
        cairo_arc(cairo, radius, radius, radius, Double.pi, Double.pi * 3 / 2)
        cairo_close_path(cairo)
        cairo_set_source_rgb(cairo, 0.102, 0.090, 0.145)
        cairo_fill(cairo)

        for (index, color) in Self.lampColors.enumerated() {
            let center = lampCenter(index, width: width)
            cairo_arc(cairo, center.x, center.y, Self.lampSide / 2, 0, Double.pi * 2)
            cairo_set_source_rgba(cairo, color.red, color.green, color.blue, Int32(index) == signal.rawValue ? 1 : 0.18)
            cairo_fill(cairo)
        }
    }

    /// Which lamp the click landed on, reported - the state decides what is lit next.
    private func clicked(x: Double, y: Double) {
        let width = Double(gtk_widget_get_width(widget))
        for index in Self.lampColors.indices {
            let center = lampCenter(index, width: width)
            if abs(x - center.x) <= Self.lampSide / 2, abs(y - center.y) <= Self.lampSide / 2 {
                onLampTapped?(index)
                return
            }
        }
    }
}

// MARK: - Registration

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

Its `deinit` takes back what was handed to C, which would otherwise call a control
that is gone.

A widget that draws with the GPU is registered the same way: the Gallery's
`Cube3D` is a `GtkGLArea` turned by its tick callback, which GTK calls only
while the widget is on screen.

### Properties taken together

A rating stays within the bar's stars, whichever of the two changed, so the
Gallery's rating bar takes both at once. It also reports the rating the user
taps:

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

`children` hands a control the children it draws itself, as a map draws its
markers. GTK has no map of its own, so a [Map](../controls/Map.md) is the
application's here: until the head registers one, the map's name stands in
red. The Gallery registers a map on
[Android](android.md#children-a-control-draws) and on
[the Web](web.md#children-a-control-draws); on Linux it is registered the same
way.

### GTK from a head

A head calls GTK through `CStateUIGTK`, imported beside `StateUIGTK`: GTK's and
libadwaita's own C functions. GLib's flags have names of their own there,
`STATEUI_SIGNAL_MATCH_DATA` for `G_SIGNAL_MATCH_DATA`, which build with every
GLib; GLib's own are imported in two ways, by its release.

### An act

A performer is handed what the act's contract declares and answers what it
declares. It runs on the main thread and may await. One on a control is handed
that control:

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

The application calls both as [Extending
StateUI](../interface/extending.md#host-extension-actions) shows. What a
performer throws, the call throws, as `StateUIError.notPerformed` with the
reason.

### An event without a control

Declare the event where its source is wired, and raise it as the platform
reports - here the battery, as UPower tells it:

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

A raise nobody listens to is nothing wrong, so wire the source always. The
application hears it with `.onHostEvent`
([Host-extension events](../interface/extending.md#host-extension-events)).
