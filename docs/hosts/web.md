# Web host

The Web host renders a StateUI application in a browser's page, as the
browser's own elements. The application, the library and the host are one
WebAssembly module - Swift compiled with the Swift SDK for WebAssembly - which
applies the typed sparse patches of the
[host contract](../internals/host-contract.md) and calls the page's DOM
through a small JavaScript relay beneath it. The relay makes, places and
changes elements as Swift says and calls Swift back when one hears an event;
it decides nothing of StateUI's.

It presents the library's controls and pages, each the browser's own element
where the browser has one - `<button>`, `<input>`, `<select>`, `<progress>`,
`<img>`, `<canvas>`, `<iframe>`, a modal `<dialog>` - and StateUI's own
arrangement of them where it has none: a map is the application's, which it
registers with the host. Each stands in the look the browser gives it and the
light or dark appearance of the user's system, until the application gives it
a look of its own. The browser
lays them out: each child's margin, alignments and sizes are written as its
CSS, so it stands where StateUI places it on every host. It shows any other
control's name in red where the control belongs, so a gap is visible rather
than silent. The page the user sees names the browser's tab. A page is one
window, the browser's own: `openWindow` asking for another is refused with
`WindowError.unsupported`, as on a phone, and the inspector offers no window
of its own.

```text
lib/StateUI/StateUI.Web/
  Sources/StateUIWeb/        the host: its runtime, elements, registrations, layout and window
  Sources/CStateUIWeb/       the relay's functions, as the module imports them
  JavaScript/
    stateui-web.js           the relay, and the system interface a Swift program asks of its machine
    stateui-web.css          the look of the page's elements
    index.html               the page a head runs in
  Testing/                   a package of its own: the host's suite, compiled for WebAssembly, the page in
                             Node it runs over, and what it runs in a browser
apps/<App>/Platforms/Web/
  main.swift                 the application's Web head
  Host/                      what this host answers for the application
  Page/                      what the application adds to its page: its scripts, and head.html
```

## Requirements

The host builds on macOS and on Linux:

- swift.org's Swift 6.4.2 toolchain, not Xcode's, first on `PATH`, and the
  Swift SDK for WebAssembly of the same release,
  `swift-6.4.2-RELEASE_wasm`, which `swift sdk install` installs
  ([Getting started with WebAssembly](https://www.swift.org/documentation/articles/wasm-getting-started.html));
  its `_wasm-embedded` sibling is Embedded Swift, which StateUI does not use;
- a browser;
- Node.js 20 or newer, and Google Chrome or Chromium, for the host's own
  suite.

## The head

An application's Web head is an executable the browser runs: the page loads
the module and runs its `main`, which names the application and shows it in
the page. `main` returns; from then on the browser calls the application as
the user acts and as the display draws. The Gallery's head:

```swift listing web.md.head
// Platforms/Web/main.swift
import GalleryUI
import StateUI
import StateUIWeb

// Name the application to the host, then say what this host answers for it
// before it runs - the controls it realizes, the acts it performs and the
// pushes it reports, each in Host/ beside this file, their scripts in Page/ -
// and show it in the page; the browser calls it from then on.
GalleryApp.register()
GalleryControls.register()
GalleryActs.register()
GalleryEventSources.start()
WebHost.run()
```

What `app.info` tells the application - its name, identifier, version and
build - is its `stateui.json`'s, which the tool lays beside the page's
`index.html` and the page reads as it starts: a page has no record of an
application of its own. The browser keeps the application's values under its
identifier.

The trait `Web` is what makes a build a Web one: the head's own package,
`Platforms/Web`, makes the module and enables the trait on the application,
which defines the `WEB` compilation condition for every module of the
application, and on `lib/StateUI.Head`, which brings the `StateUIWeb` host to
the head and links it with an 8 MB stack. A page loads one module, so the
application, StateUI and the host link into it: built for WebAssembly, a
package takes StateUI's static product, `StateUIStatic`. Swift written for
this host alone stands under `#if WEB`.

A new application - **StateUI: New Application** in the editor, or
`stateui new Notes` - has a Web head, as HelloWorld does.

## The page

The page a head runs in is the library's `index.html`: it loads the relay and
the module, and shows the application's name while the module loads. The
head's `Page` folder - `apps/<App>/Platforms/Web/Page` - adds the
application's own to it. Each script there is laid beside the page and loaded
before the application starts ([Controls, acts, and events registered in
Swift](#controls-acts-and-events-registered-in-swift)). `head.html` is written
into the page's head as it stands: what a search engine reads of the page and
what a link to it shows - its description, the address it is found at, its
preview.

```html
<title>Notes - Plain notes, kept</title>
<meta name="application-name" content="Notes">
<meta name="description" content="Notes keeps what you write, on every device you use.">
<link rel="canonical" href="https://notes.example/">
<meta property="og:title" content="Notes - Plain notes, kept">
<meta property="og:image" content="https://notes.example/preview.jpg">
```

A `<title>` there names the page while the module loads, and what a link to
it shows; without one the page is named after the application. The name the
page shows as the module loads is the head's `application-name`, else its
`<title>`, else the application's folder's - which has room for no spaces or
accented letters. Once the
application runs, the tab names the page it shows beside the site's name the
head gives in `application-name` - "Home - Notes" - and the page alone where
the head gives none. The Gallery's describes StateUI at stateui.dev:
`apps/Gallery/Platforms/Web/Page/head.html`.

## Controls, acts, and events registered in Swift

An application extends the host from its Web head: registrations run before
`WebHost.run`. A control of the application's own is an object that makes
and holds the page's element it shows, a `WebControl`; `StateUIControls.add`
says which contract it realizes, as on every host:

```swift quote
public static func add<Realized: ElementContract, Made: WebControl>(
    _ contract: Realized.Type,
    create: @escaping @MainActor (ControlReports<Realized>) -> Made,
    members: @MainActor (WebRegistration<Realized, Made>) -> Void = { _ in })
```

The element a control shows is a `WebDOMElement`: one of the browser's own,
or a custom element of the application's own JavaScript. A script in the
head's `Page` folder - `apps/<App>/Platforms/Web/Page/*.js` - is laid beside
the page and loaded before the application starts, so the element it defines
is the browser's own by the time a control makes one. The control tells the
element what it is through its attributes, and hears what it does through its
events:

```swift listing web.md.control
// Platforms/Web/Host/WebGLCube3DView.swift
/// A cube drawn by WebGL 2 in the page: the gallery's own element, `<gallery-cube3d>` of Page/cube3d.js, which knows
/// nothing of StateUI - told what it is through its attributes. The Swift half is Sources/Samples/Interop/Cube3D.swift.
@MainActor
final class WebGLCube3DView: WebControl {
    let element = WebDOMElement(tag: "gallery-cube3d")

    /// How long the cube's edge is, as a share of the element.
    var cubeSize = 0.6 {
        didSet { if cubeSize != oldValue { element.setAttribute("size", String(cubeSize)) } }
    }

    /// Which color it is painted, as the element reads it: the vocabulary's member number.
    var color = CubeColor.teal {
        didSet { if color != oldValue { element.setAttribute("color", String(color.rawValue)) } }
    }

    /// Whether it turns. Stopped, it holds the angle it had.
    var isSpinning = true {
        didSet { if isSpinning != oldValue { element.setAttribute("spinning", isSpinning ? "" : nil) } }
    }

    init() {
        element.setAttribute("size", String(cubeSize))
        element.setAttribute("color", String(color.rawValue))
        element.setAttribute("spinning", "")
    }
}

extension WebGLCube3DView {
    /// Adds the cube for `Cube3DContract`. Said once, before the application runs.
    static func register() {
        StateUIControls.add(Cube3DContract.self, create: { _ in WebGLCube3DView() }) { cube in
            cube.property(Cube3DContract.size) { control, size in control.cubeSize = size ?? 0.6 }
            cube.property(Cube3DContract.color) { control, color in control.color = color ?? .teal }
            cube.property(Cube3DContract.isSpinning) { control, spinning in control.isSpinning = spinning ?? true }
        }
    }
}
```

The host places, sizes and shows the element as it does its own, and lets
go of it with its element. The Gallery's cube - `<gallery-cube3d>`, WebGL 2
on a canvas of its own - is `apps/Gallery/Platforms/Web/`. An element tells
a number in its event's `detail` to `listen(_:number:)` and words to
`listen(_:words:)`.

### Properties taken together

A control that must take properties together - a rating bar its stars and
its rating, a web view its agent before its page - names them with `applies`,
and is handed them whole whenever any of them changes: each as the type its
contract declares, and whether it changed (`ControlValues`). Each `property`
alone comes in no promised order. The Gallery's rating bar also reports the
rating the user taps, with `reports.report`:

```swift listing web.md.applies
// Platforms/Web/Host/RatingBarElement.swift
StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarElement in
    let bar = RatingBarElement()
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
element of its own on the page.

```swift listing web.md.children
// Platforms/Web/Host/GoogleMapElement.swift
StateUIControls.add(MapContract.self, create: { reports in GoogleMapElement(reports) }) { map in
    map.property(MapContract.region) { control, region in control.show(region) }
    map.property(MapContract.imagery) { control, imagery in control.show(imagery) }
    map.property(MapContract.showsTraffic) { control, on in control.set("traffic", on ?? false) }
    map.property(MapContract.showsUserLocation) { control, on in control.set("user-location", on ?? false) }
    map.property(MapContract.isZoomEnabled) { control, on in control.set("no-zoom", on == false) }
    map.property(MapContract.isScrollEnabled) { control, on in control.set("no-scroll", on == false) }
    map.declares(MapContract.locationClicked)
    map.children(
        MapMarkerContract.self,
        properties: TextElementContract.text, MapMarkerContract.subtitle, MapMarkerContract.location,
        MapMarkerContract.meaning,
        events: MapMarkerContract.selected, MapMarkerContract.detailsClicked
    ) { control, markers in
        control.show(markers)
    }
}
```

A `Map` is the application's on the Web - the browser has no map of its own -
registered the same way, with the provider and the key it needs. The
Gallery's is Google's: `<gallery-map>` over the Maps JavaScript API, its
markers the map's children. Its key is the application's own, never the
repository's - `Page/google-maps-key.js`, which git keeps out, sets
`StateUI.googleMapsKey`:

```javascript
StateUI.googleMapsKey = "your key";
```

Without a key Google marks the map for development only, and the Gallery says
so under it. The Gallery's Map sample draws the map on the Web only in a build
with its trait `WebMap` - `stateui run --project apps/Gallery --host web
--trait WebMap` - as the map is the one sample that runs another site's code in
the page; built without it, as the page the Gallery publishes is, the sample
says in the map's place that a developer's key brings it.

Google's API keeps every map it makes for as long as the page lives, so a map
is made once and reused: a `<gallery-map>` that leaves the page hands its map,
bare of its markers and layers, to the next one.

### Acts and events

An act of the application's own is performed with `StateUIActs.add`, and an
act on one of its controls with `StateUIActs.add(_:on:_:)`, which hands
the performer that control. An event of the application's own is declared
with `StateUIEvents.declares` and raised with `StateUIEvents.raise`; every
`HostEvents.on` subscription hears it.

What only a page's JavaScript reaches - its console, its battery - the
application's own scripts reach for it. A script answers an act by name on
`StateUI.acts`, and tells with `StateUI.tell(name, words)`; Swift calls the
one with `StateUIScripts.call` - awaiting its promise, throwing why it broke -
and hears the other with `StateUIScripts.hear`:

```swift listing web.md.acts
// Platforms/Web/Host/GalleryActs.swift
StateUIActs.add(GalleryContract.log) { line in
    _ = try await StateUIScripts.call("log", line)
}

// Platforms/Web/Host/GalleryEventSources.swift
StateUIScripts.hear("battery") { words in
    let (level, charging) = GalleryActs.battery(words)
    guard level > 0 else { return }
    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
}
```

```text
// Page/gallery-acts.js
StateUI.acts.log = (line) => { console.log(line); return ""; };
navigator.getBattery?.().then((power) => {
    const tell = () => StateUI.tell("battery", `${power.level} ${power.charging}`);
    power.addEventListener("levelchange", tell);
    tell();
});
```

Words cross both ways: what an act takes and answers is written in them. A
browser that says nothing of its battery answers 0 and tells nothing.

## Running

```bash
stateui run --project apps/HelloWorld --host web
stateui run --project apps/Gallery --host web --configuration release --device com.google.Chrome
stateui run --project apps/Gallery --host web --listen lan
```

`stateui run` builds the head, lays its page out beside the module -
`index.html`, the relay and its stylesheet, the module and the pictures in
`Images/` - serves it at `http://127.0.0.1:8460/` and opens it in the
system's browser; Ctrl+C stops the server. The port stays the same from run
to run, so the page's address, and what the browser keeps for it, does too;
where another program holds it, the page is served on a free port, and the
address said is the one to open. `--port <port>` names another, refused where
it is taken. The page is served to this machine alone; `--listen lan` serves
it on every interface, so a phone or a tablet on its network opens it, each
address said. `--device` names the browser - `stateui devices --host web`
lists those installed, the system's own marked - and `--device none` opens
none. Every `STATEUI_` variable of the shell that runs it - `STATEUI_TALLY=1` -
reaches the application as a parameter of the page's address, which the application reads as its environment.
`stateui build` builds and lays the page out, serving nothing.

Safari on iOS and iPadOS 27 runs a page served over plain http with no JIT
while its feature flag *Enable EnhancedSecurity Heuristics* is on (Settings ▸
Apps ▸ Safari ▸ Advanced ▸ Feature Flags): the module is interpreted, several
times slower. To judge how fast a page runs on such a device, turn the flag
off while testing, or serve the page over https, as a deployed page is.

What the application prints goes to the browser's console, and so does a
failure; one that stops the module as it starts also shows in red on the
page.

In VS Code, with **Web** chosen in the status bar, a third item shows the
browser - click it, or run **StateUI: Select Browser**, which offers the
browsers installed on this machine, the system's own first. **StateUI: Debug**
has the tool build and serve the page; **StateUI Run** follows the server, and
the notification that follows it stops it. In Chrome, Edge or another of
Chromium's browsers, VS Code's own JavaScript debugger then starts the browser
on the page, in a profile of its own: the page's console is in the Debug
Console, and ending the session stops the server. Any other browser, and
**StateUI: Release**, the tool opens.

A breakpoint on a line of Swift holds there through VS Code's WebAssembly
DWARF Debugging extension (`ms-vscode.wasm-dwarf-debugging`), which
**StateUI: Debug** offers to install where it is missing: the debugger reads
the module's DWARF, which a debug build keeps, steps through Swift's lines and
names Swift's functions in the call stack. The variables it shows are
WebAssembly's - the module's locals, globals and stack - not Swift's: the
browser's debugger reads no Swift types.

In Safari 27 or newer, **StateUI: Debug** has the tool open the page in
Safari and `lldb-dap` attach to it through Safari's WebAssembly debugger.
Turn it on once: Safari's Settings, Advanced, *Show features for web
developers*, then Develop, Feature Flags, *Experimental WebAssembly
Debugger (Disables JIT)*. Safari 27 comes to macOS 26 by Software Update;
`stateui doctor` says whether this Mac has it. LLDB stops on a line of Swift
and walks Swift's call stack into StateUI itself; attaching takes some
seconds while it reads the module's debugging information, and the page runs
without Safari's JIT while the flag is on. It does not yet read a variable's
value: the variables show their Swift types alone.

## Packaging

```bash
stateui package --project apps/HelloWorld --host web --output artifacts/HelloWorld/Web
```

`stateui package` builds the head for release and lays its page in the
folder named, else `artifacts/<application>/Web`, made anew: a folder any web
server serves as it is. **StateUI: Package** in the editor does so for the
application chosen, and lays the page in `artifacts/<application>/Web` of the
application's workspace - the folder of the stateui-workspace.json listing it.

## Testing

```bash
stateui repo test --suite host:web
stateui repo test --suite host:web --filter WebLayoutViewTests/testAReorderedLayoutStandsItsChildrenInTheirNewOrder
stateui repo test --suite host:web --filter Button
```

The suite is XCTest, in `lib/StateUI/StateUI.Web/Testing`, compiled for
WebAssembly; its facade is held to its API record first. The host's own tests
run in Node - Node 20 or newer - over a page with just enough of a DOM:
elements holding their children in order, their attributes, style and
listeners. The host's own relay stands beneath it, and the suite reads what
the page holds through functions of its own. It proves what the host does to
the page's elements, not how a browser draws them.

Add each class that needs a browser to
[the ordered browser list](../../lib/StateUI/StateUI.Web/Testing/browser-tests.json).
Keep touch screen checks before the desktop pointer checks. Ordinary Node
tests are discovered directly from the compiled test module. The checkout
names the conformance class separately, with one run per family.

What needs a browser's own page runs next in Google Chrome or Chromium,
headless - or the browser `STATEUI_BROWSER` names: the conformance suite,
with the user's input as the browser takes it - every family, or the one
`--filter` names - and the host's tests that run a host. Every verdict is held
to the marks recorded, nothing written.

`stateui repo conformance run --host web --record` writes them instead
- `--all` every family and what the host declares, `--changed` the families
whose verdicts stand at another revision or at none, `--family <name>` the
ones named - each verdict file under the revision its family stands at in
`lib/StateUI/StateUI.Conformance/revisions.txt`, then renders the
[platform contract](../platform-contract.md#reading-the-matrix) and
[the control dictionary](../controls/README.md) from them;
`stateui repo conformance status --host web` says where they stand, and
`stateui repo api record --host web` writes the API records:

```bash
stateui repo conformance run --host web --all --record
stateui repo conformance run --host web --changed --record
```

In the editor, with the Web chosen, **StateUI: Conformance - Rebuild all**
and **Rebuild changed** run the same.
