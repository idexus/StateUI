# StateUI core

The core is the `StateUI` library, in `lib/StateUI/Core/Sources`: one
library, the same on every platform, which every application and every host
links - dynamically on a native platform, so a process holds one copy of
StateUI's types, and into one WebAssembly module on the Web. It imports no
Foundation and no platform framework, depends on no package and exports no C
function. It owns the UI tree, state, identity and diffing, the state side of
the display cycle, the timing laws of motion, acts, scenes and sessions, and
the element contracts every node type is declared by. It has two faces: the
public API an application writes with, and the typed boundary a host reads
through - `HostBoundary` and the values beside it, behind `@_spi(Host)`.
Between that boundary and every toolkit stands the [host layer](host-layer.md),
and the [host contract](host-contract.md) specifies the typed patch the
boundary hands over.

## The rule

The core decides once what is StateUI's to decide, and nothing after it
decides again; one concept has one owner, one spelling and one source:

- **One direction.** An application depends on the core, the host layer
  depends on it through `@_spi(Host)`, a host reaches it only through that
  boundary, and the core depends on nothing. A relay in a platform's own
  language never calls the core; it is handed pointers, never ownership.
  ([The packages](../design/architecture.md#the-packages))
- **One declaration of state.** `@State` is the only one. Read in a body, a
  write rebuilds that body (reactive path 1); handed on as `$x`, the host
  carries it with no rebuild (reactive path 2). Its channel is part of it.
  ([Architecture](../concepts/architecture.md), [state](../design/core/state.md))
- **One contract per node type.** Every node type, tier and member exists
  through one contract, and everything writes and hears through its members;
  the public API has no road by token. ([Contracts](../design/core/contracts.md))
- **The core alone keys and diffs.** An element is the same element by its
  `.id()`, then its builder path, then its position, and only the patch tells
  a host what changed. ([Keys](../design/core/identity-and-diffing.md#keys))
- **The patch is deterministic.** The same session gives the same patch and
  exports on every run: node types, properties and events are keys - a name
  and its number, the same in every process - ordered by name, whatever a
  dictionary or a set yields is sorted, and the core numbers the scenes.
  ([Tokens](../design/core/contracts.md#tokens))
- **The UI thread is `MainActor`.** The core has no thread, run loop or timer
  of its own; everything happens inside a call the host makes on its UI
  thread, and handlers run on `@MainActor`. Nothing uses `Timer`, `RunLoop` or
  `DispatchQueue.main` but `UIThread.swift`'s one drain, and the core hands a
  host no job: it only rings the doorbell, and the host runs the jobs.
  ([MainActor on every platform](../design/core/concurrency.md#mainactor-on-every-platform))
- **One process, one renderer.** `Renderer.shared` holds the one tree of every
  scene and window, with one generation, one board and one act queue.
  ([One process, one host](host-contract.md#one-process-one-host))

```text
lib/StateUI/Core/Sources/
  Views/         what an application writes
    Structure/ Navigation/ Menus/   the application, its pages, their furniture
    Tiers/ Mixins/ Bindings/        tier protocols, modifiers, carried twins
    Composition/                    composed views, builders, ForEach
    Controls/ Text/ Layouts/        the library's views
    Shapes/ Collections/
    Styles/ Inspector/              styles and control states, the inspector
  Types/         the values an application passes, and how each crosses
    Geometry/ Layout/ Color/ Drawing/ Text/ Time/ Keyboard/ Localization/
    Motion/ Gestures/ Environment/ Sessions/ Controls/ Collections/ Files/
    Network/
  Contracts/     the library's contracts, and LibraryContracts
    Elements/    one contract per node type, in its view's topic folder
    Tiers/ Mixins/                  members several elements share
  Core/          the machinery
    State/ Carried/ Channel/        @State and posting, carried values, channels, laws
    Cycle/ Render/ Diff/            the board, the renderer, the differ
    Acts/ Runs/ Scenes/             acts and handles, a handler's runs, the open scenes
    Contract/ Realization/          what a contract is, what a host realizes
    Threads/ Diagnostics/           the UI thread and its doorbell, the inspection
    Boundary/                       HostBoundary and the values a host reads
```

The parts meet along the two reactive paths, and everything a host reads
leaves through one boundary:

```text
  Views/  Types/  Contracts/      views as nodes written through their
        |                         contracts, values that cross, members
        v
  Core/State ---------------------+     a write asks for a render or a cycle
        | read in a body          | handed on as $x
        v                         v
  Core/Render -> Core/Diff        Core/Carried, Core/Channel -> Core/Cycle
  reactive path 1: HostRender     reactive path 2: HostCycleResult
        |                         |
        +------------+------------+
                     v
  Core/Boundary  <-- Core/Acts, Scenes, Realization, Threads, Diagnostics
        |  @_spi(Host)
        v
  the host layer's CoreLink
```

The design notes give each part's reasons - [views](../design/views/README.md),
[values](../design/types/README.md),
[element contracts](../design/contracts/README.md) and
[the core](../design/core/README.md), whose
[state write from start to finish](../design/core/README.md#a-state-write-from-start-to-finish)
follows one change through - and the [glossary](../design/glossary.md) maps
StateUI's words to the common ones.

## Who reaches what

Each part below says who reaches it:

- *Application* - the public API, what an application's module spells, each
  declaration with its `///`.
- *Host* - `@_spi(Host) public`, what the host layer and a host read after
  `@_spi(Host) import StateUI`. An application never sees it.
- *Internal* - nobody outside the module; the core's tests reach it through
  `@testable import`.

## Views

`Views/` holds what an application writes. Each view is a value that
describes itself as a `Node`, read afresh on every render, and the differ
turns the nodes into the patch.
([What a view is](../design/views/README.md#what-a-view-is))

- **`Application`** and **`Scene`** (`Structure/`) are the application's
  structure, each a `body` built by `ApplicationBuilder` - its
  `Scenes` - or `SceneBuilder`;
  `WindowGroup`, `Window`, `Windows`, `WindowKind` and
  `WindowError` are a scene's windows, and `Node.page` and `Node.window`,
  internal, the page a view stands on and the window around it.
  `Application.register()` names the application
  to the host from each of its heads.
  *Application.* ([Pages and windows](../design/views/pages.md);
  [applications and sessions](../interface/application-and-sessions.md))
- **`NavigationStack`**, **`TabView`** and **`SidebarView`** (`Navigation/`)
  are arrangements: views standing where a page stands, which key the pages
  they hold, whose stack, selected tab and sidebar are state; `.sheet`
  presents a page while a state says so. `Menu`,
  `MenuItem` - what a `Button` in a menu is - and `ToolbarButton`
  (`Menus/`) are a menu's entries and a page's actions, collected without
  keys. *Application.*
  ([An arrangement is a view](../design/views/pages.md#an-arrangement-is-a-view),
  [menus](../design/views/builders.md#menus-collect-without-keys);
  [navigation and presentation](../interface/navigation-and-presentation.md))
- **The tier protocols** (`Tiers/`) - `PropertyContainer`,
  `ModifiableElement`, `ElementView` (a view that is an element, with no
  `body`), and `VisualElement`, `View`, `LayoutElement`, `StackElement`, `Shape` and
  `TextInput`, each with the `…Properties` half a style wears - and **the
  mixin tiers** (`Mixins/`), `TextualElement`, `FontElement`, `TintElement` and
  their kin, offer the modifiers; a protocol's modifiers write the members of
  the tier contract of its name. *Application.*
  ([Two halves](../design/views/tiers.md#two-halves),
  [modifiers](../design/views/modifiers.md))
- **The binding twins**, the `Binding` form of a value modifier - most have
  one; a few, `Text.isSelectable` among them, take a value alone - stand
  beside their value forms; `Bindings/` holds the driven words of a text, the
  feeds the platform reports into a state, the described two-way form, and
  `setValue(_:on:as:)`, which carries an application's own property.
  *Application.* ([Bindings](../design/views/bindings.md);
  [described and carried values](../interface/controls-and-input.md#described-and-carried-values))
- **`View`**, **`ModifiedContent`**, **`AnyView`**, **`ViewBuilder`** and
  **`ForEach`** (`Composition/`) compose: a composed view is a placeholder
  the differ builds or carries whole, a builder records the path of every
  statement, and `ForEach` keys each view by its item. *Application.*
  ([Composition](../design/views/composition.md), [builders](../design/views/builders.md);
  [composition and identity](../interface/composition-and-identity.md))
- **The library's views** - `Controls/` (`Button`, `Slider`, `Picker`, `Map`,
  `WebView` and the rest), `Text/` (`Text`, `TextSpan`, `TextField`,
  `TextEditor`, `SearchField`), `Layouts/` (`Stack`, `Grid`,
  `ZStack`, `ScrollView`), `Shapes/` (`Rectangle`, `Path`, `Canvas` and
  their kin) and `Collections/` (`ItemsView` and its `ItemsSection`s) -
  are each a node written through its contract, most with a `…Properties`
  protocol of its own; `ZStack`, `Ellipse`, `TextSpan`, `ItemsView`
  and `MapMarker` have none - `Stack` has `StackProperties` for spacing and wrapping. *Application.*
  ([Controls](../design/views/controls.md);
  [controls and input](../interface/controls-and-input.md), [layout](../interface/layout.md))
- **The composed layouts** - `GeometryReader` and `Layout` (`Layouts/`),
  `CarouselView` and `PositionDots` (`Collections/`) - are StateUI's
  composition over measurement, placement and scrolling, which no host builds
  again. *Application.*
  ([Measured layouts](../design/views/measured-layouts.md);
  [StateUI-authored layouts](../interface/layout.md#stateui-authored-layouts))
- **`Style`**, **`StyleSheet`**, **`StyleTarget`** and **`ControlState`**
  (`Styles/`) are resolved before the patch: a node reaches the host already
  styled. *Application*; the merge (`styled`, `DeclaredState`) is internal.
  ([Styles](../design/views/styles.md); [styles and drawing](../interface/styles-and-drawing.md))
- **`DebugInspector`** (`Inspector/`) shows what each render costs and
  builds, inside the application, as a tree whose own views are muted; a
  window opens it with `window.toggleDebugInspector()`. *Application*; its
  views and model are internal. ([Inspector](../design/views/inspector.md);
  [build diagnostics](../interface/composition-and-identity.md#build-diagnostics))

## Types

`Types/` holds the values an application passes, and the providers and
sessions whose properties are `@State`. A value that crosses is
`HostRepresentable` - how it becomes a `MemberValue` and comes back - or a
`CarriedValue`, how it lies on a carried state's image, so no host parses or
guesses anything. A closed vocabulary crosses as a number StateUI owns, an
author's open vocabulary as a `Name`, and absence as `.nothing`.
*Application*; a host is handed them as values.
([From a value to a host](../design/types/README.md#from-a-value-to-a-host),
[the kinds of MemberValue](../design/types/README.md#the-kinds-of-membervalue))

| Folder | What it holds | Reasons |
| --- | --- | --- |
| `Geometry/` | `Point`, `Rect`, `Insets`, `CornerRadius`, `ViewTransform` | [runs of numbers](../design/types/values.md#runs-of-numbers), [transforms](../design/types/transforms.md) |
| `Layout/` | `HorizontalAlignment`, `VerticalAlignment`, `Area`, `GridLength`, `LayoutDirection`, `SafeAreaEdges`, `Placement` | [placement](../design/types/placement.md), [custom layout](../design/views/layout.md) |
| `Color/` | `Color`, `GradientStop`, `Brush`, `Material`, `Blur`, `Glass` | [color and theme](../design/types/color-and-theme.md), [brushes](../design/types/brushes.md); [styles and drawing](../interface/styles-and-drawing.md) |
| `Drawing/` | `ImageSource`, `BoxShape`, `ContentMode`, the strokes, `Draw`, `DrawCommand`, `DrawingBuilder` | [drawing on a canvas](../design/types/drawing.md) |
| `Text/` | `Name`, `FontAttributes`, `LineBreak`, `TextAlignment`, `TextCase`, `TextDecorations`, `InputPurpose`, `SubmitLabel`, `AccessibilityHeadingLevel` | [text and names](../design/types/values.md#text-and-names), [closed vocabularies](../design/types/vocabularies.md) |
| `Time/` | `CalendarDate`, `ClockTime`, `WallClock`, `Weekday` | [dates and time](../design/types/dates-and-time.md) |
| `Motion/` | `MotionLaw`, `Easing`, `MotionValues`, `MotionLanes`; a view's `MotionPlan`, internal | [motion](../design/types/motion.md); [motion and channels](../concepts/motion-and-channels.md) |
| `Gestures/` | `GesturePhase`, `PanUpdate`, `PinchUpdate`, `RotationUpdate`, `ScreenDirection`, `ScreenDirections` | [gestures](../design/types/gestures.md) |
| `Environment/` | what the host knows - `Device` (`DeviceInfo`, `DeviceDisplay`, `Battery`, `Connectivity`), `UserLocale`, `ApplicationInfo` - their vocabularies and `Theme`; `StandardEnvironment`, internal | [the standard environment](../design/types/environment.md); [environment](../concepts/environment.md) |
| `Sessions/` | `ApplicationSession`, `SceneSession`, `WindowSession`, their phases | [sessions](../design/types/sessions.md); [applications and sessions](../interface/application-and-sessions.md) |
| `Controls/` | the vocabularies one control takes: `Orientations`, `ToolbarPosition`, `SidebarViewPane`, `MapMarkerMeaning` and their kin | [closed vocabularies](../design/types/vocabularies.md) |
| `Collections/` | what an `ItemsView` takes: `ItemsEntries`, `ItemsLayout`, `ScrollAlignment`, `SelectionMode` | [items](../design/views/items.md), [closed vocabularies](../design/types/vocabularies.md) |
| `Files/` | `ChosenFile`, `FileType`: the files the dialogs open and save | [files](../design/core/acts.md#files) |
| `Network/` | `HTTPRequest`, `HTTPMethod`, `HTTPResponse`: a request the platform's networking sends, and its answer | [requests](../design/core/acts.md#requests) |

## Contracts

`Contracts/` holds the library's declarations; what a contract is stands in
[`Core/Contract/`](#contract).

- **The element contracts** (`Contracts/Elements/`, in the topic folders of
  their views: `Controls`, `Text`, `Layouts`, `Shapes`, `Collections`,
  `Structure`, `Slots`, `Navigation`, `Menus`) are one enum per node type:
  its node type, its layer, the tiers it wears and each member with its
  value's type. An application writes and hears through them, as in
  `setValue(TextContract.maximumLines, 3)`, and a host registers them.
  *Application* and *host.*
  ([One declaration per node type](../design/contracts/README.md#one-declaration-per-node-type),
  [structure elements](../design/contracts/structure.md))
- **The tier contracts** (`Contracts/Tiers/`) and **the mixin tiers**
  (`Contracts/Mixins/`) declare once the members several elements share, each
  naming the same set as the Swift tier protocol of its name in `Views/` - but
  `PageElementContract`, which has no protocol: a view's page modifiers write
  it (`View+PageValues.swift`). *Application* and *host.*
  ([Tiers](../design/contracts/tiers.md),
  [layers](../design/contracts/layers.md))
- **`LibraryContracts`** lists every contract the library declares, the tiers
  first; the differ reads its member facts by name from it, and the guards and
  the dictionary read it whole. *Host.*
  ([The contracts of the library](../design/contracts/README.md#the-contracts-of-the-library))

The [control dictionary](../controls/README.md) and the tables of the
[platform contract](../platform-contract.md) are rendered from these
declarations and each host's verdicts ([marks](../design/contracts/dictionary.md#marks)).

## Core

`Core/` holds the machinery: one folder a topic, one element to a file - a
small type its element works with may share it, as `RunOwner` does
`GateRuns.swift` and `FoundHandler` `GatedHandler.swift` - a type's extensions named
`Type+Responsibility.swift`, in the folder of the topic they serve, usually
the type's own ([where things live](../design/core/README.md#where-things-live)).

### State

- **`State`** is the one declaration of mutable state: a box made again with
  its view on every render, which adopts its predecessor's storage
  (`State.Storage`, internal), the one object that means this state across
  renders. A class declares its properties with it too.
  *Application.* ([Storage and box](../design/core/state.md#storage-and-box);
  [state and reactivity](../concepts/state-and-reactivity.md))
- **`Binding`** is a state borrowed as `$x` - no second value, no second
  owner - and a part of one through dynamic member lookup. *Application.*
  ([Bindings](../design/core/state.md#bindings))
- **`Binding.post`** writes a state from any thread: what is posted waits in
  the state's mailroom (`Mailroom`, internal) for one job on `MainActor`,
  which writes it. *Application.* ([Posting](../design/core/state.md#posting))
- **`Environment`** reads what the library offers by its name
  (`EnvironmentValues`) - the standard providers and the three sessions,
  there with nothing provided - and the nearest provided object by its type.
  *Application.* ([The environment](../design/core/state.md#the-environment);
  [environment](../concepts/environment.md))
- **`PersistentKey`**, **`PersistentValue`** and **`PersistentKind`** are kept
  state, each key read through the host's reader as its first state is made
  (`PersistentStore`, internal). *Application.* ([Kept state](../design/core/state.md#kept-state);
  [persistent state](../concepts/state-and-reactivity.md#persistent-state))
- An `@Observable` model held in a `@State` lends its properties as bindings,
  each heard while something shows it. ([An observable model](../design/core/state.md#an-observable-model))

### Carried values

- **`CarriedValue`**, **`LaneValue`**, **`ChannelValue`** and **`StateChoice`** say
  how a value rides a state and lies on its image, what a host reads its lanes
  as, which values a channel carries lane by lane, and how a closed
  vocabulary rides as its member's number.
  *Application* conforms its own values.
  ([Carried state](../design/core/state.md#carried-state),
  [two images side by side](../design/core/state.md#two-images-side-by-side))
- **`CarriedImage`** is a carried state's value as the bytes both sides
  rewrite, in three copies: the image, the published copy and a pending
  write. *Internal.*
  ([Three copies of a value](../design/core/cycle.md#three-copies-of-a-value))
- **`CarriedForm`**, **`AttachmentDirection`**, **`AttachmentDoor`** and **`LaneKind`** are a
  value as the image holds it, the way it crosses at an attachment, the door
  it goes through and what its lanes are read as; a host reads them as
  `CarriedForm`, `AttachmentDirection`, `AttachmentDoor` and `LaneKind`. The
  mode and the door are the host's (`@_spi(Host)`): an application's own
  control names both at once by a **`StatePassage`**. `StateAttachment` and
  `ImageBytes` are internal.
  ([A state the host carries](../design/types/README.md#a-state-the-host-carries))

### Channels

- **`MotionChannel`** is `$x.motionChannel`, the channel a state is shown on
  while something shows it: `move(to:_:)` and `stop()`. **`MotionSample`** is
  where the host shows the value on one frame - its place, the destination it
  is taken to, its speed and the frame's time - as `engine(sampling:)` is
  handed it, with `reach(_:)`. Inside the core the channel's lanes are
  `ChannelLanes` on the state's channel image, which nothing public reaches.
  *Application.* ([The channel lanes](../design/core/channels.md#the-channel-lanes),
  [the sample](../design/core/channels.md#the-sample);
  [a state and its channel](../concepts/motion-and-channels.md#a-state-and-its-channel))
- **`MotionRun`** is what `move(to:)` answers, and **`MotionResult`** the one
  way it ended - reached (`MotionArrival`, at once for a
  `MotionImmediateReason`), superseded, stopped, detached, or not started for
  a `MotionRefusal`. *Application.* `HostMotionResult` is the host's word
  for it. *Host.*
  ([A movement's result](../design/core/channels.md#a-movements-result);
  [a movement and its result](../concepts/motion-and-channels.md#a-movement-and-its-result))
- **Conversions and readings** - `convert`, `.multi` (`ConversionSources`) and
  `.samples(_:into:_:)` by a view's key at the pace its `Cadence` gives. A conversion is a
  node of the graph of destinations the board settles (`Conversion`,
  `ConversionGraph`, internal), and a write into its result carries a
  **`WriteOrigin`** (*Host*); a reading (`ReadingBooking`, internal) is no engine,
  but held by the element that asked for it.
  *Application.*
  ([Conversions](../design/core/channels.md#conversions),
  [the graph of destinations](../design/core/channels.md#the-graph-of-destinations),
  [readings](../design/core/channels.md#readings))
- **`MotionLawArithmetic`** and **`MotionLawInstant`** evaluate the three timing
  laws - eased, spring and glide - from the time since an animation began; the host layer's animator alone
  samples one. *Host.* `ChannelLanes` and `LawLanes`, how a channel and its
  law lie on the image, are internal.
  ([Motion laws](../design/core/channels.md#motion-laws),
  [the law on the image](../design/core/channels.md#the-law-on-the-image))

### The cycle

- **`CycleBoard`** is one clock's images, engines and cycle: latch the
  pending writes, run the engines with a reason, publish what moved.
  *Internal*; the host runs it through `HostBoundary.cycle`.
  ([The board](../design/core/cycle.md#the-board),
  [where a write lands](../design/core/cycle.md#where-a-write-lands))
- **`.engine(following:)`**, **`.engine(tracking:)`**,
  **`.engine(sampling:)`**, **`.engine(animating:)`** with **`EngineMotion`**, **`EngineCycle`**
  and **`EngineAnswer`** make an engine: application frame code that
  runs while it has a reason - armed by a render, stirred by a write to a
  state it follows or a frame of a state it samples, awake after `.again`.
  Its own write never wakes it.
  *Application.* ([What wakes an engine](../design/core/cycle.md#what-wakes-an-engine);
  [custom engines](../concepts/state-and-reactivity.md#custom-engines))
- **`Ticker`** is a repeating timer on `Task.sleep`, sleeping to a deadline.
  *Application.* ([The ticker](../design/core/cycle.md#the-ticker);
  [work on each tick](../interface/concurrency.md#work-on-each-tick))

### The render

- **`Renderer`** is the one renderer, `Renderer.shared`: it holds the
  application, the states written since the last render and their live
  readers, the generation, the act queue and the completions, and takes one
  of three roads - the clean walk, a build, or the complete tree. It is host
  SPI (`@_spi(Host)`): an application reaches `setApplication` through
  `Application.register()` and tells every change by writing a state; a host reaches
  the rest through `HostBoundary`.
  ([Three roads](../design/core/render.md#three-roads),
  [generations and baseline](../design/core/render.md#generations-and-baseline))
- **`ReadScope`** and **`BuildScope`** record what a build reads and which
  view is being described; `debugInfo()`, public, explains a build in the
  author's names. *Internal.* ([Invalidation](../design/core/invalidation.md))
- **The dispatch** (`Renderer+Dispatch.swift`) starts each of an event's
  handlers through its gate: its payload read at once, then `Task.immediate`
  on `MainActor`, unless the gate holds it back. The handlers a render
  finds run in settle passes, and what they write joins the same message.
  *Internal.* ([Starting a handler](../design/core/render.md#starting-a-handler),
  [handlers in the message](../design/core/render.md#handlers-in-the-message))

### Diffing and identity

- **`Node`**, **`Element`**, **`MemberValue`** and **`ElementID`** are one
  element as written this render, anything that describes itself as one, a
  value in the tree and at the boundary, and an element's key. *Application*;
  a host reads `MemberValue` and `ElementID` in every patch.
  ([Keys](../design/core/identity-and-diffing.md#keys),
  [how a value crosses](../design/types/values.md))
- **`Differ`** and **`RenderedNode`** walk the tree a render built against the
  tree the host holds and pack only the differences into a `HostPatch`: keys,
  adopted state, carried views, handler ids, driven states, transitions and
  layout motion. *Internal.*
  ([Identity and diffing](../design/core/identity-and-diffing.md))
- **`StateBox`**, **`Input`** and **`stateParts`** (`StateBox.swift`, `Input.swift`, `StateWalk.swift`) are what
  the differ reads of a composed view: its state boxes, its environment slots
  and the inputs it compares to carry the view. *Internal.*
  ([Carrying a view](../design/core/identity-and-diffing.md#carrying-a-view))
- **`.onChanged`**, **`.onCreated`** and **`.onDestroying`** (`ModifiableElement+Changes.swift`,
  `ModifiableElement+Lifetime.swift`) are about the tree, not the platform: they run after the
  walk, and what they write is in the same message. *Application.*
  ([Created and destroying](../design/core/identity-and-diffing.md#created-and-destroying);
  [element lifetime](../interface/composition-and-identity.md#element-lifetime))
- **`ControlStateRules`**, **`ControlActivity`** and **`ControlStateListener`**
  decide once which control state a control is in, from what the user does to
  it. *Internal.*
  ([Which state a control is in](../design/views/styles.md#which-state-a-control-is-in))

### Acts

- **`ApplicationSession.call`**, **`tell`** and **`StateUIError`** call an act of
  the application's - one with no control behind it - awaited or not, and
  throw what a host could not do. *Application.*
  ([An act is a member](../design/core/acts.md#an-act-is-a-member);
  [host-extension actions](../interface/interaction-and-actions.md#host-extension-actions))
- **`Control`** is the handle of one control - kept in a state, pinned with
  `.control(_:)` - that an act is called through. *Application.*
  ([A handle on a control](../design/core/acts.md#a-handle-on-a-control);
  [a handle on a control](../interface/interaction-and-actions.md#a-handle-on-a-control))
- A window's questions, file dialogs and keyboard (`WindowSession`), the
  application's launches and announcements (`ApplicationSession`) and focus
  through a handle are the library's own acts. *Application.*
  ([A window's acts](../design/core/acts.md#a-windows-acts),
  [Dialogs](../design/core/acts.md#dialogs),
  [focus and the keyboard](../design/core/acts.md#focus-and-the-keyboard))
- **`ChosenFile`** and **`FileType`** (`Types/Files/`) are the files the
  dialogs open and save, read and launched. *Application.*
  ([Files](../design/core/acts.md#files),
  [launching](../design/core/acts.md#launching);
  [files and links](../interface/interaction-and-actions.md#files-and-links))
- **`HostEvents`** and **`HostEventSubscription`** hear the events of the
  application's tier that a host raises. *Application.*
  ([Host events](../design/core/acts.md#host-events);
  [host-extension events](../interface/interaction-and-actions.md#host-extension-events))
- **`HostActCall`** and **`Reply`** are an act queued under its completion id and
  the answer it gets; a host takes each call as it is queued.
  ([The act queue](../design/core/acts.md#the-act-queue),
  [completion ids](../design/core/acts.md#completion-ids))

### Runs

- **`GatePolicy`** and **`Gate`** are what a handler that awaits passes
  through - what an event that comes while a run is under way does: a
  handler's own policy, or a gate kept in a state and shared by every handler
  and task written with it; **`Task(gate:)`** starts work from code through a
  shared gate. *Application.* **`HandlerGate`**, which of the two a handler
  keeps, is internal.
  ([A gate](../design/core/runs.md#a-gate),
  [work started from code](../design/core/runs.md#work-started-from-code))
- **`GateRuns`**, **`RunOwner`**, **`ElementRuns`** and **`EventHandlers`**
  are the runs under way through one gate, who started a run, the runs of
  what an element's walk finds, and what one event of one element runs;
  **`HandlerRun`** is one run, which a later event, its task's cancellation or
  its element leaving supersedes. *Internal.*
  ([The runs of a handler](../design/core/runs.md#the-runs-of-a-handler),
  [a superseded run](../design/core/runs.md#a-superseded-run))

### Contract

- **`Contract`**, **`ElementContract`** and **`ApplicationTier`** are a named
  set of members, a node type's contract, and a contract of acts and events
  with no control behind them, which belong to the application -
  `ApplicationContract` is one, and no element lists one among its tiers.
  *Application* declares
  its own; `Contract.worn` is the host's.
  ([Tiers](../design/core/contracts.md#tiers))
- **`ElementProperty`**, **`ElementEvent`** and **`ElementAct`** are the three
  kinds of `ContractMember` an application declares, each carrying its
  value's types. *Application*; each member's `token` is the host's.
  ([Members are written with their contract](../design/core/contracts.md#members-are-written-with-their-contract))
- **`SampleKeys`** names the properties of a view of one type that are
  read as the host shows them; each key answers a **`SampleKey`**, made of a
  member with its value's type, and `samples(_:)` takes one.
  **`ParameterizedLayout`** names a layout's parameters for the key
  `\.parameters`. A movement is commanded through a binding's
  **`MotionChannel`**, never through a key. *Application*.
  ([A reading of what a view shows](../design/core/channels.md#a-reading-of-what-a-view-shows),
  [a binding's channel](../design/core/channels.md#a-bindings-channel))
- **`ElementProgram`** is the fourth kind, the library's own: code the host
  runs for an element, handed over typed and never a value.
  `LayoutContract.layout` is one, its definition a
  **`LayoutProgram`** a `Layout` makes from its arithmetic;
  `HostLayoutProgram` is what the host is handed. *Internal* to declare;
  `HostLayoutProgram` is the host's.
  ([A program](../design/core/contracts.md#a-program),
  [a layout's program](../design/core/layout-program.md))
- **`ElementLayer`** says who realizes an element or a member. *Application.*
  ([Layers](../design/contracts/layers.md))
- **`HostRepresentable`** is a member's value and how it crosses and comes
  back; **`MemberValues`** encodes a member's positional values and refuses a
  payload of another shape whole. *Application*; `MemberValues` is the host's.
  ([Values that cross](../design/core/contracts.md#values-that-cross))
- **`MemberFacts`** is what a member says of itself - whether it travels, is
  cleared, which group it moves with - read by name. *Internal.*
  ([Member facts](../design/core/contracts.md#member-facts))
- **`NodeType`**, **`PropertyKey`**, **`EventKey`** and **`ActKey`** are tokens, each a key
  (`InternedName`): a name and its number, equal and hashed by the number and
  ordered by the name; `KeyNumbers` stops a second name of one number.
  `NodeType` is public, since a contract spells its node type as one; the
  three keys are the host's SPI, as are the library's entries (`Tokens.swift`),
  made from its members.
  ([Tokens](../design/core/contracts.md#tokens),
  [a key is a number](../design/core/contracts.md#a-key-is-a-number))

### Realization

- **`Registry`**, **`Registration`** and **`ElementValues`** are a host's
  realization of each element contract, member by member: how its view is
  made, which members the view takes, which events it raises - generic over
  the platform's view type. *Host.* **`ControlReports`**, what a registered
  control reports through, is the extension API an application's own control
  writes with.
  ([Realizations](../design/core/contracts.md#realizations))
- **`HostRealization`** and **`HostDeclaration`** are what a host realizes,
  handed over before the first render, and what it declares, read off its
  runtime with each owner named against the contracts. *Host.*
  `HostRealizations`, what the core was told, is internal.
  ([Declarations](../design/core/contracts.md#declarations))
- **`HostRegister`**, **`HostRecord`** and **`HostVerdict`** are a host's
  register - its records by hand and its runtime's export - which decides
  whether a conformance case runs and what its verdict says. *Host.*
  ([Marks](../design/contracts/dictionary.md#marks))

### Scenes

- **`Scenes`** is what an application's body declares: its scenes, each with
  its windows. *Application*, as the body's type; read by the core.
  ([A scene stands once](../design/core/scenes.md#a-scene-stands-once))
- **`OpenScenes`**, **`OpenScene`** and **`SceneElement`** keep the scenes
  standing as state the root reads, numbered by the core, each at most once
  and with its windows and their sessions. *Internal*; an application opens a
  window through its `ApplicationSession`, and a host hands one over through
  `HostBoundary.connectWindow`.
  ([The scene tree](../design/core/scenes.md#the-scene-tree),
  [opening windows](../design/core/scenes.md#opening-windows),
  [what the platform hands over](../design/core/scenes.md#what-the-platform-hands-over))
- **`SceneKey`** names a value a scene keeps for the platform to restore
  (`@State(sceneKey:)`). *Application.*
  ([Scene keys](../design/core/scenes.md#scene-keys);
  [state kept with a scene](../concepts/state-and-reactivity.md#state-kept-with-a-scene))
- **`JSONText`** writes a `Codable` value as text and reads it back, by hand:
  a list in its order, an object's members sorted by key, so equal values are
  one text. *Internal.*
  ([What the platform keeps](../design/core/scenes.md#what-the-platform-keeps))

### Threads

- **`UIThreadExecutor`** (`UIThread.swift`) is `MainActor`'s executor where
  no run loop of the platform's turns its main queue, and the doorbell: a job queued, or
  work the UI thread made, posts a turn the host's way; `stateUIRunJobs` drains
  it on the calling thread, bounded.
  *Internal*; a host claims the UI thread through `HostBoundary.claimUIThread`,
  drains it through `HostBoundary.runJobs` and says how a turn is posted
  through `HostBoundary.postTurns`.
  ([The doorbell](../design/core/concurrency.md#the-doorbell),
  [draining jobs](../design/core/concurrency.md#draining-jobs))
- **`Timetable`** keeps the jobs the UI thread holds for later where no thread
  can sleep - a sleep on WebAssembly - in the order they come due.
  *Internal.* ([WebAssembly](../design/core/concurrency.md#webassembly))

### Diagnostics

- **`Inspection`** is the record an inspector reads: a pass for each render,
  an entry for each composed view it reached, and the host's half matched by
  generation. *Internal.* ([The inspector](../design/core/diagnostics.md#the-inspector))
- **`complain`** says, once per process, that a value an application handed
  the library was not one it could use. *Internal*; `Complaints.route(to:)`
  sends what it says where the application chooses.
  ([Complaints](../design/core/diagnostics.md#complaints))
- **The tally** - renders, empty ones, refused writes, live elements, runs
  under way - is the renderer's, and a host reads it as `HostTally`.
  ([The tally](../design/core/diagnostics.md#the-tally))

## The boundary

`Core/Boundary/` is the core's face to a host: `HostBoundary`, an enum of
static calls, and the typed values it hands over and takes back, all behind
`@_spi(Host)` and never serialized. In a runtime the host layer's `CoreLink`
alone calls it, and the lane codecs are called where the values are held, in
the layer ([core link](../design/host/runtime.md#core-link)). The
[host contract](host-contract.md) says what each value means.

- **Render and patch.** `needsRender` and `render(baseline:)` answer a
  `HostRender` - its generation, whether it is complete, the root
  `HostPatch` - with `HostChildrenUpdate`, `HostDrivenUpdate`,
  `HostEventUpdate`, `HostDescribedMotion` and `HostLayoutMotion` inside and each
  value a `MemberValue`. ([Sparse patches](host-contract.md#sparse-patches),
  [generations and recovery](host-contract.md#generations-and-recovery))
- **The display cycle.** `cycle(now:reducesMotion:settling:)` advances the clock and
  answers a `HostCycleResult` of `HostStateChange`s in ascending state numbers;
  `cyclesPending` says whether anything waits for one.
  ([State cycles](host-contract.md#state-cycles))
- **Carried states and channels.** `value(for:)` reads the image a
  `HostStateAttachment` carries out; `report(_:through:origin:)` and
  `report(_:updating:through:at:origin:)` bring a value or a channel's sample
  back, saying who wrote; `complete(_:as:)` answers an awaited movement with
  its `HostMotionResult`. A hand on a value is the host layer's: `HandHolds`
  holds the state's lane on its channel while the hand moves it, and reports
  through the same channel path. The codecs `channelLanes(from:)`
  and `value(of:)` turn an image into a `HostChannelLanes` and back, so no host
  knows a lane.
  ([What the host reports](../design/core/cycle.md#what-the-host-reports))
- **Handlers and the application's events.** `dispatch(_:payload:)` runs the
  handlers an event names, each through its gate, and `raise(_:_:)` an event
  of the application's tier, typed by its member.
  ([Handler identity and lifetime](host-contract.md#handler-identity-and-lifetime))
- **Acts.** `takeActCalls()` hands over the `HostActCall`s in the order the
  application made them; `reply(_:with:)` answers one and `fail(_:reason:)`
  fails it, so no caller waits on an act nobody performs.
  ([Acts](../design/core/acts.md))
- **The UI thread.** `claimUIThread()` claims the calling thread as the UI
  thread, before anything starts a task; `runJobs()` drains `MainActor`'s
  queued jobs on the calling thread; `postTurns(with:)` takes the host's way
  to post a turn, which the core uses at most once until the turn's drain
  begins - for a job queued from any thread, or work the UI thread made;
  `wantsTurn` says whether a turn has anything to do, and on the Web
  `nextWake` when the page is to call again.
  ([The doorbell](../design/core/concurrency.md#the-doorbell))
- **What the host knows.** `setTheme`, `setAccentColor`,
  `setDeviceInfo`, `setDisplayInfo`, `setApplicationInfo`, `setBatteryInfo`,
  `setConnectivityInfo`, `setUserLocale` and `setApplicationPhase` each write
  one standard provider, only where a field differs; `languageDirection` reads
  back the way the user's language is written.
  ([How the host writes it](../design/types/environment.md#how-the-host-writes-it))
- **Windows and kept values.** `connectWindow(kind:value:restoring:)` hands
  the core a window the platform made - its first, a new one, or one it kept,
  with its scene's kept values - and answers the scene it opened in;
  `readsKept(_:)` gives the core the reader of the platform's store, which a
  kept key reads as its first state is made.
  ([Kept state](../design/core/state.md#kept-state))
- **Realization.** `setRealization(_:)` says what the host realizes, which
  `realizes(_:)` answers; the registrations stand in
  [`Core/Realization/`](#realization).
- **Drawing.** `HostPath` is a path's SVG text parsed once for every host -
  with `HostArclessCommand` for a toolkit with no arc - `HostDrawingTransform`
  and `HostMatrix` how a view is drawn over its place, and `MemberValue.argb` a
  color as one number for a relay.
  ([canvas and path](../design/views/controls.md#canvas-and-path))
- **Diagnostics.** `tally` is a `HostTally`; `inspecting`,
  `takeInspectionLog()` and `inspected(generation:scenes:apply:nodes:made:)`
  exchange the inspector's record.
  ([What a message costs](../design/host/patches.md#what-a-message-costs))

Beside the facade, a host reads the other `@_spi(Host)` parts named above:
the tokens and `Contract.worn`, `MemberValues`, `LibraryContracts`,
`MotionLawArithmetic` and the realization types. No object of the
application's crosses: a handler crosses as its id, a drawing as records, a
carried state as its number and image, and a themed value as the half in
force. Two objects carrying closures cross, typed and by reference in one
process: a layout's program (`HostLayoutProgram`), which the host asks where
the children stand and tells what it measured, and a press's effect
(`HostPressEffect`), which answers a press's offset
([values a host is handed](host-contract.md#values-a-host-is-handed)).

## Testing

Run the core suite in `lib/StateUI/Core/Tests` from the repository root
with `stateui repo test --suite core`. It needs no toolkit, runs on every platform the core builds on, and
asserts on the typed patch a host is handed, by the rule each case keeps,
never against a stored copy
([what the tests hold](../development.md#what-the-tests-hold)).

| Folder | What it proves |
| --- | --- |
| `Rendering/` | builders and paths, builds and carried views, the diff, an element's release, determinism, the patch's shape, the typed render, drawings and SVG paths, the inspector, complaints (`ComplaintsTests`), who a view is (`IdentityTests`) |
| `State/` | `@State`, readers and invalidation, what a state costs (`StateCostTests`), carried state and its cost, a material on it (`MaterialChannelTests`), carried views (`CarriedViewTests`), numbers no type holds (`NumberDecodingTests`), conversions, channels and motion, the cycle and engines, the ticker, kept and model state, the environment, `.onChanged` and lifetime handlers, placed runs, driven patches |
| `Contracts/` | the contracts and the library's list, closed vocabularies, payloads, the whole contract against every name the library uses, the registry, declarations, realizations, the register and its verdicts, and the rendered dictionary (`ControlDictionaryTests`) |
| `Pages/` | scenes, windows, pages and their bars, the navigation stack, tabs, the sidebar view, sheets, the environment a host writes, a window's value as text (`JSONTextTests`) |
| `Acts/` | act calls and their shape, handles, host events |
| `Views/` | controls, styles and control states, colors and brushes, gestures, the frame reader, the carousel view, the position dots (`PositionDotsTests`), the items view (`ItemsViewTests`), context menus, drawing transforms |
| `Threading/` | the UI thread's executor and the doorbell, the jobs kept for later (`TimetableTests`), posts, the gates a handler or a task passes through and what a superseded run changes, acts sent from child tasks, no promise the compiler cannot check, every async function on its caller's executor, and the library's four rules: no Foundation, no `DispatchQueue.main` but the one drain, no `Timer` or `RunLoop`, no `strdup` |
| `Localization/` | language tags, messages and their plural forms, the formats each language writes, a localization's choices |
| `Realization/` | what a host's registration reads of an element's values (`ControlValues`) |
| `Types/` | a custom layout's curves between keyframes and the shift of a layout's run |
| `Project/` | the guards below |
| `Support/` | what the tests share: a differ to talk to, a patch printed readably, the dictionary's rendering, the applications' sources as files |

- **The project guards** read the repository as files: `DesignNotesTests`
  resolves every `Design:` reference and holds the golden rule of comments;
  `DocumentationTests` refuses an undocumented public declaration;
  `APISurfaceTests` holds the public API to its two records, what an
  application writes and what an extension writes;
  `FoundationSurfaceTests` keeps `StateUIFoundation` the platform's C library
  and nothing of its own;
  `DocumentLinksTests` follows every document's links; `WebPageTests` holds
  the page a Web head lays out; `LicenseTests` holds the SPDX lines;
  `NativeProjectTests` keeps each host a sibling package named only under its
  condition, and a library that exports no C function;
  `RuntimeArchitectureTests` reads the layer's and every host's sources
  ([what a host never does](host-layer.md#what-a-host-never-does));
  `HeldByNumberTests` holds every number a host hands out to the one count;
  `RelayVocabularyTests` holds every vocabulary a relay numbers by hand to
  the Swift it mirrors; `ConformanceCaseTests` holds the conformance cases to
  the session's rules; `WaitTests` refuses a wait that goes on asking once
  it holds;
  `ToolchainTests`, `ReleaseTests`, `AppsTests` and `VsCodeTests` keep one
  Swift release, one version, the applications and the editor.
- **The host layer's suite**, `stateui repo test --suite host-layer`,
  proves its rules with no toolkit, the core's `MotionLawArithmetic` among them
  (`MotionLawArithmeticTests`). ([Testing](host-layer.md#testing))
- **The conformance suite**, `lib/StateUI/StateUI.Conformance`, proves the contract's
  effects through every host's driver; its own tests prove the runner and that
  every member has its case (`ContractCompletenessTests`).
  ([Conformance](../design/host/conformance.md))
- **The Gallery's suite** compiles every `swift` block of the handbook
  (`DocumentationExamplesTests`) and every example of the libraries' `///`
  documentation (`DocCommentExamplesTests`), and proves at compile time the
  roads the public API closes - no member by token, no view where a run
  stands, a scene made of windows and an application of scenes
  (`ContractRoadsTests`).

## Changing the core

A change to what StateUI promises is one vertical change, in one order:

1. Decide its cross-platform name, its owner and its layer: what the core
   decides, what the host layer computes for every host, and what only a
   toolkit can do.
2. Declare it in its contract: a member with its value's type and layer, on
   the contract's `members` list; a node type through one `ElementContract`,
   listed in `LibraryContracts`. The member makes its token.
3. Write the public Swift in its topic folder, one element a file, with its
   `///`. A reason, a trap or a rule goes to its design note; the code keeps
   two or three lines and a `Design:` line naming the section.
4. Prove it in the core suite, in its topic's folder, on the typed patch; a
   defect is proved red before it is fixed.
5. Where a host needs something new, add it to `Core/Boundary/` behind
   `@_spi(Host)`, typed and deterministic, and let `CoreLink` carry it.
6. Write the host layer's part first where hosts share it, then every host's
   toolkit calls, and a conformance case where executing the contract shows
   the effect ([adding to the layer](host-layer.md#adding-to-the-layer)).
7. Give it a Gallery example and a handbook section, and render the
   dictionary again after each host's run.

A removal takes the same road. The core never gains Foundation, a platform
framework, a thread of its own, or output whose order a hash decides
([changing the public contract](../development.md#changing-the-public-contract),
[contributing](../../CONTRIBUTING.md)).
