# Web host

The Web host shows your application in a browser's page, as the browser's own
elements. The head that starts it is `Platforms/Web`, which `stateui new`
makes. It compiles to one WebAssembly module: your application, StateUI and
the host together.

| You want to | Write |
| --- | --- |
| see what this machine lacks | `stateui doctor --host web` |
| run the application, its page opened in the browser | `stateui run --host web` |
| open it on a phone or a tablet of your network | add `--listen lan` |
| judge how fast it is | add `--configuration release` |
| debug it | choose **Web** and a browser in VS Code's status bar and press **F5** |
| build the page to publish | `stateui package --host web` |

Run the commands in your application folder, beside `stateui.json`.
From elsewhere, [specify the application with `--project`](README.md#the-commands-on-every-host).

## Requirements

The host builds on macOS and on Linux.

- swift.org's Swift 6.4.2 toolchain, `swift-6.4.2-RELEASE`, first on `PATH`; on
  a Mac that is not Xcode's;
- the Swift SDK for WebAssembly of the same release,
  `swift-6.4.2-RELEASE_wasm`, installed with
  [`swift sdk install`](https://www.swift.org/documentation/articles/wasm-getting-started.html).
  The one named `_wasm-embedded` is another, which StateUI does not use;
- a browser.

`stateui doctor --host web` says what of this the machine has.

## The head

A head is two statements. HelloWorld's, whole:

```swift quote
import HelloWorldUI
import StateUI
import StateUIWeb

HelloWorldApp.register()
WebHost.run()
```

`register` names the application to the host; `run` shows it in the page and
**returns**: from then on the browser calls the application, as the user acts
and as the display draws.

What the application adds to the host goes between the two. The Gallery's
head registers its own [controls, acts and
events](#controls-acts-and-events-registered-in-swift):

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

## Running

From the root of the StateUI checkout, try HelloWorld in your default browser,
in Chrome on a Mac, or on your local network. Choose one command.

```bash
stateui run --project apps/HelloWorld --host web
stateui run --project apps/HelloWorld --host web --device com.google.Chrome
stateui run --project apps/HelloWorld --host web --listen lan
```

The tool builds the module, serves the page at `http://127.0.0.1:8460/` and
opens it. Ctrl+C stops the server.

- **The address stays the same** from run to run, and so does what the browser
  keeps for it. Where another program holds the port, the page is served on a
  free one and the tool says which. `--port` names your own.
- **`--device`** takes a browser `stateui devices --host web` lists; `none`
  opens none.
- **`--listen lan`** serves the page to your network and says each address.
  Without it this machine alone reaches the page.
- **What the application prints** is in the browser's console. A failure that
  stops the module as it starts also shows in red on the page.
- **A `STATEUI_` variable** travels in the page's address:
  `?STATEUI_TALLY=1`.

A debug module is large and slow; measure a release one. On an iPhone or iPad
with iOS 27, Safari runs a page served over plain `http:` several times
slower, since it compiles no code while its flag *Enable EnhancedSecurity
Heuristics* is on (Settings, Apps, Safari, Advanced, Feature Flags). Turn it
off while you measure, or serve the page over `https:`, as a published page is.

## Debugging

In VS Code, choose **Web** and a browser, and press **F5**. What you get
depends on the browser:

| Browser | A breakpoint on a line of Swift | Variables |
| --- | --- | --- |
| Chrome, Edge and others of Chromium | through the *WebAssembly DWARF Debugging* extension, which the launch offers to install | WebAssembly's own, not Swift's |
| Safari 27 or newer, on a Mac | through `lldb-dap`, once its debugger is on | their Swift types, without their values |
| another | none: the page opens, and its console says what the application prints | none |

Turn Safari's debugger on once: Safari's Settings, Advanced, *Show features
for web developers*, then Develop, Feature Flags, *Experimental WebAssembly
Debugger (Disables JIT)*. While it is on every page runs slower.

From a terminal, `--debugger` with Safari as the browser says the LLDB commands
that reach the page.

## Packaging

```bash
stateui package --host web
```

For an application named Notes, the command puts `index.html`, the module,
StateUI's script and stylesheet, your scripts and the pictures in
`artifacts/Notes/Web`. Packaging uses
the release configuration by default. Web release builds optimize the
module for size and keep function names so a trap can identify the code
that failed. Use a debug build for source breakpoints.

Serve the folder at the root of a site or in a subfolder. Check these
deployment settings before publishing.

| For | What is left to do |
| --- | --- |
| a slow connection | a small application's module is about 6 MB compressed, and larger as it is: have the server compress it |
| the clipboard and other guarded parts of the browser | serve the page over `https:` |
| working with no network | the page has no service worker: write your own |

## What is the browser's own

**Windows.** The application has one window, the browser's page: `openWindow`
throws `WindowError.unsupported`.

**The bar and the menus.** The page's title, its way back and its actions are
in a bar at the top of the page, a sidebar beside the detail from 900 points of
width and over it below. The browser's Back button goes back in a stack. A
page's `.menuBar` is behind the bar's *More* button.

**A link** is the page's address with a fragment, `#note/7`, as the page opens
and as the fragment changes. Nothing is declared, and the page hears it with
[`.onLinkOpened`](../interface/application-and-sessions.md#links-into-the-application).

**Permissions** are the browser's to ask, as it needs them. A request to
another site is answered only where that site allows it
([Requests to a server](../interface/asking-the-platform.md#requests-to-a-server)).

**The platform's facts** are few here: no battery, no network, no display
([what each platform tells](../concepts/environment.md#what-the-library-offers)).

**Safari's bar on an iPhone** lies over the foot of the page, and is part of
its safe area: a scroller that says `.ignoresSafeArea(.vertical)` runs its rows
under it, and the last one still stops clear. The page asks its own content, so
where that is an `Adaptive` or a layout around the scroller, say it there too:
`Grid { Adaptive { … } }.ignoresSafeArea(.bottom)`.

The bar shrinks as the user scrolls down and comes back as they scroll up, where
the page is one `ScrollView` scrolling down, as large as the window and let
under the safe area at the top and the foot. What stands over it, a window's bar
or a `.safeAreaInset`, stays; one along the foot goes down with Safari's bar.
The bar keeps its size over an `ItemsView`, in a window with a sidebar, and
where the scroller stands in a view that clips, or on a gradient.

**Pictures** are used as they are, SVG included.

**Swift for this host alone** goes under `#if WEB`. A page has one thread:
code that blocks it freezes the page.

### The page

What the page says of itself to a search engine, and what a link to it shows,
is in the head's `Platforms/Web/Page/head.html`, written into the page's
head as it is:

```html
<title>Notes - Plain notes, kept</title>
<meta name="application-name" content="Notes">
<meta name="description" content="Notes keeps what you write, on every device you use.">
<link rel="canonical" href="https://notes.example/">
<link rel="icon" href="./Images/mark.svg">
<meta property="og:title" content="Notes - Plain notes, kept">
<meta property="og:image" content="https://notes.example/preview.jpg">
```

- `<title>` names the page while the module loads, and what a link to it
  shows. Without one the page has the application's name.
- `application-name` is the name the page says while it loads. Once the
  application runs, the tab reads the page's title beside it: *Home - Notes*.
- The icon is a file of `Resources/Images`, which are served beside the page.
- Every script in the `Page` folder is loaded before the application starts.

A first visit waits for the module, a few seconds on a slow line. Say in that
time what the page is: what stands in `Platforms/Web/Page/loading.html` is
shown under the name until the application is there.

```html
<p>Plain notes, kept on every device you use.</p>
```

It is plain HTML, sent with the page: nothing of the application runs in it.
Serve the page on a slow line to see it, with the browser's network tools.

Add the folder to the head's `exclude` ([Where each thing
goes](README.md#where-each-thing-goes)).

## Controls, acts, and events registered in Swift

Write the element's contract and view first, with [Extending
StateUI](../interface/extending.md#an-element-of-your-own); the words used
below are explained [once for all hosts](README.md#a-control-an-act-and-an-event-of-your-own).
The Gallery's native halves are in `apps/Gallery/Platforms/Web/`: Swift in
`Host/`, JavaScript in `Page/`.

### A control

On this host a control is a Swift object holding an element of the page, a
`WebControl`. The element is a `WebDOMElement`: one of the browser's own, or a
custom element your JavaScript defines. The Gallery's traffic light, whole:

```swift listing InteropControlSample.Web.swift
// Platforms/Web/Host/TrafficLightElement.swift
/// Three lamps in a housing, one lit at a time: the gallery's own element, `<gallery-traffic-light>` of
/// Page/traffic-light.js, which knows nothing of StateUI.
/// Told what it is through its attributes, heard through the events it raises.
///
/// `register()`, at the end of this file, adds it for `TrafficLightContract`, and that registration is the whole
/// bridge. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
@MainActor
final class TrafficLightElement: WebControl {
    let element = WebDOMElement(tag: "gallery-traffic-light")

    /// A lamp was tapped; the argument is its index, top to bottom. The control does not switch itself: it reports,
    /// and whoever owns the state decides.
    var onLampTapped: ((Int) -> Void)?

    /// Which lamp is lit.
    var signal = TrafficSignal.stop {
        didSet { if signal != oldValue { element.setAttribute("signal", String(signal.rawValue)) } }
    }

    init() {
        element.setAttribute("signal", String(signal.rawValue))
        element.listen("lamptap", number: { [weak self] index in self?.onLampTapped?(Int(index)) })
    }
}

extension TrafficLightElement {
    /// Adds the lamps for `TrafficLightContract`. Said once, before the application runs.
    static func register() {
        StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightElement in
            let light = TrafficLightElement()
            light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
            return light
        }) { light in
            // The value arrives typed - a TrafficSignal, not its number.
            light.property(TrafficLightContract.signal) { control, signal in
                control.signal = signal ?? .stop
            }
            light.declares(TrafficLightContract.lampTapped)
        }
    }
}
```

| You want | Write |
| --- | --- |
| to tell the element something | `element.setAttribute("signal", "2")`, or nil to take it away |
| to hear its event | `element.listen("lamptap") { … }` |
| a number or words from it | `element.listen("lamptap", number:)`, `listen(_:words:)`: the event's `detail` |
| to have it do something | `element.call("flash")`, a method of its own |

The element's half, in `Page/traffic-light.js`, knows nothing of StateUI:

```javascript
class TrafficLight extends HTMLElement {
  static observedAttributes = ["signal"];

  constructor() {
    super();
    const shadow = this.attachShadow({ mode: "open" });
    ["#e5484d", "#f5b546", "#46b45f"].forEach((lamp, index) => {
      const button = document.createElement("button");
      button.style.setProperty("--lamp", lamp);
      button.setAttribute("aria-label", ["Red", "Amber", "Green"][index]);
      button.addEventListener("click", () => this.dispatchEvent(new CustomEvent("lamptap", { detail: index })));
      shadow.append(button);
    });
    this.show();
  }

  attributeChangedCallback() { this.show(); }

  show() {
    const lit = Number(this.getAttribute("signal") ?? 0);
    this.shadowRoot.querySelectorAll("button").forEach((lamp, index) => lamp.setAttribute("aria-pressed", String(index === lit)));
  }
}

customElements.define("gallery-traffic-light", TrafficLight);
```

The whole file has its stylesheet too. The head calls
`TrafficLightElement.register()` before `WebHost.run()`. An element that draws
with WebGL is registered the same way: the Gallery's `Cube3D`, in
`Host/WebGLCube3DView.swift` and `Page/cube3d.js`.

### Properties taken together

A rating stays within the bar's stars, whichever of the two changed, so the
Gallery's rating bar takes both at once. It also reports the rating the user
taps:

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

A browser has no map of its own, so a [Map](../controls/Map.md) is the
application's: until the head registers one, the map's name is in red. The
Gallery registers Google's, and draws the markers, the map's children, itself:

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
        MapMarkerContract.role,
        events: MapMarkerContract.selected, MapMarkerContract.detailsClicked
    ) { control, markers in
        control.show(markers)
    }
}
```

Each child is a `ControlChild`: its values, and `reports` of its own to raise
its events. It is the same object for as long as the child lives, so keep what
you drew for it by it. The list comes again, in order, whenever a child comes,
goes, moves or changes.

- The key is yours and stays out of git: `Page/google-maps-key.js` says
  `StateUI.googleMapsKey = "your key";`. Without it Google marks the map for
  development only.
- Google keeps every map it makes for as long as the page lives. Make one, and
  give it to the next element when one leaves, as `Page/google-map.js` does.
- The Gallery draws its map only in a build with its trait `WebMap`
  ([a part only some builds have](README.md#a-part-only-some-builds-have)).

<a id="acts-and-events"></a>

### An act

A performer is handed what the act's contract declares and answers what it
declares, and may await. What only the page's JavaScript reaches, a script of
the head's `Page` folder does: it answers an act under its name on
`StateUI.acts`, and Swift calls it with `StateUIScripts.call`. Words cross both
ways:

```swift listing InteropActsSample.Web.swift
// Platforms/Web/Host/GalleryActs.swift
/// The gallery's own acts, as this host answers them: through the page's own scripts, Page/gallery-acts.js, which
/// reach the browser's console and battery.
///
/// `GalleryContract` declares each name with what it takes and answers - see
/// Sources/Samples/Interop/GalleryContract.swift - and this is the half that performs them. An act on a control
/// is its control's, registered beside it: `RatingBarElement.register()` performs `flash`. `GalleryContract.nobody` is
/// registered nowhere on purpose: the "Calling Web" sample calls it to show what a missing registration does.
enum GalleryActs {
    /// Registers every act this host performs. Said once, before the application runs.
    @MainActor
    static func register() {
        StateUIActs.add(GalleryContract.log) { line in
            _ = try await StateUIScripts.call("log", line)
        }
        StateUIActs.add(GalleryContract.batteryLevel) {
            battery(try await StateUIScripts.call("batteryLevel"))
        }
    }

    /// The battery as the page's scripts say it - its level from 0 to 1 and whether it charges, two words - 0 where
    /// they say nothing of it.
    static func battery(_ words: String) -> (Double, Bool) {
        let said = words.split(separator: " ")
        return (said.first.flatMap { Double($0) } ?? 0, said.count > 1 && said[1] == "true")
    }
}

// Platforms/Web/Host/RatingBarElement.swift
/// Dims the bar and brings it back: the element's own animation of its opacity.
func flash() {
    element.call("flash")
}

// An act on one bar: the place its handle sent is turned back into the control this host made.
StateUIActs.add(RatingBarContract.flash, on: RatingBarElement.self) { bar in
    bar.flash()
}
```

```javascript
// Page/gallery-acts.js
StateUI.acts.log = (line) => { console.log(line); return ""; };
```

A script that throws, or whose promise fails, fails the call with its reason.
The application calls the act as [Extending
StateUI](../interface/extending.md#host-extension-actions) shows.

### An event without a control

A script tells with `StateUI.tell(name, words)`, and Swift hears it with
`StateUIScripts.hear`, declares the event and raises it:

```swift listing InteropEventsSample.Web.swift
// Platforms/Web/Host/GalleryEventSources.swift
/// The gallery's own pushes, as this host raises them: the battery, as the browser tells the page's scripts.
enum GalleryEventSources {
    /// Declares what the host raises and wires its source. Said once, before the application runs.
    @MainActor
    static func start() {
        // What the host raises, declared where its source is wired: a handler listening for an event nothing
        // declared is told, once, that it will not hear it.
        StateUIEvents.declares(GalleryContract.batteryChanged)
        StateUIScripts.hear("battery") { words in
            let (level, charging) = GalleryActs.battery(words)
            guard level > 0 else { return }
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }
    }
}

// Platforms/Web/main.swift
GalleryEventSources.start()
WebHost.run()
```

```javascript
// Page/gallery-acts.js
navigator.getBattery?.().then((power) => {
  const tell = () => StateUI.tell("battery", `${power.level} ${power.charging}`);
  power.addEventListener("levelchange", tell);
  tell();
});
```

A browser that says nothing of its battery, as Safari does, tells nothing. The
application hears the event with `.onHostEvent`
([Host-extension events](../interface/extending.md#host-extension-events)).
