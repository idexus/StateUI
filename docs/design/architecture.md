# Architecture

StateUI is a Swift core that describes native interfaces, and hosts that show
the description with each platform's own toolkit. This page draws the whole:
the packages, what crosses between them, and where each part of the work runs.
[The runtime](host/runtime.md) draws a host's inside.

## The packages

```text
  apps/<App>                              the application's Swift package;
                                          each head beneath it a package of its own
    Sources/                              views, @State, handlers, engines
    Platforms/AppKit                      the AppKit head: an executable
    Platforms/UIKit                       the UIKit head: an application bundle
    Platforms/Android                     the Android head: Gradle and a Swift library
    Platforms/WinUI                       the WinUI head: an executable
    Platforms/GTK                         the GTK head: an executable
    Platforms/Web                         the Web head: a WebAssembly module and its page
        |
        |  depends on
        v
  StateUI  (lib/StateUI/Core; `Date` alone of Foundation; every platform)
    Sources/Views, Types, Contracts       what an application writes with
    Sources/Core                          state, keys, diffing, cycles, the typed boundary
        |
        |  @_spi(Host)
        v
  StateUIHost  (lib/StateUI/StateUI.Host)
    Sources                               the host layer every host stands on
        |
        |  typed HostRender / HostPatch
        v
  StateUI.AppKit (lib/StateUI/StateUI.AppKit)    StateUI.UIKit (lib/StateUI/StateUI.UIKit)
    Swift over AppKit                            Swift over UIKit
        |                                             |
        v                                             v
    AppKit views                                  UIKit views

  StateUI.Android (lib/StateUI/StateUI.Android)  StateUI.WinUI (lib/StateUI/StateUI.WinUI)
    Swift, Java beneath it through JNI           Swift, C++/WinRT beneath it behind a C ABI
        |                                             |
        v                                             v
    Android views                                 WinUI 3 elements

  StateUI.GTK (lib/StateUI/StateUI.GTK)          StateUI.Web (lib/StateUI/StateUI.Web)
    Swift over GTK 4's and libadwaita's C API    Swift in WebAssembly, JavaScript beneath it
        |                                             |
        v                                             v
    GTK widgets                                   DOM elements

  lib/Backends/<Element>.<Host>           a backend: one element on one host, its engine a
                                          library the platform does not ship - WebView.GTK,
                                          WebView.WinUI - registered by the application's head
  lib/StateUI/StateUI.Conformance         the conformance families every host's tests run
  lib/StateUI.Head                        StateUIHead: what every head is built with - the
                                          host its trait names, brought into its graph
  editors/VSCode                          the editor extension: new application,
                                          build, run and debug for every head
```

Every host is Swift. On a native platform it links the one dynamic StateUI
library, so a process holds one copy of StateUI's types; a Web build links the
application, StateUI and its host into one WebAssembly module, as WebAssembly
links no library dynamically. Code in the platform's own language - Java
through JNI, C++/WinRT behind a C ABI, JavaScript in the page - relays calls
beneath the host and holds no StateUI logic.

## One change, end to end

```text
  the user taps a button              the user drags a slider
        |                                   |
        v                                   v
  handler on MainActor                report through CoreLink
  writes @State                       lands on the state, no rebuild
        |                                   |
        +-----------------+-----------------+
                          |
          a body read it  |  a control is bound to it
          (path 1)        |  (path 2)
                          v
  render: rebuild the bodies that read it, diff by key -> HostPatch
  cycle:  engines and conversions -> the bound states' changes
                          |
                          v
  host: PatchIntake applies the patch; StateChannels carry the bound values;
        Animator animates both; one walk of the tree sets native properties
                          |
                          v
                   native views on screen
```

The core owns state, keys, diffing, the timing laws and the engines. The host
owns native objects, their lifetime, input, layout integration and the display
frame, and never computes again what the core decides.

## A moving value has three owners

```text
  Core           State.Storage     the destination, the law it travels under,
                                   what refuses a value, what derives from it
  StateUIHost    StateChannels     a bound state's value on this frame, its
                 Animator          speed and its runs; a described property's
                 DescribedMotions  and a child's place on the way
                 TravelingLayouts
  a host         NativeElement     the toolkit's property set to the frame's
                                   result
```

A state's value is the destination ([channels](core/channels.md)): nothing in
the core animates a bound state toward it, and what the core knows of where it
stands is what the host layer reported on its last frame. The host layer owns
that standing value, its speed and the runs carrying it
([motion in the runtime](host/motion.md)), with one clock and one animator, so
a hand-wound clock reproduces every frame and every host draws the same one. A
host only applies.

The trap is a second owner of where a value stands. A control keeping its own
copy of an animated value, or a native animation left to run beside the
channel, drifts from the channel within a frame, and two controls tied to one
state then stand in two places.

What always holds for a moving value ([the handbook's
list](../concepts/architecture.md#what-always-holds)) is kept where its rule
lives, each by tests of its own:

```text
  one value              State.Storage holds the destination; a frame's report
                         moves the image's standing lanes, never the value
                         (AnimatedStateTests, StateTests)
  one sample             StateChannels: one channel a state, one animator;
                         CarriedImage.sample is the host's last report, whole
                         (StateChannelsTests, ChannelLifetimeTests)
  nothing starts         a binding's getters make no image; a channel is counted
  by being named         by consumers and settled once a walk
                         (ChannelLifetimeTests, ConversionGraphTests)
  destinations in        ConversionGraph settles by the sources' target
                         revisions; a conversion's arithmetic is refused a
                         state it was not handed (ConversionGraphTests,
                         ConversionCycleTests)
  watching changes       PresentationWatch is a reader set of its own; a
  nothing                reading is booked on the frame's time
                         (PresentationEngineTests, StateTests). A frame read
                         writes no transition, lane or arrangement: the host
                         layer makes both rectangles of the host's one report
                         (MotionTests, TwoRectanglesTests)
  one way onto a         A place has one animation (AnimationTarget.placed):
  place                  a body's spring is that animation, and an element
                         running a layout program moves its children by its
                         own presentation alone - a custom layout's view is
                         no body a second time inside its holder
                         (TravelingLayoutsTests, ProgramBodiesTests,
                         MountedTreeTests)
  one result             MotionRun ends once; a channel's generation and a
                         run's number keep an old one from a new
                         (MotionRunTests, EngineMotionTests)
  one clock              DisplayCycle's frame time is the board's; reduced
                         motion lands above every animator
                         (DisplayCycleTests, TestClockTests, WoundSequenceTests)
```

Two movements are worked out by the application's own code. A state an
`engine(animating:)` is mounted for is animated by that engine of the
application, which writes each frame's value and speed, and the host wears
them as they come ([channels](core/channels.md#who-animates-it)). A placement
layout's places are its arithmetic's, which the host layer asks in its own
frame, where the parameters' channel shows them
([custom layout](views/layout.md#the-run),
[asked in the host's frame](host/layout.md#asked-in-the-hosts-frame)); how
its views come onto the places it answers is the host layer's
([bodies](host/layout.md#bodies)).

## Threads

```text
  UI thread                            MainActor: handlers, renders, the host's work
    runs jobs the core queues          main queue on Apple; UIThreadExecutor elsewhere,
                                       drained by the host (CoreLink.runJobs())
  cooperative pool                     an application's own async work, off MainActor
  WebAssembly                          one thread and no pool: every task runs on
                                       UIThreadExecutor, drained in the turn each
                                       call from the page ends with
```

A handler's `await` resumes on `MainActor`, whatever it awaited. The core uses
no platform timer or run loop, and the main queue only for the one drain it
posts where something turns that queue: time comes from the host's frame
clock, and work reaches the UI thread through the host's turn: after each pass
of the main run loop on Apple, as each call from the page ends on the Web,
posted elsewhere - by the thread that made the work, the UI thread's own or
another queueing a job.

## The public surface

What an application can name of the library is recorded:
`lib/StateUI/exports/api/` holds every public declaration of the
`StateUI` module, a line each - its kind, its path and its declaration as the
compiler prints it - and every conformance of its types, sorted, read from the symbol graph the toolchain extracts
from the module the core's tests just built. The compiler's API digest supplies
public accessor access and synthesized projections that the symbol graph omits.
The graph remains the public surface's filter, so private and SPI projections
stay out. `APISurfaceTests` compares the
module with the record, so a change to the public API stands in its commit's
diff as lines added and taken away, and passes only once
`stateui repo api record` has written it. `@_spi(Host)` declarations are the
hosts' and stay out; documentation changes nothing there.

Compiled fixtures prove that changing a setter's access, a projection or actor
isolation changes the record. Public-client checks also prove the boundary:
reported facts can be read, while application-owned settings lend writable
bindings. Both use the compiler and module under test, with no handwritten
projection inventory in the exporter.

The symbol graph uses `-skip-synthesized-members`. Each declaration appears
once on its owner. A protocol extension can lend a method to dozens of controls,
but the record gives its overloads on the protocol and the conformances on
each type. A method declared by the concrete type still appears on that type.
The fixtures check that both overloads survive and a conformer adds no copies.
The compiler digest supplies property wrapper projections independently.

`RecordedMethods` joins a control's declared methods with those of the protocols
it adopts for the tests that compare placed items and controls. These tests
check the receivers required by conditional extensions. A style, for example,
can take a fixed text color without offering the binding overload restricted
to visual elements. The record leaves out implicit `Copyable` and `Escapable`
conformances. For types extended from other modules it records only the StateUI
protocols they adopt.

The record is the same on every system. The extractor is the one of the
toolchain that built the module - beside `swift` on PATH, else Xcode's, whose
`swift` on PATH is a shim. It reads the standard library from the SDK -
Xcode's on macOS, the one `SDKROOT` names on Windows.

## Two surfaces

The record stands in two files, one per surface. `StateUI.txt` is what an
application writes: its views and their modifiers, its states, sessions and
values. `StateUI.extending.txt` is what an author adding to StateUI writes - an
element of the application's own, a value a state carries, the application's
own acts and events: a contract and its members, a node and what is written
on it by member (`setValue`, `onEvent`, `onHostEvent`, `modified`, `node`), the
values a host is handed, a value's conversions and wire codes (`rawValue`,
`list(from:)`), its coding witnesses for Swift's encoders and decoders,
what a kept value is handed to the store as, what a contract
declares of its element (`nodeType`, `layer`, `tiers`, `members`),
`application.call` and `HostEvents` - so the application's file names no
`MemberValue` and no existential but the key paths the language asks for. A
protocol a control and its style wear - a control's
`…Properties`, a tier's `…Element` - stands there as a declaration and as each
conformance to it, while its members, the modifiers, are the application's.
`APISurfaceTests` keeps the two lists, `extendingTypes` and `extendingMembers`,
and every line goes to exactly one file. A type of the application's file is
one an application meets: one it writes itself - a protocol it adopts, an
object it makes, an editable value it constructs in a compiled interface
handbook example, a view, a scene, an error it catches, a namespace it calls, a
contract - or one another of its declarations names, as a sample key names the
corner radius it reads. A value only a contract's member, a host or the store
takes - a keyboard shortcut, a web view's source - is the extending file's. A
member's line says the constraints of the extension declaring it, beyond what
its type requires of itself: who it stands on is part of the surface. Both are frozen alike at 1.0: an
application's own control is an extension of the protocol every library
control wears, so the plumbing stays on the views and the second file names
it. The handbook's [Extending StateUI](../interface/extending.md) teaches it.
Every public type of either file is named on a handbook page - README and
`docs/`, the design notes left out, the control dictionary in -
which `APISurfaceTests` holds: what 1.0 freezes is what the handbook
promised.

## A host's modules

What an application writes for a host is recorded too, a file a module beside
StateUI's two: each facade (`StateUIAppKit.txt`, `StateUIUIKit.txt`,
`StateUIAndroid.txt`, `StateUIWinUI.txt`, `StateUIGTK.txt`, `StateUIWeb.txt`),
each backend (`StateUIWebViewGTK.txt`, `StateUIWebViewWinUI.txt`) and the
testing module (`StateUITesting.txt`). The core's `APISurfaceTests` stays the
one reading of a surface: a host's suite in the stateui tool, after its build,
runs its `testTheModuleAHostsScriptNamesIsItsRecord`, naming the module, the folder its build left the
modules in, and - for a build for another platform - the triple, the SDK and
what finds the module's C modules (their maps, pkg-config's flags). The record
is written under `STATEUI_UPDATE_EXPORTS=1` and held otherwise, as the marks
are. The script reads it where the module was built: the simulator's, an
Android device's and the WebAssembly build's tests run where no toolchain is,
so the test cannot read its own module. The core's own run names no module and
the test stands skipped, saying so. The handbook names every public type of
every record, the hosts' included.

## Where to read next

- [Glossary](glossary.md): StateUI's words and the common term for each.
- [The runtime](host/runtime.md): a host's elements, one frame, one turn and a
  user's change, drawn.
- [Motion in the runtime](host/motion.md), [the hand over a
  value](host/interaction.md) and [patches in the runtime](host/patches.md):
  the reasons behind the host layer's elements.
