# AppKit host

The AppKit host shows your application on macOS with the Mac's own controls.
The head that starts it is `Platforms/AppKit`, which `stateui new` makes.

| You want to | Write |
| --- | --- |
| see what this Mac lacks | `stateui doctor --host appkit` |
| run the application | `stateui run --host appkit` |
| debug it | choose **AppKit** in VS Code's status bar and press **F5** |
| build it to give to others | `stateui package --host appkit` |

Run the commands in your application folder, beside `stateui.json`.
From elsewhere, [specify the application with `--project`](README.md#the-commands-on-every-host).

## Requirements

- macOS 26.4 or newer, which is also the oldest system your application runs
  on;
- Xcode 27, with its Swift 6.4;
- `resvg` 0.50.0, which draws the icon: `brew install resvg`.

Nothing more is needed for a [Map](../controls/Map.md) or a
[WebView](../controls/WebView.md): they are the Mac's own MapKit and WebKit.
`stateui doctor --host appkit` says what of this the machine has.

## The head

A head is two statements. HelloWorld's, whole:

```swift quote
import HelloWorldUI
import StateUI
import StateUIAppKit

HelloWorldApp.register()
AppKitHost.run()
```

`register` names the application to the host; `run` starts it and never
returns. The pictures and the icon are found by themselves.
`AppKitHost.run(resourceDirectory:applicationIcon:)` names other places for
them.

What the application adds to the host goes between the two. The Gallery's
head registers its own [controls, acts and
events](#controls-acts-and-events-registered-in-swift):

```swift listing appkit.md.head
// Platforms/AppKit/main.swift
import GalleryUI
import StateUI
import StateUIAppKit

GalleryApp.register()

// What this host answers for the application, said before it runs: the
// controls it realizes, the acts it performs, and the pushes it reports. Each
// lives in Host/ beside this file.
GalleryControls.register()
GalleryActs.register()
GalleryEventSources.start()

AppKitHost.run()
```

## Running

From the root of the StateUI checkout, run HelloWorld on this Mac.

```bash
stateui run --project apps/HelloWorld --host appkit
```

The tool builds the head as an application bundle, `<Name>AppKit.app`, and
runs it from the terminal: what the application prints shows there. The
bundle is in the application's `.build/stateui/artifacts/`, with its
pictures, its icon and an `Info.plist`.

## Debugging

In VS Code, choose **AppKit** and press **F5**. A breakpoint in your code, in
StateUI or in the host holds from the first line.

In your application's folder, run `stateui build --host appkit`. Copy the
executable path printed after `Built` and pass it to `lldb` in quotes.
Set a breakpoint, then enter `run` at the LLDB prompt. LLDB starts the
program itself, so you can omit `--debugger` on this Mac.

## Packaging

```bash
stateui package --host appkit
```

For an application named Notes, this creates the release bundle
`artifacts/Notes/AppKit/NotesAppKit.app`. You can run it on this Mac.
Before sharing the bundle, check the following requirements.

| For | What is left to do |
| --- | --- |
| another person's Mac | the bundle is signed ad hoc, which macOS refuses in a downloaded application: sign it with your Developer ID (`codesign`) and have Apple notarize it (`xcrun notarytool`) |
| the Mac App Store | the tool gives no sandbox entitlements and makes no store package |
| a Mac of the other architecture | build it again with `--architecture x86_64` or `arm64` |

## What is the Mac's own

**Windows.** `openWindow` opens a window beside the others, and *File ▸ New
Window* one more of the group with no kind. The application goes on when its
last window closes, as a Mac's does; *File ▸ New Window* opens the next.

**The bar and the menus.** The page's title, its way back and its actions
are in the window's toolbar, tabs in a row beneath it. The menu bar has the
application's own menu, File, Edit and Window from the start, and a page's
[`.menuBar`](../interface/toolbars-and-menus.md) joins them.

**A link of your own scheme**, `notes://note/7`, is declared in the head's
`Platforms/AppKit/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.example.notes</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>notes</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
```

Add the file to the head's `exclude` ([Where each thing
goes](README.md#where-each-thing-goes)). The page hears the link with
[`.onLinkOpened`](../interface/application-and-sessions.md#links-into-the-application).

**A permission** is asked in words from the same file: a map that shows where
the user is needs `NSLocationUsageDescription`, and without it the position
is never drawn. The file's keys are laid over the bundle's own. The name, the
identifier, the version and the build are `stateui.json`'s alone, and a build
refuses them here.

**The icon** is `Resources/AppIcon/appicon_macos.svg`, drawn on macOS's grid:
a rounded square of 824 points on a canvas of 1024. Artwork drawn to the edge
is larger in the Dock than every icon beside it. Pictures are used as they
are, SVG included.

**Swift for this host alone** goes under `#if APPKIT`.

## Controls, acts, and events registered in Swift

Write the element's contract and view first, with [Extending
StateUI](../interface/extending.md#an-element-of-your-own); the words used
below are explained [once for all hosts](README.md#a-control-an-act-and-an-event-of-your-own).
The Gallery's native halves are in `apps/Gallery/Platforms/AppKit/Host/`.

### A control

On this host a control is an `NSView` of your own. The host sizes it by
what AppKit says fits it, so give it an `intrinsicContentSize` or constraints. The Gallery's traffic light, whole - the view, then
its registration:

```swift listing InteropControlSample.AppKit.swift
// Platforms/AppKit/Host/TrafficLightView.swift
/// Three lamps in a housing, one lit at a time - an ordinary `NSView` that
/// knows nothing of StateUI.
///
/// `register()`, at the end of this file, adds it for `TrafficLightContract`,
/// and that registration is the whole bridge. The Swift half is
/// Sources/Samples/Interop/TrafficLight.swift.
final class TrafficLightView: NSView {
    /// A lamp was tapped; the argument is its index, top to bottom.
    ///
    /// The control does not switch itself: it reports, and whoever owns the
    /// state decides.
    var onLampTapped: ((Int) -> Void)?

    /// Which lamp is lit, as the member number the Swift side sends: stop 0,
    /// caution 1, go 2. Anything else - the initial -1 included - lights
    /// nothing.
    var signal: Int32 = -1 {
        didSet { if signal != oldValue { repaint() } }
    }

    private static let lampColors = [
        NSColor(srgbRed: 0.898, green: 0.282, blue: 0.302, alpha: 1),
        NSColor(srgbRed: 0.961, green: 0.710, blue: 0.275, alpha: 1),
        NSColor(srgbRed: 0.275, green: 0.706, blue: 0.373, alpha: 1),
    ]

    private static let lampSide: CGFloat = 44
    private static let spacing: CGFloat = 10
    private static let padding: CGFloat = 12

    private var lamps: [NSView] = []

    override var isFlipped: Bool { true }

    /// The housing and its three lamps, wired once.
    init() {
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0.102, green: 0.090, blue: 0.145, alpha: 1).cgColor
        layer?.cornerRadius = 18

        for _ in 0..<3 {
            let lamp = NSView()
            lamp.wantsLayer = true
            lamp.layer?.cornerRadius = Self.lampSide / 2
            addSubview(lamp)
            lamps.append(lamp)
        }

        // ONE recognizer on the housing, the lamp read from the click's
        // position - nothing to keep in step with the layout.
        let click = NSClickGestureRecognizer(target: self, action: #selector(clicked(_:)))
        addGestureRecognizer(click)
        repaint()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("TrafficLightView is created in code")
    }

    /// As tall as its three lamps and their padding, and as wide as one.
    override var intrinsicContentSize: NSSize {
        NSSize(
            width: Self.padding * 2 + Self.lampSide,
            height: Self.padding * 2 + Self.lampSide * 3 + Self.spacing * 2)
    }

    override func layout() {
        super.layout()

        for (index, lamp) in lamps.enumerated() {
            lamp.frame = NSRect(
                x: (bounds.width - Self.lampSide) / 2,
                y: Self.padding + CGFloat(index) * (Self.lampSide + Self.spacing),
                width: Self.lampSide,
                height: Self.lampSide)
        }
    }

    /// Which lamp the click landed on, reported - the state decides what is
    /// lit next.
    @objc private func clicked(_ recognizer: NSClickGestureRecognizer) {
        let at = recognizer.location(in: self)

        for (index, lamp) in lamps.enumerated() where lamp.frame.contains(at) {
            onLampTapped?(index)
            return
        }
    }

    /// The lit lamp at full color, the others dimmed to embers.
    private func repaint() {
        for (index, lamp) in lamps.enumerated() {
            let color = Self.lampColors[index]
            lamp.layer?.backgroundColor = Int32(index) == signal
                ? color.cgColor
                : color.withAlphaComponent(0.18).cgColor
        }
    }
}

// MARK: - Registration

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

Give the closure's result its class - `{ reports -> TrafficLightView in` - so
that `property` hands you that view and not a plain `NSView`. The head calls
`TrafficLightView.register()` before `AppKitHost.run()`.

A view that draws with the GPU is registered the same way: the Gallery's
`Cube3D` is an `MTKView`, which pauses in `viewDidMoveToWindow` once no window
shows it.

### Properties taken together

A rating stays within the bar's stars, whichever of the two changed, so the
Gallery's rating bar takes both at once. It also reports the rating the user
taps:

```swift listing appkit.md.applies
// Platforms/AppKit/Host/RatingBarView.swift
StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
    let bar = RatingBarView()

    // A tapped star is the USER's change: it lands on the state the
    // value is carried in, and raises the event with it - so an
    // application hears it once, whether it holds the rating in a
    // state or in a handler.
    bar.onRatingChanged = { rating in
        reports.report(
            RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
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

`children` hands a control the children it draws itself, as a map draws its
markers. The Gallery registers a map this way on
[Android](android.md#children-a-control-draws) and on
[the Web](web.md#children-a-control-draws); on a Mac the map is MapKit's
already.

### An act

A performer is handed what the act's contract declares and answers what it
declares. It runs on the main thread and may await:

```swift listing appkit.md.acts
// Platforms/AppKit/Host/GalleryActs.swift
// A performer is handed the arguments its act declares and answers
// the values it declares.
StateUIActs.add(GalleryContract.log) { line in
    Logger(subsystem: "dev.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
}

StateUIActs.add(GalleryContract.batteryLevel) {
    battery()
}
```

An act on one control is handed that control's view:

```swift listing appkit.md.controlAct
// Platforms/AppKit/Host/RatingBarView.swift
// An act on one bar: the place its handle sent is turned back into the
// view this host made, and the performer is handed that view.
StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
    bar.flash()
}
```

The application calls both as [Extending
StateUI](../interface/extending.md#host-extension-actions) shows. What a
performer throws, the call throws, as `StateUIError.notPerformed` with the
reason.

### An event without a control

Declare the event where its source is wired, and raise it as the platform
reports:

```swift listing InteropEventsSample.AppKit.swift
// Platforms/AppKit/Host/GalleryEventSources.swift
/// The gallery's own pushes: what this host reports without being asked.
///
/// `GalleryContract` declares each event with what it carries, and every
/// `HostEvents.on` subscription hears it. A raise nobody hears is an ordinary
/// answer, so the sources are wired unconditionally.
///
/// THE SPLIT IS THE PLATFORM'S: a desktop with no battery reports nothing at
/// all, and the sample's own words say so. What is watched here is the power
/// source, which macOS reports through a run-loop source of its own.
@MainActor
enum GalleryEventSources {
    /// What was last said, so an unchanged reading raises nothing - a power
    /// source notifies on far more than a level change.
    private static var lastSaid: (level: Double, charging: Bool)?

    /// Declares what the gallery raises and starts watching. Said once,
    /// before the application runs.
    static func start() {
        // Declared where the source is wired: a handler listening for an
        // event nothing declared is told, once, that it will not hear it.
        StateUIEvents.declares(GalleryContract.batteryChanged)

        // Named in full: a C function pointer carries no context at all, and
        // an unqualified call to a static method captures the type implicitly.
        // The source stands on the main run loop, so the call comes on the
        // main thread.
        let notify: IOPowerSourceCallbackType = { _ in
            MainActor.assumeIsolated { GalleryEventSources.report() }
        }

        guard let source = IOPSNotificationCreateRunLoopSource(notify, nil)?.takeRetainedValue()
        else { return }

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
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
}

// Platforms/AppKit/main.swift
// What this host answers for the application, said before it runs: the
// controls it realizes, the acts it performs, and the pushes it reports. Each
// lives in Host/ beside this file.
GalleryControls.register()
GalleryActs.register()
GalleryEventSources.start()
```

A raise nobody listens to is nothing wrong, so wire the source always. The
application hears it with `.onHostEvent`
([Host-extension events](../interface/extending.md#host-extension-events)).
