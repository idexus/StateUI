# UIKit host

The UIKit host shows your application on an iPhone and an iPad with iOS's own
controls. The head that starts it is `Platforms/UIKit`, which `stateui new`
makes.

| You want to | Write |
| --- | --- |
| see what this Mac lacks | `stateui doctor --host uikit` |
| list the iPhones, iPads and simulators | `stateui devices --host uikit` |
| run the application | `stateui run --host uikit --device "iPhone 18 Pro"` |
| debug it | choose **UIKit** and a device in VS Code's status bar and press **F5** |
| build it for a device | `stateui package --host uikit --device "My iPhone"` |

Run the commands in your application folder, beside `stateui.json`.
From elsewhere, [specify the application with `--project`](README.md#the-commands-on-every-host).

## Requirements

- a Mac on macOS 26.4 or newer with Xcode 27;
- an iOS 26.4 or newer simulator (Xcode's Settings, Components), or an iPhone
  or iPad on iOS 26.4 or newer, which is also the oldest your application runs
  on;
- `resvg` 0.50.0, which draws the pictures and the icon: `brew install resvg`.

An iPhone or iPad needs three things more:

- **Developer Mode** turned on, in its Settings, Privacy & Security;
- to be **paired with the Mac**, over USB or Wi-Fi;
- a **development certificate and a profile** that covers it. Sign in to
  Xcode with your Apple Account and run any application on the device once:
  Xcode makes both, and the tool finds them.

`stateui doctor --host uikit` says what of this the machine has.

## The head

A head is two statements. HelloWorld's, whole:

```swift quote
import HelloWorldUI
import StateUI
import StateUIUIKit

HelloWorldApp.register()
UIKitHost.run()
```

`register` names the application to the host; `run` starts it and never
returns.

What the application adds to the host goes between the two. The Gallery's
head registers its own [controls, acts and
events](#controls-acts-and-events-registered-in-swift):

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

An SDK that asks for an application delegate of its own, as a push or an
analytics one does, gets one: subclass `UIKitApplicationDelegate`, call `super`
in what you override, and start with `UIKitHost.run(delegate: AppDelegate.self)`.

## Running

From the root of the StateUI checkout, run HelloWorld on a simulator or a device.
Use the name of a simulator or device from your list.

```bash
stateui run --project apps/HelloWorld --host uikit --device "iPhone 18 Pro"
stateui run --project apps/HelloWorld --host uikit --device "My iPhone"
```

Without `--device`, the tool uses the device saved in `stateui settings`.
If you haven't chosen one, it uses a running simulator or boots an iPhone
simulator. It installs the application, starts it and shows its output
until it exits.

## Debugging

In VS Code, choose **UIKit** and a device, and press **F5**. A breakpoint
holds from the first line, on a simulator and on a device; ending the session
ends the application.

From your application's folder, start the application with `--debugger`.
It waits for LLDB to attach. In a second terminal, use the device ID
and process ID shown for this run. On a simulator, attach directly to
the process on your Mac.

```bash
stateui run --host uikit --device "My iPhone" --debugger
lldb -o "device select <the device's identifier>" -o "device process attach --pid <the process said>"
```

Only a debug build can be held for a debugger.

## Packaging

```bash
stateui package --host uikit --device "My iPhone"
```

For an application named Notes, this creates the release bundle
`artifacts/Notes/UIKit/NotesUIKit.app`. Choose a physical device for a
device build or a simulator for a simulator build. Before sharing the
bundle, check the following requirements.

| For | What is left to do |
| --- | --- |
| the App Store or TestFlight | the bundle is signed for development; the tool makes no archive, no `.ipa` and no distribution signature |
| a device your profile does not cover | add the device to your team, and package again |

## What is iOS's own

**Windows.** On an iPad each window is in a window scene of its own:
`openWindow` opens one beside the others, and the user moves between them and
closes them. On an iPhone the application has one window, and `openWindow`
throws `WindowError.unsupported`. Ask before you offer it:
[Opening and closing](../interface/application-and-sessions.md#opening-and-closing).

**The bar and the menus.** Each page has a navigation bar of its own, and
tabs are in iOS's tab bar. A sheet goes away when the user pulls it down. A
page's `.menuBar` appears in the iPad's system menu bar. On iPhone, open
More in the top bar to find those menus after the toolbar actions.

**A link of your own scheme**, `notes://note/7`, is declared in the head's
`Platforms/UIKit/Info.plist`, and **a permission** is asked in words from the
same file:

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
    <key>NSLocalNetworkUsageDescription</key>
    <string>Notes reaches its server on this network.</string>
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>The map shows where you are.</string>
</dict>
</plist>
```

Without the words for a permission iOS grants nothing: a map never draws where
the user is. Add the file to the head's `exclude`:

```swift quote
path: ".", exclude: ["Package.swift", "Info.plist"],
```

The file's keys are laid over the bundle's own. The name, the identifier, the
version and the build are `stateui.json`'s alone, and a build refuses them
here. The page hears the link with
[`.onLinkOpened`](../interface/application-and-sessions.md#links-into-the-application).

**The icon** is drawn from `Resources/AppIcon`: `appicon_bkg.svg` over the
whole square, `appicon_mark.svg` in its middle. iOS rounds it. **An SVG
picture** is drawn as a PNG, three sizes over, so ask for `logo.svg` as
`Image("logo.png")`.

**Swift for this host alone** goes under `#if UIKIT`.

## Controls, acts, and events registered in Swift

Write the element's contract and view first, with [Extending
StateUI](../interface/extending.md#an-element-of-your-own); the words used
below are explained [once for all hosts](README.md#a-control-an-act-and-an-event-of-your-own).
The Gallery's native halves are in `apps/Gallery/Platforms/UIKit/Host/`.

### A control

On this host a control is a `UIView` of your own. The host asks its size with
`sizeThatFits(_:)`, so answer there: a view that says nothing there has no
size and is never seen.
The Gallery's traffic light - the view, then its registration:

```swift listing InteropControlSample.UIKit.swift
// Platforms/UIKit/Host/TrafficLightView.swift
/// Three lamps in a housing, one lit at a time - an ordinary `UIView` that
/// knows nothing of StateUI.
///
/// `register()`, at the end of this file, adds it for `TrafficLightContract`,
/// and that registration is the whole bridge. The Swift half is
/// Sources/Samples/Interop/TrafficLight.swift.
final class TrafficLightView: UIView {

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

    /// The housing and its three lamps, wired once.
    init() {
        super.init(frame: .zero)

        backgroundColor = UIColor(red: 0.102, green: 0.090, blue: 0.145, alpha: 1)
        layer.cornerRadius = 18

        for _ in 0..<3 {
            let lamp = UIView()
            lamp.layer.cornerRadius = Self.lampSide / 2
            lamp.isUserInteractionEnabled = false
            addSubview(lamp)
            lamps.append(lamp)
        }

        // One recognizer on the housing, the lamp read from where the tap lands.
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
        repaint()
    }

    /// As tall as its three lamps and their padding, and as wide as one.
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        CGSize(
            width: Self.padding * 2 + Self.lampSide,
            height: Self.padding * 2 + Self.lampSide * 3 + Self.spacing * 2)
    }

    /// The lit lamp at full color, the others dimmed to embers.
    private func repaint() {
        for (index, lamp) in lamps.enumerated() {
            let color = Self.lampColors[index]
            lamp.backgroundColor = Int32(index) == signal ? color : color.withAlphaComponent(0.18)
        }
    }

}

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

The listing leaves out the light's colors, its `layoutSubviews` and the method
the tap calls; the whole file is
`apps/Gallery/Platforms/UIKit/Host/TrafficLightView.swift`. The head calls
`TrafficLightView.register()` before `UIKitHost.run()`.

A view that draws with the GPU is registered the same way: the Gallery's
`Cube3D` is an `MTKView`, which pauses in `didMoveToWindow` once no window
shows it.

### Properties taken together

A rating stays within the bar's stars, whichever of the two changed, so the
Gallery's rating bar takes both at once. It also reports the rating the user
taps:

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

`children` hands a control the children it draws itself, as a map draws its
markers. The Gallery registers a map this way on
[Android](android.md#children-a-control-draws) and on
[the Web](web.md#children-a-control-draws); on iOS the map is MapKit's already.

### An act

A performer is handed what the act's contract declares and answers what it
declares. It runs on the main thread and may await. One on a control is handed
that control's view:

```swift listing uikit.md.acts
// Platforms/UIKit/Host/GalleryActs.swift
StateUIActs.add(GalleryContract.log) { line in
    Logger(subsystem: "dev.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
}

StateUIActs.add(GalleryContract.batteryLevel) {
    battery()
}

// Platforms/UIKit/Host/RatingBarView.swift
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
reports - here the battery:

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

A raise nobody listens to is nothing wrong, so wire the source always. The
application hears it with `.onHostEvent`
([Host-extension events](../interface/extending.md#host-extension-events)).
