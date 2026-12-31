# Hosts

A host shows your application with one platform's own controls. The interface
is written once, in the application's `Sources`. What differs from one
platform to the next is what the machine needs, how the application is run and
packaged, and the few places where the platform behaves in its own way. Each
page here says that for one platform.

| Platform | Page | Built on | A second window |
| --- | --- | --- | --- |
| macOS | [AppKit](appkit.md) | macOS | yes |
| iOS, iPadOS | [UIKit](uikit.md) | macOS | on an iPad, not on an iPhone |
| Android | [Android Views](android.md) | macOS | no |
| Windows | [WinUI 3](winui.md) | Windows, or a [Mac's guest](every-host-from-a-mac.md) | yes |
| Linux | [GTK 4](gtk.md) | Linux, or a [Mac's guest](every-host-from-a-mac.md) | yes |
| a browser | [Web](web.md) | macOS or Linux | no |

| You want to | Read |
| --- | --- |
| run the application on one platform | that platform's page, from the top |
| build for Windows or Linux with a Mac alone | [Every host from one Mac](every-host-from-a-mac.md) |
| build on another computer of your network, or use a phone attached to it | [Working on another machine](another-machine.md) |
| do all of it from the editor | [StateUI for VS Code](../editors/VSCode/README.md) |
| show a native control StateUI does not have | [Extending StateUI](../interface/extending.md) for its Swift half, then [a control of your own](#a-control-an-act-and-an-event-of-your-own) and the platform's page |
| know whether a platform has a control, a property or an event | the [control dictionary](../controls/README.md), or [the platforms side by side](../platform-contract.md) |

## The commands, on every host

One tool does the work, with the same words everywhere. `<host>` is `appkit`,
`uikit`, `android`, `winui`, `gtk` or `web`.

**`--project` names the application's folder, and is left out inside it.** These
pages write `--project apps/Notes`, for an application of a [workspace](../editors/VSCode/README.md)
that holds several under `apps/`. In the folder [Getting
started](../getting-started.md) made, `stateui run --host <host>` is the whole
command. `apps/HelloWorld` and `apps/Gallery` are in the StateUI checkout.

| You want to | Write |
| --- | --- |
| see what the machine lacks | `stateui doctor --host <host>` |
| list the devices, simulators, browsers or guests | `stateui devices --host <host>` |
| run the application, its output in the terminal | `stateui run --project apps/Notes --host <host>` |
| run it on one device | add `--device "<name>"` |
| run the optimized build | add `--configuration release` |
| hold it for a debugger | add `--debugger`; [AppKit](appkit.md#debugging) needs none |
| build it and start nothing | `stateui build --project apps/Notes --host <host>` |
| build what you give to others | `stateui package --project apps/Notes --host <host>` |
| choose the host and the device once | `stateui settings --project apps/Notes --host <host> --device "<name>"` |

- **Ctrl+C ends a run**, and the application with it.
- **A build that fails publishes nothing**, so an older build never runs in
  its place.
- **A package** is laid in `artifacts/<application>/<platform>` of the
  application's workspace, made anew each time; `--output` names another
  folder. In VS Code, **StateUI: Package** does the same.
- **Two builds may run at once.** Each holds the folder it writes, and a
  second build of the same application for the same host waits for the first.
- **Every `STATEUI_` variable of the shell reaches the application**, on a
  device and in a browser too. `STATEUI_TALLY=1` and `STATEUI_INSPECT=1` say
  what each render costs ([Build
  diagnostics](../interface/composition-and-identity.md#build-diagnostics)).

## Where each thing goes

| What | Where |
| --- | --- |
| the interface, its state, its styles | `Sources/`, for every platform |
| a few lines only one platform needs | the same sources, under `#if APPKIT`, `#if UIKIT`, `#if ANDROID`, `#if WINUI`, `#if GTK` or `#if WEB` |
| the code that starts the application there | the head, `Platforms/<Host>` |
| a native control, an act or an event of your own | `Platforms/<Host>/Host`, beside the head's `main.swift` |
| what the platform asks to be told: a permission, a link's scheme | the platform's own file in `Platforms/<Host>` |
| the application's name, identifier, version and build | `stateui.json`, once for all |
| pictures | `Resources/Images` ([Image](../controls/Image.md#which-picture)) |
| the icon | `Resources/AppIcon` |

A head is a Swift package of its own. It builds the application with the
trait of its host, which is what turns `#if APPKIT` on, so no other build ever
compiles those lines. A file in the head's folder that is not its Swift - an
`Info.plist`, a `link-schemes`, a `Page` folder - is named in its target's
`exclude`:

```swift quote
path: ".", exclude: ["Package.swift", "OpenGL", "link-schemes"],
```

The icon is drawn from vector files, each platform's own shape:

| File in `Resources/AppIcon` | Drawn for | What it holds |
| --- | --- | --- |
| `appicon_macos.svg` | AppKit | a 1024-point canvas, the body a rounded square of 824 points, 100 in from each edge |
| `appicon_bkg.svg`, `appicon_mark.svg` | UIKit and Android | the ground over the whole square, and the mark in its middle |
| `appicon_gnome.svg` | GTK | the icon GNOME shows, on its own grid |

A WinUI program takes no icon from the application. A Web page names its own in
[its head](web.md#the-page).

### A part only some builds have

An application may declare a trait of its own beside the six hosts' - a
sample left out, a provider linked into one build alone. The head declares it
and hands it on, as the Gallery's Web head does:

```swift quote
traits: [Trait(name: "WebMap")],
dependencies: [
    .package(name: "GalleryUI", path: "../..", traits: ["Web", .trait(name: "WebMap", condition: .when(traits: ["WebMap"]))]),
```

A build turns it on by name: `stateui run --project apps/Gallery --host web
--trait WebMap`. `build` and `package` take it too.

## What you see when something is missing

| You see | It means |
| --- | --- |
| `AppKit: unsupported Notes.Gauge`, in red where the control belongs | the head registered no control for that element |
| ``the host realizes no `Notes.Gauge` `` in the log | the same, with the nearest names the host does have |
| ``the host raises no `Notes.synced`: the handler will not hear it.`` | the head never declared that event |
| a call throws `StateUIError.notPerformed` | the head registered no performer for that act, or the performer threw: the reason is in the error |
| `… wears no …: it was not registered.` | a registration names a member of a contract the element does not wear |

Each is said once per run ([Complaints](../interface/composition-and-identity.md#complaints)).

## A control, an act and an event of your own

Whether you need one at all, and its Swift half - the contract, the view, the
call - are in [Extending StateUI](../interface/extending.md). The native half
is registered in the head, before the host runs, and is spelled the same on
all six hosts:

| You write in the head | It says |
| --- | --- |
| `StateUIControls.add(Contract.self, create:) { … }` | which native control shows that element |
| `create: { reports in … }` | makes the control, once for each element, and connects what the user does |
| `reports.raise(Contract.event, value)` | the user did something: the view's `on…` handler runs |
| `reports.report(Contract.property, value, as: Contract.event)` | the user changed a value: it lands on the bound state, then the handler runs |
| `light.property(Contract.property) { control, value in … }` | puts one property on the control; `value` is nil once the view says it no longer |
| `bar.applies(Contract.a, Contract.b) { control, values in … }` | puts several properties at once, whichever changed (`ControlValues`) |
| `map.children(Child.self, properties:events:) { control, children in … }` | hands over children the control draws itself, each a `ControlChild` |
| `light.declares(Contract.event)` | the control raises this event |
| `StateUIActs.add(Contract.act) { … }` | performs an act of the application, and may await |
| `StateUIActs.add(Contract.act, on: MyControl.self) { control in … }` | performs an act on one control |
| `StateUIEvents.declares(Contract.event)` and `.raise(Contract.event, value)` | an event with no control: a battery, a push message |

The closure after `create:` is handed the host's registration -
`AppKitRegistration`, `UIKitRegistration`, `AndroidRegistration`,
`WinUIRegistration`, `GTKRegistration` or `WebRegistration` - which carries
`property`, `applies`, `children` and `declares`.

What holds on every host:

- **The contracts are `public`.** The head is another module and has to see
  them.
- **Types are checked by the compiler**: a property of the wrong type, or a
  performer whose arguments are not the act's, does not build.
- **Take properties that depend on each other with `applies`.** Several
  `property` closures run in no promised order.
- **A registered control is a leaf.** It shows no child but those of the one
  contract it names with `children`.
- **The host does the rest**: it places and sizes the control, and applies
  its margin, opacity, gestures and focus, as for its own.
- **A control with a loop of its own stops it** when the control leaves the
  window, and draws one more frame when a value changes while it is stopped.
- **Registrations run on the UI thread, before the host runs.** Registering
  twice keeps the later one. `StateUIEvents.raise` alone may be called from any
  thread.
- **An element only some platforms can show** is declared under their
  conditions, `#if APPKIT || UIKIT`, contract and view alike.

A test in a test window reads what the view describes, not the native control
([See that it works](../interface/extending.md#see-that-it-works)), so look at
the control, and use it, on the platform.
