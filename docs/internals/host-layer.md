# Host layer

A host - the platform package that shows StateUI with one toolkit - is Swift
in the application's process, and most of what it does is the same on every
platform. That part is the host layer: the toolkit-neutral half of every
runtime, in `lib/StateUI/StateUI.Host` - the module `StateUIHost`, a library
of its own beside the [`StateUI` core](core.md), which it reaches through
`@_spi(Host)`. It holds the mounted tree, the turn and the display frame, the
animations, the layout arithmetic, and the rules that turn what the user does
into state. Every host runs on it and adds only its toolkit's calls. The [host
contract](host-contract.md) specifies the typed patch the layer takes.

## The rule

A host is a thin layer of its toolkit's calls. Everything two hosts would
decide alike - a rule, an order, arithmetic, a state machine - lives once in
the host layer, which serves every host and proves itself with its own pure
tests. Before anything new reaches a host, the part every host shares is
decided first and written in the host layer first; the host then adds only
the calls its toolkit alone can make. A rule found in one host belongs in the
layer: it is written there with its tests, and every host calls it.

```text
lib/StateUI/StateUI.Host/Sources/
  Runtime/       the runtime's parts, the turn, the frame, the line to the core
  Tree/          the mounted tree, each element's native half, the windows
  Numbers/       the process's one count, and what a host hands across by number
  Pages/         what an arrangement shows, a page's phases, the window's chrome
  Layout/        the layout arithmetic: stacks, grids, layers, scrolling, shapes
  Drawing/       boxes, brushes, pictures, a control's pressed fill
  Text/          words in their case, their look, their lines
  Input/         the user's changes, gestures, scrolling, typed words, ranges
  Motion/        the animator, the state channels, described and layout motion
  Acts/          answering acts, questions for the user, the application's acts
  Network/       a request sent through the platform's own networking
  Items/         what a platform's collection holds of an ItemsView, and tells back
  WebView/       the web view's rules: its history, a script's answer, a document's address
  Maps/          how a map frames a region, and reads back the one it shows
  Environment/   the machine a host stands on, in the core's terms
  Driver/        a host as the conformance suite drives it, which each host's tests implement
```

The design notes give each part's reasons: [the runtime](../design/host/runtime.md),
[the mounted tree](../design/host/tree.md), [pages](../design/host/pages.md),
[layout](../design/host/layout.md), [motion](../design/host/motion.md),
[patches](../design/host/patches.md), [the hand over a
value](../design/host/interaction.md), [items](../design/host/items.md),
[maps](../design/host/maps.md), [the web view](../design/host/web.md),
[conformance](../design/host/conformance.md) and
[benchmarks](../design/host/benchmarks.md).
The [glossary](../design/glossary.md) maps StateUI's words to the common ones.

## What a host provides

A host builds one `HostRuntime`, through
`HostRuntime(clock:reducesMotion:makeNative:log:views:)`, and gives the layer
what only its toolkit has:

| Seam | What the host gives |
| --- | --- |
| `FrameClock` | the toolkit's display link: `now` in milliseconds on one monotonic clock, frames only while `held`, each calling `onFrame` with its time |
| `makeNative` | a `NativeElement` for each `MountedElement`: its view and everything hung on it, and the tab the user selected or the sidebar shown on screen, where its toolkit knows them |
| `RuntimeToolkit` | set as `runtime.toolkit`: shows what a render changed around the tree - the windows, their pages, their chrome - follows a frame that moved the chrome, sizes a sheet to its page, performs an act, focuses an element, opens a link and gives the device's clock; the runtime keeps the rest of a turn and a frame |
| `ActToolkit`, `FileToolkit`, `NetworkToolkit` | what `HostActPerformer` asks of the toolkit for the acts every host performs: a question shown, the clipboard, a file dialog, a request sent |
| the doorbell | Android, WinUI, GTK: the way a `pump.turn()` is posted to the UI thread from any thread, given to the core at the start (`CoreLink.postTurns`) - for work the UI thread makes, and for a job queued from any thread; AppKit and UIKit hold a `RunLoopTurns`, a turn after every pass of the main run loop; the Web turns as each call from the page ends |
| `reducesMotion` | whether the user asked the platform for less motion |
| `log` | where a message the intake refused is said, through `HostLog` |
| `views` | how many of its own views are alive, counted for the tally; optional |
| `LayoutChild` | each child a layout measures: its `LayoutValues`, whether it shows, its size for an offered width |
| `PlacedView` | each view a layout stands at a rectangle |
| `FramedScroller`, `ViewFrameReporter` | a scroller the frames serve, and an element whose frame the tree reads |
| a `Registry` | one registration per element contract it realizes, handed to the core by `CoreLink.setRealization` |

The toolkit is held weakly; the host keeps it.
[The runtime's parts](../design/host/runtime.md#the-runtimes-parts) and
[the host layer](../design/host/runtime.md#the-host-layer) draw the seams.

The registry is the core's
([realizations](../design/core/contracts.md#realizations)): each registration
makes an element's view, puts the members the view takes, and raises its
events through `ControlReports`. What every element realizes by the layer's rules -
its place, its drawing, what assistive technology meets, the user's input - a
host names in one line each: `everyElementTakesItsPlace`,
`everyElementIsDrawnOverItsPlace`, `everyElementMeetsAssistiveTechnology` and
`everyElementHearsTheUser`
([what every element realizes](../design/host/tree.md#what-every-element-realizes)).

Where the toolkit speaks another language, a relay stands beneath the host -
Java through JNI, C++ behind a C ABI. It receives native pointers, never
ownership; the layer hands it a color as one ARGB number (`MemberValue.argb`)
and a view by its number (`LiveViews`).

### Starting

A host starts the runtime with one call, `HostRuntime.start`, which keeps the
order for every host and asks the host for each step in its toolkit's terms:

1. what the host realizes and its register, handed to the core;
2. `environment` - what it reads of the machine ([environment and kept
   values](#environment-and-kept-values));
3. `kept` - the reader of its store (`CoreLink.readsKept`);
4. the language's direction, which the runtime follows itself;
5. `windows` - the scenes kept, or the first window, through
   `HostRuntime.connectWindow`;
6. `turns` - the doorbell, which carries every turn after: on Apple the turn
   after each pass of the run loop, on the Web the end of each call from the
   page.

Where the UI thread is not Apple's main thread - Android, WinUI, GTK, the Web -
the host first claims the thread it stands on, `CoreLink.claimUIThread`.
([Starting](../design/host/runtime.md#starting))

### The roads in

What the toolkit tells a host enters the runtime by one road, the same on
every host:

| The toolkit says | The host calls |
| --- | --- |
| a control raised an event | `MountedElement.send` |
| the user changed a control's value | `MountedElement.reportUserChange` |
| the user moved a scroller | `UserScroll`; on the frame, `MountedElement.reportScrolled` |
| a view heard a tap, the pointer, a drag or a pinch | `MountedElement.hear` with a `HeardInput` |
| something was laid out or moved | `FrameFollowers.laidOut`; on the frame, `MountedElement.reportFrame` |
| a handler runs with its payload | `HostRuntime.dispatch` |
| several changes are one gesture | `HostRuntime.performUserTransaction` |
| the user selected a tab | `HostRuntime.tabSelected` |
| a sidebar view's sidebar showed or hid | `HostRuntime.sidebarShown` |
| the user went back | `HostRuntime.goBack` with the window's `backNavigation` |
| the theme, locale, power or network changed | `HostRuntime.environmentChanged` |
| a window was activated, deactivated, or went into the background - minimized, hidden, out of sight | `HostRuntime.windowStateChanged` |
| the whole application was hidden or shown | `HostRuntime.applicationHidden` |
| the user closed a window | `HostRuntime.userClosed` |
| the user's text size changed | `HostRuntime.textSizeChanged` |
| the application was asked to open a link | `HostRuntime.openLink` |
| a key went down | `KeyPresses.press`, then the window's `KeyboardShortcuts` |
| the application ends | `HostRuntime.ending` |

The element's roads call `HostRuntime.report` and `take` - a value through a
bound state, a channel the user took - and a hand on a value goes through
`HandHolds`, which holds the state's lane on its channel; a host reaches them
through the roads above.
[A user's change](../design/host/runtime.md#a-users-change) draws the path.

### What a host never does

A host never:

- keeps a second description tree, diffs, infers identity from a native
  object, routes, or keeps an application's state;
- samples a timing law, advances an animation, runs the core's cycle, renders
  or takes the acts - `Animator`, `DisplayCycle` and `Pump` each do that
  alone - or calls the core except through `CoreLink`, but for the lane
  codecs (`channelLanes(from:)`, `value(of:)`), arithmetic on
  values it already holds;
- keeps a write flag of its own: `ProgramWrite` is the one mark;
- times a scroller's rest on a clock of its own, or aims, shortens or corrects
  the toolkit's scrolling;
- computes again what a type of the layer computes;
- strongly retains a control after its element leaves.

`RuntimeArchitectureTests` reads the layer's and every host's sources and
refuses a law sampled, an animation advanced, a cycle run, a render or an act
taken outside its one owner, a call into the core outside `CoreLink` but for
the lane codecs, a control's own write flag, a timer in scrolling, and a type
named for an engine or a channel
([names](../design/host/runtime.md#names)).

## The runtime

`Runtime/` holds the runtime's parts and the order they work in.

- **`HostRuntime`** builds the parts every host holds alike and wires them
  once: the line to the core, the patch intake, the animator, the state
  channels, the described and layout motion, the display cycle on the host's
  clock, the mounted tree, the pump and the frame followers.
  ([The runtime's parts](../design/host/runtime.md#the-runtimes-parts))
- **`CoreLink`** is the one line to the running core: a render, a cycle, an
  event, a user's report, an act's answer, the application's and the scene's
  reports, the kept values and the way a turn is posted (`postTurns`). The
  host calls it for what it tells the core; nothing else in a host calls the
  core.
  ([Core link](../design/host/runtime.md#core-link))
- **`Pump`** is one turn, in one order: the jobs a resumed handler left, a
  pending cycle, a render when the core needs one, the handlers it raised,
  then the acts, so an act lands on the interface its handler changed. A turn
  asked for during another runs when that one ends. The host calls `turn()`;
  the runtime presents through the host's `RuntimeToolkit`.
  ([One turn](../design/host/runtime.md#one-turn))
- **`PatchIntake`** takes the core's message whole, against the generation of
  the last message applied in full; a drift - a sparse message about a tree
  the host does not hold - is refused, and the whole tree is asked for once.
  The pump drives it; the host adds nothing.
  ([Patch intake](../design/host/patches.md#patch-intake))
- **`HandlerDispatch`** raises the application's handlers in the order the
  user caused them: one raised while a patch applies, or inside the user's
  transaction, waits until that is over. A page's, a window's or a scene's
  phase is queued (`enqueuePhase`) and rendered before whatever follows it.
  ([The handlers' order](../design/host/runtime.md#the-handlers-order))
- **`ProgramWrite`** is the one mark that the program, not the user, writes a
  native control; a native callback inside it reports nothing. The intake
  marks every patch and the tree every frame's walk; the host marks every
  other write it makes - a control it moves, a pop-up it opens - with
  `ProgramWrite.perform`.
  ([Program write](../design/host/patches.md#program-write))
- **`DisplayCycle`** is one display frame, in one order: the user's reports,
  the animations, the core's cycle, the elements the frame touched presented
  deepest first, the clock's hold, which lets go only when nothing moves, and
  a render. The host's `FrameClock` ticks it; the runtime keeps each step, and
  the host's `RuntimeToolkit` follows a frame that moved the chrome. ([One
  frame](../design/host/runtime.md#one-frame))
- **`FrameFollowers`** keeps the frames coming while a scroller moves or a
  frame the tree reads may have moved, and on each frame lets the scrollers,
  then the elements, say where they stand, as one user's transaction. The
  host hands it each `FramedScroller` (`serve`) and `ViewFrameReporter`
  (`follow`), and calls `laidOut()` after it lays anything out.
  ([Where a view stands](../design/host/runtime.md#where-a-view-stands))
- **`SessionPhases`** settles what the toolkit tells of each window -
  minimized, activated - into the phases of the application, its scenes and
  its windows, a turn later, so one window deactivated as another is
  activated is one move. It keeps the scene in front, which hides the windows
  that hide while another scene is, and says whether a floating window floats
  now. The host tells `HostRuntime.windowStateChanged`. As the application
  comes back to the front, the host's toolkit reads the machine again
  (`RuntimeToolkit.readEnvironmentAgain`).
  ([The application's phase](../design/host/runtime.md#the-applications-phase))

## The tree and the native half

`Tree/` holds the host's live copy of the description: one mounted element
per described node, each with a native half its toolkit writes.

- **`MountedTree`** applies each message's root patch, with one start time for
  every animation the message begins, and owns what every element shares: the
  line to the core, the intake, the state channels and the two motions. It
  presents a frame's batch to the elements it touched, found by their mount
  and by the states they present, deepest first (`present`), and lays the
  tree out again where the language's direction turned
  (`followTheLanguagesDirection`).
  ([The mounted tree](../design/host/tree.md#the-mounted-tree))
- **`MountedElement`** is one live element: its key, type, described
  properties, bound states, handlers and children in order. It applies a patch
  in one fixed order, refuses a drift, and leaves by every road out of the
  tree, letting go of its states and its animations. The host reads every
  value through it - `value`, `string`, `number`, `bool`, `handler`,
  `layoutValues`, `layoutDirection` - and keeps no copy.
  ([Leaving](../design/host/tree.md#leaving))
- **`NativeElement`** is the native half's whole contract with the tree: it
  hears a patch applied (`applied`), presents a frame's changed properties
  (`presentFrame`) - what the frame asks around it (`FrameImpact`) the mounted
  element decides - arranges its children, takes a turned direction
  (`directionChanged`), follows its view as a reading of its frame by key
  begins or ends (`viewFrameReadersChanged`), says whether it shows a view of
  its own (`presentsView`), says where a property stands natively
  (`standingValue`) and whether the toolkit animates it, says the tab the user
  selected (`selectedTabIndex`) and whether a sidebar shows on screen
  (`showsSidebar`) where its toolkit knows them, and lets go of what it
  attached outside the tree as the element leaves. The element owns its half;
  the half refers back without owning, and whatever keeps an element beyond
  the tree - a window's page, a sheet - holds the element, never the half.
  ([The native half](../design/host/tree.md#the-native-half), [standing
  values](../design/host/tree.md#standing-values))

What a mounted element decides for every host, which the host turns into its
toolkit's calls:

| Member | What it decides | Reason |
| --- | --- | --- |
| `drawingTransform`, `placement` | how a view is moved, turned and scaled over its place, and a placing run's places | [Drawn over its place](../design/host/tree.md#drawn-over-its-place) |
| `accessibilityDescription` | its identifier, label, hint and heading level, and whether assistive technology meets it | [What assistive technology meets](../design/host/tree.md#what-assistive-technology-meets) |
| `arrangedProperties`, `unmeasuredProperties` | which change arranges the parent again, and which measures nothing | [Measured once](../design/host/layout.md#measured-once) |
| `readsOwnFrame`, `reportFrame`, `frameNumbers`, `shownFrame` | whether the tree reads where the element stands, the report it is told, and the rectangle a key reads | [Where a view stands](../design/host/runtime.md#where-a-view-stands), [a frame read by key](../design/host/runtime.md#a-frame-read-by-key) |
| `hearing`, `hear` | what input a view listens for, and the events each input raises | [What the user does with a finger](../design/host/runtime.md#what-the-user-does-with-a-finger) |

- **`NodeType.pageTypes`**, **`viewlessTypes`** and **`slotTypes`** say which
  elements are the arrangements of pages a window shows, which have no view of
  their own, and which furnish a page's chrome rather than stand in its room.
- **`LiveViews`** (`Numbers/`, with the two below) holds a host's views weakly
  by the number each was made under, and **`NumberedTable`** anything else a
  host hands across by number - a signal's callback, a dialog's or a script's
  answer awaited - until it is taken out or let go: a callback crossing C,
  Java or JavaScript names it by its number and finds nothing once it has
  gone. Both draw from the process's one count, **`HostNumbers`**, so no
  number is given twice. ([Held by
  number](../design/host/tree.md#held-by-number))
- **`ElementID.memberValue`** is a key as an event carries it: an author's name
  as its text, a counted key as its number.

## Windows

`Tree/` also holds how a window stands, the same on every host.

- **`WindowRoster`** keeps the window elements under the root in the tree's
  order, each with the host's controller of it: a window the tree keeps keeps
  its controller, a window it drops has its controller closed, the last first,
  a new one has one made, and the first window's coming is said. The host
  hands it `make` and `close`. ([The windows a tree
  holds](../design/host/tree.md#the-windows-a-tree-holds))
- **`ShownWindow`** says what a window shows, where it changed: its
  arrangement of pages, the pages its views present as sheets, what it lays
  over them, its frame, bounds and traits, and whether its scene hides it. The
  page the user sees hears that it is shown, and a new window that it was
  made, each in its turn, before the host first shows the window;
  `backNavigation` is the way back the window offers. The host shows each in
  its toolkit's window. ([A window
  shown](../design/host/tree.md#a-window-shown))
- **`WindowFrameRequest`**, **`WindowSizeLimits`** and **`WindowTraits`** read
  a window's place and size as four requests in DIPs, each alone; its least
  and greatest size; and whether the user may maximize and minimize it,
  whether the desktop shows through it, and whether it floats now. The host
  turns each into its toolkit's units and calls. ([A window's
  frame](../design/host/tree.md#a-windows-frame), [a window's
  traits](../design/host/tree.md#a-windows-traits))
- **`HostRuntime.userClosed`** tells what the user closing a window means: the
  window hears that it is going, then its scene hears what that means for it
  (`toldOnClosing`). A window the tree closes tells nothing.
  ([A window the user closes](../design/host/runtime.md#a-window-the-user-closes))

## Pages

`Pages/` holds how an application's pages are read, the same on every host.

- **`visiblePage`**, **`shownChildren`**, **`selectedTab`**,
  **`sidebarIsVisible`**, **`visibleBackStack`** and **`tabsStandInWindow`**
  (on `MountedElement`) walk the page path: a stack's top page, the selected
  tab, a sidebar view's detail and its shown sidebar, and where a tabbed view's
  tabs stand. ([The page path](../design/host/pages.md#the-page-path))
- **`setPagePresented`**, **`reconcilePresentation`** and
  **`PagePresentationReason`** give the phases a page hears as it is shown and
  hidden, each rendered before the next. The tree tells them after each patch
  of an arrangement shown, and `HostRuntime.tabSelected` and `sidebarShown`
  after the user's own changes.
  ([A page's phases](../design/host/pages.md#a-pages-phases))
- **`TabSelection`** is which tab a tabbed view shows: a tab the tree asks for
  anew is selected, and the user's selection stands.
  ([Tabs](../design/host/pages.md#tabs))
- **`SidebarAdaptation`** decides once, on a sidebar view's first room,
  whether its sidebar shows; the breakpoint is the platform's, which the host
  hands it. ([A sidebar on the first
  room](../design/host/pages.md#a-sidebar-on-the-first-room))
- **`BackNavigation`** is the way back a window offers - a stack's top page
  going, or the top sheet - which `HostRuntime.goBack` takes. ([The way
  back](../design/host/pages.md#the-way-back))
- **`presentingElement`** finds the view representing an element.
  **`arrangedChildren`** lists only children a layout places. Slots remain
  available to the page's bars and overlays.
  ([Slots](../design/host/pages.md#slots))
- **`MenuEntry`** walks a menu - its items, separators and submenus in order,
  each with its caption, whether it can be chosen and its identifier - and a
  menu bar's menus. The host builds its toolkit's menu from the walk.
  ([Menus](../design/host/pages.md#menus))
- **`BarFit`** decides which of a bar's groups stand on it where not all fit,
  the rest behind *More*. ([A bar with no
  room](../design/host/pages.md#a-bar-with-no-room))
- **`SheetSizeArithmetic`** sizes a sheet to its page within its platform's room,
  and **`SheetPull`** closes one pulled down, where the host draws its own.
  ([A sheet's size](../design/host/pages.md#a-sheets-size),
  [a sheet pulled down](../design/host/pages.md#a-sheet-pulled-down))
- **`WindowChrome`**, **`chromeActions`** and **`barColors`** compose a
  window's one chrome from what it shows: its title, the way back, the visible
  page's actions and search, the bars'
  colors, the menu bar and the sidebar's toggle. The host lays these out in
  its toolkit's chrome.
  ([The window's chrome](../design/host/pages.md#the-windows-chrome))

## Layout

`Layout/` holds StateUI's layout arithmetic: pure functions, the same children
in and the same rectangles out. A host calls them from its own layout pass and
measures only its native views.

- **`LayoutValues`**, **`LayoutChild`** and **`Size`** are what a layout
  reads of a child (`MountedElement.layoutValues`) and the child as the
  arithmetic sees it; `offer` and `sized` measure a child at its stated width
  within its bounds. The host's child measures its own view at the width
  offered, its margin already taken out.
  ([The layout arithmetic](../design/host/layout.md#the-layout-arithmetic),
  [a child measured](../design/host/layout.md#a-child-measured))
- **`ExtentArithmetic`** is one axis of a child's slot: a stated size wins, a
  filling child takes the slot and any other its natural size, and the least
  size wins a contradiction. ([One axis of a
  slot](../design/host/layout.md#one-axis-of-a-slot))
- **`MeasurementCache`** keeps the sizes one view measured, by the width
  offered, four at most. The host forgets them upward from a change, every
  layout to the root - on AppKit to the nearest room - as
  `arrangedProperties` and `unmeasuredProperties` say.
  ([Measured once](../design/host/layout.md#measured-once))
- **`StackArithmetic`**, **`GridArithmetic`**, **`ZStackArithmetic`** and
  **`SingleChildArithmetic`** give each layout's `size` for an offered width
  and the `places` of its children, nil for a hidden one.
  ([Stacks](../design/host/layout.md#stacks),
  [grids](../design/host/layout.md#grids),
  [tracks](../design/host/layout.md#tracks),
  [layers](../design/host/layout.md#layers), [one
  child](../design/host/layout.md#one-child))
- **`DrawingOrderArithmetic`** says in what order any layout draws its children - a
  run's ranks, else the tree's, a child a shared entry carries last - and
  **`HostPlacement`**'s `place`, `drawnOpacity` and `drawnShade` where a
  placing run stands a ZStack's children and how opaque it draws them.
  ([A placing run](../design/host/layout.md#a-placing-run))
- **`SafeAreaArithmetic`** gives the room a page's content stands in
  (`room`): the safe area, reaching the window's edge on each edge its own
  layout lets under the bars.
  ([The safe area](../design/host/layout.md#the-safe-area))
- **`RowEdge`** stands an arrangement's own row - a tabbed view's tabs -
  across the top or the bottom of its room, the page taking the rest.
  ([A row beside a page](../design/host/layout.md#a-row-beside-a-page))
- **`SafeAreaInsetArithmetic`** stands a view's insets along its edges and says
  what they leave its content, and **`ScrollBoundary`** what a scroller's edge
  shows as its rows pass under them.
  ([Insets](../design/host/layout.md#insets-along-a-views-edges),
  [a scrolling boundary](../design/host/layout.md#a-scrolling-boundary))
- **`SplitArithmetic`** measures and places a split's panes, and
  **`SplitPresentation`** is its live arrangement, a divider in the user's hand
  among it. ([Resizable splits](../design/host/layout.md#resizable-splits))
- **`LayoutProgramPresentation`** shows what a custom layout's program
  answers: each child where the layout puts it, brought there by its body. ([A
  layout program](../design/host/layout.md#a-layout-program),
  [bodies](../design/host/layout.md#bodies))
- **`ButtonArithmetic`** stands a button's picture beside its words. ([A
  button's picture and
  words](../design/host/layout.md#a-buttons-picture-and-words))
- **`ScrollArithmetic`** gives a scroller's content size and the document the
  content stands in; `offsetWritten`, `kept` and `differs` say where an offset
  the tree writes moves it.
  ([Scrolling](../design/host/layout.md#scrolling),
  [an offset the tree writes](../design/host/layout.md#an-offset-the-tree-writes))
- **`ScrollerOffset`** holds where a scroller stands: it keeps an offset
  written before the scroller's first layout for it, and tells what the
  toolkit says apart as the user's move or the program's own arriving.
  ([Where a scroller stands](../design/host/layout.md#where-a-scroller-stands))
- **`ShapeArithmetic`** stands a line's, a path's, a polygon's or a polyline's
  geometry in its room (`placement`), and gives its points as flat commands,
  its stroke's width and its dashes.
  ([A shape's own geometry](../design/host/layout.md#a-shapes-own-geometry))
- **`FieldWidthArithmetic`** gives a one-line field nothing sizes its least
  width: the words it measures (`leastWords`) - twenty digits and its
  placeholder - and the widest of them with what the field draws around its
  words, or the platform's own where it asks for more (`width`). ([A field's
  own width](../design/host/layout.md#a-fields-own-width))
- **`LayoutMembers`** is what a layout takes of its own box (`boxMembers`) and
  what a stack takes for its spacing (`stackMembers`), each a `PropertyList`
  every host's registration names whole.

Every call that places children - a stack's, a grid's and a ZStack's
`places`, one child's `place` and a scroller's `arrange` - takes the
element's `layoutDirection`: places are worked out left to right and turned
about the room's middle for a language written right to left
([right to left](../design/host/layout.md#right-to-left)). A grid's and a
ZStack's `children` stand in drawing order, by `zIndex`, so a host hands its
toolkit the children in that order
([drawing order](../design/host/layout.md#drawing-order)).

## Drawing

`Drawing/` holds how a box, a fill and a picture are read, the same on every
host that draws them.

- **`ShapeMembers`** is what a shape takes whole: its line (`members`), its
  fill where it encloses an area (`filledMembers`) and its corners where it
  turns them (`corneredMembers`), each a `PropertyList`.
- **`BoxArithmetic`** gives a box's corners clockwise from the top left, each
  rounding no more than half its side; its outline's shape; and its outline's
  width - one where the tree gives a color and no width, none without a
  color. ([A box](../design/host/layout.md#a-box))
- **`HostBrush`** reads a fill as the tree sends it: nothing, one color, or a
  gradient's stops between 0 and 1 over its geometry; `firstColor` is what a
  line of one color draws with. The host turns its colors into its
  toolkit's.
  ([As a host is handed it](../design/types/brushes.md#as-a-host-is-handed-it))
- **`PressedFillArithmetic`** keeps nine tenths of a control's own fill under the
  pointer and eight tenths pressed, where the host draws that fill itself.
  ([A box](../design/host/layout.md#a-box))
- **`ButtonFace`** says whose face a button stands in, the platform's or the box
  the tree paints, and **`HostMaterial`** what paints a surface: its color, the
  blur or the glass, each host drawing the first its toolkit has.
  ([A box](../design/host/layout.md#a-box),
  [a material](../design/types/color-and-theme.md#a-material))
- **`PictureArithmetic`** gives the files a picture's name stands for, in the
  order a host looks for them, and where the picture stands in its room by its
  aspect. ([A picture](../design/host/layout.md#a-picture))
- **`CanvasInstruction`** reads a canvas's records once, `CanvasSettings` holds
  its settings until changed and saved, and `CanvasArithmetic` gives an arc
  of an oval as curves, a turn or more the whole oval; **`HostDrawing`**
  lays a drawing out in three flat lists for a relay, an arc among its
  paths. ([Three lists for a
  relay](../design/types/drawing.md#three-lists-for-a-relay))

## Text

`Text/` holds how an element's words are read, the same on every host.

- **`TextMembers`** is what an element showing words takes of the text tiers,
  each list a `PropertyList` (`members`, `captionMembers`, `lookMembers`):
  its words in their case, where the words or the case changed (`words`), and
  the look its font and color give them, where one of those changed (`look`).
- **`TextLook`**, **`TextRun`** and **`MountedElement.textRuns`** give a look
  in the contract's terms and a text's spans as runs of words, each run's
  look standing over its label's. `letterSpacing(inEmsOf:)` hands a toolkit
  that spaces letters in ems its share of the font's size.
- **`LineBreak`** says whether words wrap (`wraps`) or are cut with an
  ellipsis (`truncates`), and on how many lines they stand
  (`lines(maximum:)`).
- **`TextCase.applied`** writes words in the case the tree asks for.

The host turns a finished look into its toolkit's attributes and nothing more.
([Runs of words](../design/host/tree.md#runs-of-words))

## Input

`Input/` holds what the user does, carried into the runtime alike on every
host.

- **`MountedElement.send`**, **`reportUserChange`** and **`reportScrolled`**
  carry what the user does to a control: a value onto the state carrying it,
  then its event, in one user's transaction; what the program writes reports
  nothing. The host's native callback hands the value on. ([A user's
  change](../design/host/runtime.md#a-users-change))
- **`HeardInput`**, **`Hearing`** and **`PinchSteps`** are the input a view
  heard, in the contract's terms: a tap in its run, the pointer, a press
  dragged, a pinch's step. The host listens for what `MountedElement.hearing`
  asks and hands each input to `hear`. ([What the user does with a
  finger](../design/host/runtime.md#what-the-user-does-with-a-finger))
- **`DragRecognition`** makes a press a drag, for a toolkit that tells a press
  and its moves and no drag of its own: past the platform's distance - along
  either axis, or by a radius - it starts, each move after is measured from
  where the press went down, and it completes or is cancelled with the press.
  The host tells it the press and holds the pointer as it becomes a drag.
  ([A press dragged](../design/host/runtime.md#a-press-dragged))
- **`ToldGesture`** is a platform's gesture as a host tells it on: under way
  from its beginning to its end, and nothing more told once the host takes it
  away - to the platform's end, or the next beginning.
  ([A gesture taken away](../design/host/runtime.md#a-gesture-taken-away))
- **`ScreenDirection.swiped`** tells a swipe from a press and how far it moved:
  the way it moved most, far enough, where the view listens for that way.
  ([A swipe](../design/host/runtime.md#a-swipe))
- **`DragAndDropOffer`** and **`DragOver`** are a drag between views: what a view
  offers and takes, and a drag over a view told once as it comes, as it goes -
  never after a drop - and as it is let go, whatever the toolkit repeats.
  ([A drag between views](../design/host/runtime.md#a-drag-between-views))
- **`UserScroll`** is one scroller's movement: where it went, frame by
  frame, and when it rests, timed on the frame clock. The host tells it the
  user's moves and holds; the scrolling itself is the toolkit's.
  ([A scroller's movement](../design/host/runtime.md#a-scrollers-movement))
- **`HandReading`** and **`HandRecognition`** read the hand over a custom layout:
  a press dragged, a trackpad's fingers, a wheel. **`HandHolds`** keeps the
  numbers of states a hand holds, one hand a number.
  ([The hand over a layout](../design/host/runtime.md#the-hand-over-a-layout),
  [the hold](../design/host/interaction.md#the-hold))
- **`KeyPresses`** and **`KeyboardShortcuts`** find the field a key reaches, and
  the element a shortcut acts on, the one nearest the keyboard.
  ([In a window](../design/types/keyboard.md#in-a-window))
- **`InputTraits`** says what the platform's keyboard does for a field, and
  **`PickerOpening`** who opened a list, a calendar or a clock: only the
  user's opening is heard. ([What typing is
  given](../design/host/runtime.md#what-typing-is-given))
- **`InputWordsArithmetic`** cuts words to a field's bound in characters
  (`cut`), holds what the user typed in the field's case within its bound
  (`held`) and gives a caret or a selection in the UTF-16 units a toolkit
  counts (`utf16Selection`). ([Typed
  words](../design/host/runtime.md#typed-words))
- **`PickerOptions`** writes a picker's choices where they changed, and its
  selection only where the tree changed it or the choices.
  ([Typed words](../design/host/runtime.md#typed-words))
- **`ColorChoiceArithmetic`** is the color a picker shows - black where the
  tree gives none - and reports: the toolkit's fractions at their nearest
  channels, opaque where the picker does not choose opacity. ([A color
  chosen](../design/host/runtime.md#a-color-chosen))
- **`RangeArithmetic`** is a value inside a range: its ends in order, a step
  that moves, a share of work within 0 and 1, a slider's key and page steps,
  and a stepped number's decimals. **`ElementValues.written`** is the number
  a slider or a stepper is written as its value and ends apply: the tree's
  where it changed either, else the one the control shows.
  ([A value in a range](../design/host/runtime.md#a-value-in-a-range))

## Collections, maps and the web view

- **`ItemHolders`** (`Items/`) holds what each cell of a platform's collection
  shows, and asks for the entries within reach before a cell needs one.
  **`ItemsChanges`** turns one list of identities into another, one change at a
  time; **`ItemsScrollTarget`** goes to an item; **`EndReachedWatch`** says once
  that the end is near. ([Items](../design/host/items.md))
- **`MapFramingArithmetic`** (`Maps/`) frames a region the same on every map, and
  **`MapMarkerLook`** gives a marker its hue and its symbol.
  ([Maps](../design/host/maps.md))
- **`WebHistoryWays`**, **`WebNavigationCause`**, **`ScriptAnswer`** and
  **`WebDocumentAddress`** (`WebView/`) are a web view's ways back and forward,
  why it navigates, what a script answers, and where a document written in
  place stands. ([The web view](../design/host/web.md))

## Motion

`Motion/` animates every value a host shows. The timing laws are the core's
(`MotionLawArithmetic`), and only the animator samples one.

- **`Animator`**, **`Animation`**, **`AnimationTarget`** and
  **`AnimationStep`** are the one animator: every animation advanced together
  in target order - states, then described properties, then layout places -
  each pure in the time handed to it. With less motion every animation arrives
  at once. ([One animator](../design/host/motion.md#one-animator))
- **`StateChannels`** holds one channel per host-carried state, shared by every
  control bound to it. It lives while any control wears it, and the user's hold
  stops its animation where the user holds the value.
  ([State channels](../design/host/motion.md#state-channels))
- **`DescribedMotions`** is a property's transition a patch describes, keyed by
  element and property; a new one starts where the running one stands, at its
  speed. ([Described motion](../design/host/motion.md#described-motion))
- **`MountedElement.enter(_:as:presentsOpacity:)`** and **`LayoutEntry`** are
  an element's coming: a child given its first place enters from its
  transition's effect under its own motion, or - declaring none - fades in
  under the law of the layout it joins. ([A view that
  enters](../design/host/motion.md#a-view-that-enters))
- **`RetainedExits`**, **`MountedElement.presentedChildren`** and
  **`NativeElement.keepsExits`** are a view kept as it leaves: no more the
  application's at once, drawn on by its transition's exit where what holds it
  keeps one, released as that ends - within a window's budget.
  ([A view kept as it leaves](../design/host/tree.md#a-view-kept-as-it-leaves))
- **`MountedElement.crossVisibility`** and **`standsShown`**
  are an element's showing: a
  hidden one fades out still standing shown and then hides as its layout
  closes over it, one shown again mid-fade comes back from where it stands.
  The host hands the view (`FadingView`) and what closes its layout.
  ([Showing and hiding](../design/host/motion.md#showing-and-hiding))
- **`SharedPresentations`** makes a view dropped and a view made in one patch,
  wearing one transition id, one view on its way.
  ([A shared presentation](../design/host/motion.md#a-shared-presentation))
- **`PresentationChanges`** watches the movements a change of the
  application's started, and answers it when they have ended. ([A change and
  what it started](../design/host/motion.md#a-change-and-what-it-started))
- **`SidebarSlides`** slides a sidebar in and out where the host slides one
  itself. ([A sidebar sliding](../design/host/motion.md#a-sidebar-sliding))
- **`TravelingLayouts`**, **`TravelingPlaces`** and **`PlacedView`** move a
  layout's children to their places: what a patch changed travels, a room that
  moves is followed exactly, and the first arrangement arrives. A host's layout
  holds one `TravelingPlaces`, begins each arrangement with its width
  (`begin`) and stands each child through it (`place`).
  ([Layout motion](../design/host/motion.md#layout-motion))

The display cycle drives all of it. The host says only whether its toolkit
animates a property (`NativeElement.animates`) and where the property stands
natively (`standingValue`).

## Acts

`Acts/` holds how an act the application calls is read and answered, the same
on every host.

- **`CoreLink.reply`**, **`CoreLink.fail`**, **`ActFailure`** and
  **`MountedTree.element(for:)`** answer an act with its values or fail it with a
  reason, so no caller waits on an act nobody performs; an act on a view
  names it by its first argument. ([Acts](../design/host/runtime.md#acts))
- **`HostActs`** lists the acts every host performs itself (`performed`): the
  focus, the questions for the user, a word to a screen reader, the day, the
  time and the zones' offsets, the on-screen keyboard, a kept value, a
  handler's failure and the theme the application holds; and it reads and
  answers `currentTime` and `utcOffset`.
- **`HostQuestion`** and **`QuestionQueue`** read a question for the user
  from its act - an alert, a confirmation, a choice, a prompt - and its answer;
  questions show one at a time, each under a ticket of its own.
  ([Questions for the user](../design/host/runtime.md#questions-for-the-user))
- **`HostFileDialog`**, **`FileToolkit`** and **`HostActs.files`** read a file
  dialog from its act and answer it, and are what a host performing files
  hands its performer; a file dialog waits its turn among the questions.
  ([Files](../design/host/runtime.md#files))
- **`NetworkToolkit`** (`Network/`) is what a host sending the application's
  requests hands its performer: the platform's own networking, its
  certificates, proxy and cookies, answering on the UI thread.
  ([Requests](../design/core/acts.md#requests))
- **`RegisteredActs`** performs the acts an application registers on its host,
  each handed the values its contract declares, one on an element also the
  control of the element it names.
  ([An application's own acts](../design/host/runtime.md#an-applications-own-acts))

- **`HostActPerformer`** performs each act and answers it, so no caller waits on
  an act nobody performs. The host hands it every call from
  `RuntimeToolkit.perform`, and gives it the toolkit's part alone.

## Environment and kept values

- **`HostUserLocale(words:)`**, **`HostDeviceInfo`**,
  **`HostConnectivityInfo`**, **`HostBatteryInfo`**, **`HostDisplayInfo`** and
  **`HostAccessibilityInfo`** are what a host reads of its machine, in the
  core's terms. `Environment/` makes them from what a relay hands over: the
  locale from six words and then the user's languages, the device from five
  words, the network from its access and a set of bits, a desktop's power, and
  a screen that is landscape where it is at least as wide as it is tall. The
  host reports them through `CoreLink`'s setters. A change goes through
  `HostRuntime.environmentChanged`, which tells the core, follows the
  language's direction and renders in one turn. ([The
  environment](../design/host/runtime.md#the-environment))
- **`HostTheme`** and **`HostAccent`** are the theme and the accent in force: the
  application's where it holds one, else the system's.
  ([The theme in force](../design/host/runtime.md#the-theme-in-force))
- **`LinkInbox`** gives a link the application was asked to open to one window,
  and holds it until such a window stands.
  ([A link opened](../design/host/runtime.md#a-link-opened))
- **`KeptValuesText`** is the codec of the host's own file of kept values, for
  a platform with no store an application can use: a line a key, the keys in
  order, so the same values write the same file. Where the file stands and how
  it is read and written is the host's.
  ([Kept values](../design/host/runtime.md#kept-values))
- **`KeptScenes`** and **`SceneKeeper`** keep the application's scenes for its
  next start, on a platform that restores no windows: each scene's kept
  values and the windows of a kind of its own it had open. At the start each
  scene comes back with its values and is offered its windows; the scenes are
  kept again as they change, but not once the last one ended. The host reads
  and writes the text, and performs `persistSceneValue` through `keep`.
  ([Kept scenes](../design/host/runtime.md#kept-scenes))

## Diagnostics

- **`HostLog`** writes one line a message, begun by `StateUI` and the host's
  name, to standard error, which nothing buffers; a platform whose log is its
  own is handed the lines. ([The log](../design/host/runtime.md#the-log))
- **`Diagnostics`** and **`ApplyTally`** write the running tally
  (`STATEUI_TALLY=1`) and every inspected pass (`STATEUI_INSPECT=1`) as text,
  and count what applying one message costs; **`HostProbe`** says where the
  runtime's time goes (`STATEUI_PROBE=1`). The mounted tree keeps them; the
  host adds nothing.
  ([What a message costs](../design/host/patches.md#what-a-message-costs),
  [what a runtime writes out](../design/host/patches.md#what-a-runtime-writes-out))

## Testing

- The layer's own tests, in `lib/StateUI/StateUI.Host/Tests`, prove its rules and
  arithmetic, pure, in its own package's suite on every platform the core
  builds on. They need no toolkit: a hand-wound clock reproduces every frame,
  and a native half of the test's own stands for a view.
- The conformance suite, in `lib/StateUI/StateUI.Conformance`, proves the
  contract's effects on each real toolkit: a case is written once, and every
  host's suite runs it through the host's driver. It asserts effects - a
  state written, a handler heard, what is shown or let go - never a look, and
  its verdicts are the marks of the [platform contract](../platform-contract.md)
  and the [control dictionary](../controls/README.md).
  ([Conformance](../design/host/conformance.md),
  [the driver](../design/host/conformance.md#the-driver),
  [marks](../design/contracts/dictionary.md#marks))
- A host's own tests prove its look, the native API behind a member and its
  toolkit's traps. They mark nothing.

## Adding to the layer

Something new reaches the hosts in one order:

1. Decide what of it every host shares - the rule, the order, the arithmetic,
   the state machine - and what only a toolkit can do.
2. Write the shared part in the host layer, in its part's folder, one element
   a file, under `@_spi(Host)`, with its `///` and a `Design:` line naming
   its section.
3. Prove it with pure tests in `lib/StateUI/StateUI.Host/Tests`; a
   defect is proved red before it is fixed.
4. Give its reason a section in its design note under `docs/design/host/`,
   and the type a line in its part above.
5. Then each host calls it and adds its toolkit's calls. A copy of the rule
   that a host holds is removed, not kept beside the layer's.
6. Where executing the contract shows the effect, a conformance case proves
   it on every host.

One concept has one owner and one spelling. An element's name is its stem -
`Animator`, `StateChannels` - and a host prefixes its toolkit's name to what
only it has. [Names](../design/host/runtime.md#names) gives the words the
runtime reserves.
