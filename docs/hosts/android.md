# Android Views host

The Android host shows your application on phones and tablets with Android's
own views. The head that starts it is `Platforms/Android`, which `stateui new`
makes: a Swift library, and the small Gradle project that packs it into an
APK. An ordinary application writes no Java.

| You want to | Write |
| --- | --- |
| see what this Mac lacks | `stateui doctor --host android` |
| list the devices and emulators | `stateui devices --host android` |
| run the application | `stateui run --host android --device emulator-5554` |
| debug it | choose **Android** and a device in VS Code's status bar and press **F5** |
| build an APK for release | `stateui package --host android` |

Run the commands in your application folder, beside `stateui.json`.
From elsewhere, [specify the application with `--project`](README.md#the-commands-on-every-host).

## Requirements

The application runs on Android 9 (API 28) or newer. These instructions
cover development on macOS. [CI](../internals/development.md#continuous-integration)
also builds the x86_64 APK on Linux and tests it in an emulator.

- swift.org's Swift 6.4.2 toolchain, `swift-6.4.2-RELEASE`, beside Xcode: its
  own Swift is another build, which cannot read the SDK's modules. The tool
  finds the right one by itself;
- the Swift SDK for Android of the same release, installed with
  [`swift sdk install`](https://www.swift.org/documentation/articles/swift-sdk-for-android-getting-started.html);
- the Android SDK with platform 36 and its build tools, in `ANDROID_HOME` or
  `~/Library/Android/sdk`;
- the Android NDK r30 or newer; one that is elsewhere is named by
  `ANDROID_NDK_ROOT` or `ANDROID_NDK_HOME`;
- JDK 21, for Gradle, which the tool fetches itself;
- `resvg` 0.50.0, which draws the pictures and the icon: `brew install resvg`.

`stateui doctor --host android` says what of this the machine has.

## The head

Android loads the head as a library and calls its `JNI_OnLoad`. HelloWorld's
head, whole:

```swift quote
import HelloWorldUI
import StateUI
import StateUIAndroid

@_cdecl("JNI_OnLoad")
public func JNI_OnLoad(_ machine: UnsafeMutableRawPointer?, _ reserved: UnsafeMutableRawPointer?) -> Int32 {
    MainActor.assumeIsolated { HelloWorldApp.register() }
    return AndroidHost.load(machine)
}
```

Android calls it on the UI thread but cannot say so to the compiler, which is
what `MainActor.assumeIsolated` does. `load` hands the host the virtual
machine.

What the application adds to the host is registered in the same block, before
`load`. The Gallery's head registers its own [controls, acts and
events](#controls-acts-and-events-registered-in-swift):

```swift listing android.md.head
// Platforms/Android/Swift/GalleryAndroid.swift
import GalleryUI
import StateUI
import StateUIAndroid

// What Android calls as it loads this library, on the UI thread: the application is named to the host, this head
// says what it answers for the application - the controls it realizes, the acts it performs, the events it raises,
// each in Host/ beside this file - and the host registers the native methods its activity calls.
@_cdecl("JNI_OnLoad")
public func JNI_OnLoad(_ machine: UnsafeMutableRawPointer?, _ reserved: UnsafeMutableRawPointer?) -> Int32 {
    MainActor.assumeIsolated {
        GalleryApp.register()
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.register()
    }
    return AndroidHost.load(machine)
}
```

Three files are beside it:

| File | What it says |
| --- | --- |
| `AndroidManifest.xml` | the activity, `stateui.android.StateUIActivity`; the library it loads, `stateui.library`; the permissions |
| `build.gradle.kts` | the APK: its Android versions, its libraries, how a release is signed |
| `settings.gradle.kts` | where Gradle finds its plugins |

An SDK that asks for an activity of its own gets one: subclass
`StateUIActivity` in a folder `Java/` beside these files, call `super` where you
override, and name it in the manifest. The head's build compiles the folder as
soon as there is one.

## Running

From the root of the StateUI checkout, run HelloWorld on a device or emulator.
Use a name or serial from the device list. Here are two examples.

```bash
stateui run --project apps/HelloWorld --host android --device emulator-5554
stateui run --project apps/HelloWorld --host android --device Pixel_3a_API_34
```

The tool starts the selected emulator if needed. If you omit `--device`,
it uses the device saved in `stateui settings` or the only running device.
It builds for that device's processor, installs the APK, starts it and
shows the log until the application exits. You can also find the output
in logcat under the tag `StateUI`.

## Debugging

In VS Code, choose **Android** and a device, and press **F5**. The debugger
attaches once the application has started, so a breakpoint holds from then on;
what runs before it is not stopped. Only a debug build can be debugged.

Run the first command in your application's folder. In a second terminal,
use the swift.org toolchain's `lldb` with the connection details printed
by the first command. This example assumes the identifier `com.example.notes`.

```bash
stateui run --host android --device emulator-5554 --debugger
lldb -o "settings set plugin.jit-loader.gdb.enable off" \
     -o "platform select remote-android" \
     -o "platform connect unix-abstract-connect://emulator-5554/com.example.notes/stateui-debugger.sock" \
     -o "settings append target.exec-search-paths <the build's symbols/arm64-v8a>" \
     -o "process attach --pid <the process the run said>" \
     -o "process handle SIGSEGV SIGBUS --pass true --stop false --notify false"
```

- The run prints these lines with their values filled in.
- Attach to what that run installed: the symbols are its build's.
- Android's runtime raises SIGSEGV and SIGBUS on purpose; the last line lets
  it.
- End the session by detaching. A debugger that is only stopped leaves its
  breakpoints in the application, which ends at the next one.

## Packaging

```bash
stateui package --host android --device emulator-5554
```

For an application named Notes, this creates `artifacts/Notes/Android/Notes.apk`
for the selected device's processor. With no device selected or running,
the default is `arm64-v8a`. Before sharing the APK, check the following
requirements.

| For | What is left to do |
| --- | --- |
| anyone but you | the head's `build.gradle.kts` signs a release with the debug key: put your own in `signingConfigs` and name it in `release` |
| Google Play | the tool makes an APK, not the app bundle the store takes |
| devices of another processor | one APK holds one: package again with `--architecture x86_64` or `arm64` |

## What is Android's own

**Windows.** The application has one window, on a tablet too: `openWindow`
throws `WindowError.unsupported`.

**The bar and the menus.** A page's bar is Android's `Toolbar`. What does not
fit it, and a page's `.menuBar`, are behind its overflow. The system's Back
goes back in a stack and closes a sheet
([Navigation](../interface/navigation-and-presentation.md)).

**A permission** is asked for in the head's `AndroidManifest.xml`. A new
application's has two: `ACCESS_NETWORK_STATE`, by which the host says whether
there is a network, and `INTERNET`, for a `WebView` and [requests to a
server](../interface/asking-the-platform.md#requests-to-a-server). Neither asks
the user anything. Add the others:

| For | Add to the manifest |
| --- | --- |
| a plain `http:` address | `android:usesCleartextTraffic="true"` on `<application>` |
| your own map showing where the user is | `ACCESS_COARSE_LOCATION` and `ACCESS_FINE_LOCATION` |

Without `INTERNET` a web view stays empty and a request fails: an older
application's manifest wants the line
`<uses-permission android:name="android.permission.INTERNET" />`.

**A link of your own scheme**, `notes://note/7`, is an intent filter on the
activity, which has to be `singleTask` so that the link reaches the running
application:

```xml
<activity
    android:name="stateui.android.StateUIActivity"
    android:exported="true"
    android:launchMode="singleTask"
    android:configChanges="orientation|screenSize|smallestScreenSize|screenLayout|keyboardHidden|density">
    <meta-data android:name="stateui.library" android:value="NotesAndroid" />
    <intent-filter>
        <action android:name="android.intent.action.MAIN" />
        <category android:name="android.intent.category.LAUNCHER" />
    </intent-filter>
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="notes" />
    </intent-filter>
</activity>
```

The page hears it with
[`.onLinkOpened`](../interface/application-and-sessions.md#links-into-the-application).

**The icon** is drawn from `Resources/AppIcon`: `appicon_bkg.svg` behind,
`appicon_mark.svg` in front, for each launcher's own shape. **An SVG picture**
is drawn as a PNG, three sizes over, so ask for `logo.svg` as
`Image("logo.png")`.

**Swift for this host alone** goes under `#if ANDROID`.

## Controls, acts, and events registered in Swift

Write the element's contract and view first, with [Extending
StateUI](../interface/extending.md#an-element-of-your-own); the words used
below are explained [once for all hosts](README.md#a-control-an-act-and-an-event-of-your-own).
The Gallery's native halves are in `apps/Gallery/Platforms/Android/`: Swift in
`Swift/Host/`, Java in `Java/`.

### A control

On this host a control has two parts: a Java view of your own, in the head's
`Java/`, and a Swift object holding it, an `AndroidControl`:

```swift quote
@MainActor
public protocol AndroidControl: AnyObject {
    /// The Android view the control shows, which the control holds.
    var view: JavaObject { get }
}
```

The Swift part of the Gallery's traffic light, whole:

```swift listing InteropControlSample.Android.swift
// Platforms/Android/Swift/Host/TrafficLightView.swift
/// Three lamps in a dark housing, one lit: the gallery's own Java view, dev.stateui.gallery.TrafficLightView, which
/// knows nothing of StateUI. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
@MainActor
final class TrafficLightView: AndroidControl {
    let view: JavaObject

    /// A lamp was tapped; the argument is its index, top to bottom. The light does not switch itself: it reports,
    /// and whoever owns the state decides.
    var onLampTapped: ((Int) -> Void)?

    /// Which lamp is lit.
    var signal = TrafficSignal.stop {
        didSet { if signal != oldValue { Java.call(view.reference, Self.setSignal, .int(signal.rawValue)) } }
    }

    private let number: Int64

    private static let viewClass = Java.findClass("dev/stateui/gallery/TrafficLightView")
    private static let make = Java.method(viewClass, "<init>", "(Landroid/content/Context;J)V")
    private static let setSignal = Java.method(viewClass, "setSignal", "(I)V")

    init() {
        number = GalleryControls.reserve()
        view = Java.new(Self.viewClass, Self.make, .object(AndroidHost.context), .long(number))
        Java.call(view.reference, Self.setSignal, .int(signal.rawValue))
        GalleryControls.hold(self, as: number)
    }

    isolated deinit {
        GalleryControls.forget(number)
    }

    /// The view says lamp `index` was tapped.
    /// It reaches here through a native method of the gallery's, GalleryNatives.lampTapped, by this control's number.
    func tapped(_ index: Int) {
        onLampTapped?(index)
    }
}

extension TrafficLightView {
    /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
    /// reports, and `property` puts the described signal on it. Said once, as the library loads.
    @MainActor
    static func register() {
        StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
            let light = TrafficLightView()
            light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
            return light
        }) { light in
            light.property(TrafficLightContract.signal) { control, signal in
                control.signal = signal ?? .stop
            }
            light.declares(TrafficLightContract.lampTapped)
        }
    }
}
```

Its Java view takes the activity and the control's number, sizes itself in
`onMeasure`, which is what the host asks, and tells a tap by the number:

```java
final class TrafficLightView extends View {
    private final long control;

    TrafficLightView(Context context, long control) {
        super(context);
        this.control = control;
        setClickable(true);
    }

    void setSignal(int lamp) { … }

    @Override
    protected void onMeasure(int width, int height) { … }

    // In onTouchEvent, once a tap has landed on a lamp:
    //     GalleryNatives.lampTapped(control, lamp);
}
```

`GalleryNatives.lampTapped` is a `static native` method. Swift answers it under
its JNI name, which holds the Java package, the class and the method:

```swift quote
@_cdecl("Java_dev_stateui_gallery_GalleryNatives_lampTapped")
public func galleryLampTapped(_ env: UnsafeMutablePointer<JNIEnv?>?, _ owner: jclass?, _ control: jlong, _ lamp: jint) {
    MainActor.assumeIsolated { (GalleryControls.control(control) as? TrafficLightView)?.tapped(Int(lamp)) }
}
```

`GalleryControls` keeps each control by its number, weakly: `reserve`, `hold`,
`control` and `forget` are a dictionary of the head's own. The whole files are
`Java/dev/stateui/gallery/TrafficLightView.java` and
`Swift/Host/GalleryControls.swift`.

Swift reaches Java through `Java`, the host's own calls:

| You want | Write |
| --- | --- |
| a class, a method, a static method | `Java.findClass`, `Java.method`, `Java.staticMethod` |
| a new object, held as a `JavaObject` | `Java.new(viewClass, make, …)` |
| to call a method | `Java.call(view.reference, method, …)`, or `Java.callStatic` |
| its answer | give the result a type: `let width: Int32 = Java.call(…)`; an `Int32`, `Int64`, `Bool`, `Float`, `Double` or an object, each a `JavaResult` |
| text across | `Java.string` to Java, `Java.text` back |
| to let go of what a few calls made | write them inside `Java.frame { … }` |
| the activity | `AndroidHost.context` |
| a JNI call these do not cover | `Java.env` and `Java.jni`, on the main thread; its exceptions are yours to clear |

A view that draws with the GPU is registered the same way: the Gallery's
`Cube3D` is a `TextureView` drawn with OpenGL ES, which follows the display
only while it spins and is in a window.

### Properties taken together

A rating stays within the bar's stars, whichever of the two changed, so the
Gallery's rating bar takes both at once. It also reports the rating the user
taps:

```swift listing android.md.applies
// Platforms/Android/Swift/Host/RatingBarView.swift
StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
    let bar = RatingBarView()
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

Android has no map of its own that needs no key, so a
[Map](../controls/Map.md) is the application's: until the head registers one,
the map's name is in red. The Gallery registers Google's, and draws the
markers, the map's children, itself:

```swift listing android.md.children
// Platforms/Android/Swift/Host/GoogleMapView.swift
StateUIControls.add(MapContract.self, create: { reports in GoogleMapView(reports) }) { map in
    map.property(MapContract.region) { control, region in control.show(region) }
    map.property(MapContract.imagery) { control, imagery in control.show(imagery) }
    map.property(MapContract.showsTraffic) { control, on in control.showTraffic(on ?? false) }
    map.property(MapContract.showsUserLocation) { control, on in control.showUserLocation(on ?? false) }
    map.property(MapContract.isZoomEnabled) { control, on in control.allow(zooms: on ?? true) }
    map.property(MapContract.isScrollEnabled) { control, on in control.allow(scrolls: on ?? true) }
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

The key is yours and stays out of git: `google-maps-key.properties` beside
`build.gradle.kts` says `key=your key`, and the build hands it to the manifest.
Without it the map draws no tiles. The Swift, the Java and the build script are
in `apps/Gallery/Platforms/Android/`.

### An act

A performer is handed what the act's contract declares and answers what it
declares. It runs on the UI thread and may await. One on a control is handed
that control:

```swift listing android.md.acts
// Platforms/Android/Swift/Host/GalleryActs.swift
StateUIActs.add(GalleryContract.log) { line in
    Java.frame { Java.callStatic(Self.device, Self.log, .object(Java.string(line))) }
}

// Platforms/Android/Swift/Host/RatingBarView.swift
// An act on a control is its control's: the place its handle sent is turned back into the control
// this host made, and the performer is handed that control.
StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
    // The Java view fades itself, with its own animate().
    bar.flash()
}
```

The application calls both as [Extending
StateUI](../interface/extending.md#host-extension-actions) shows. What a
performer throws, the call throws, as `StateUIError.notPerformed` with the
reason.

### An event without a control

Declare the event as the library loads, and raise it as the platform reports.
Here the Gallery's activity hears the battery and calls `report`:

```swift listing android.md.event
// Platforms/Android/Swift/Host/GalleryEventSources.swift
/// Declares the event the activity's watcher raises. Said once, as the library loads.
@MainActor
static func register() {
    StateUIEvents.declares(GalleryContract.batteryChanged)
}

@MainActor private static var lastSaid: (level: Double, charging: Bool)?

/// The battery said its level and whether it charges: raised where it changed, and a device with no battery
/// says nothing.
@MainActor
static func report(level: Double, charging: Bool) {
    guard level > 0 else { return }
    guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

    lastSaid = (level, charging)
    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
}
```

A raise nobody listens to is nothing wrong, so wire the source always. The
application hears it with `.onHostEvent`
([Host-extension events](../interface/extending.md#host-extension-events)).
