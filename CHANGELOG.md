# Changelog

What each release changes for an application and for a host, newest first. A breaking change says how to move
over. StateUI is before 1.0: a release may break what the one before it promised, and says so here.

## Unreleased

### Added

- **`Page/loading.html` of a Web head** says what the page is while its module loads, under the application's name
  ([The page](docs/hosts/web.md#the-page)).
- **`Point`, `Rect` and `Insets` are `LayoutParameters`**: `$place.x` is a number of its state's own, so a hand, a law
  or a control on one field and what samples the whole point stand at one place, and a custom `Layout` takes a
  `Binding<Point>` as its `parameters:`.

### Fixed

- A hand on one field of a `Point` (`.value($place.x, gesture:)`) moves what shows or samples the whole point with it;
  the whole fell behind the hand, or stood still.
- A width or a height that springs to nothing stays at nothing while the spring passes its end; the view stood at its own
  size for that while, a blank opening in a row that had closed.
- Return on a field that says Next goes on as the page is seen: a field in an inset along the top or the start comes
  before the content's fields.
- On the Web:
  - Tab and a screen reader meet an inset along the top or the start before the content it stands over.
  - Page Down, the space bar, the arrows, Home and End scroll the page as soon as it opens, before anything in it is
    pressed.
  - A `ProgressBar` stands where its value does as a hand drags it, in place of catching up in jumps; it travels where
    a motion law says so.
  - A finger that starts on a `Canvas` scrolls the page, unless the canvas or what holds it hears the hand.
  - On a touch screen a button, a picker's segment, a field, a slider, a toggle and a menu's entry are at least 44 points
    tall where the application says no height.

- In Safari on an iPhone, rows let under the safe area run on under the address bar, as do a sheet and the shade behind
  it; the page ended in a straight line above the bar. The bar is the foot of the page's safe area, and the last row, a
  bar at the foot and a page's own content stand clear of it.
- In Safari on an iPhone, the address bar shrinks as the user scrolls down a page that is one `ScrollView`, and comes
  back as they scroll up ([The Web](docs/hosts/web.md)). Lists and windows with a sidebar keep it as it stands.
- In Safari on an iPhone, a page the keyboard moved stands at its place again once the keyboard has gone.
- A sheet shows when the view presenting it has a `.safeAreaInset`, or stands in one: a button in a bar along the foot
  opens its sheet at once. The sheet waited for the window's next change.

### Tooling

- `stateui` builds a head by the product its own manifest declares, so an application's folder can be renamed.

### Gallery

- **Star rating** in the Gallery's interop group connects a custom control and a slider to one binding.
  Tap a star or drag the slider. Press **Five stars**, then **One star** mid-animation to see both controls
  change direction while the label shows the new target immediately.

## 0.9.1

### Fixed

- In Safari on iPhone, a scroller rebounds smoothly at either end when StateUI measures the surrounding layout.
- On the Web, going back in a `NavigationStack` never shows two pages one through the other. On a wide page the one
  popped goes at once; on a phone it slides out opaque, in its window's, sheet's or sidebar's color where it says no
  background.

### Tooling

- **Getting StateUI downloads its newest state alone.** The [README](README.md#your-first-application) and
  [Getting started](docs/getting-started.md#1-get-stateui-and-its-tool) clone with `--depth 1`: 12 MB in place of the
  76 MB of the whole history. A checkout made so takes a newer StateUI with `git fetch --depth 1` and
  `git checkout -B main origin/main`; a plain `git pull` works too, and brings the history with it.
- The tool builds with StateUI 0.9.0 and newer: a project group on 0.9.0 needs no change.

## 0.9.0

### Breaking changes

- All three [`window.share` overloads](docs/interface/asking-the-platform.md#sharing)
  now return `ShareResult` instead of `Bool`. If you showed a success message
  with `if try await window.share(text: text) { … }`, use
  `if try await window.share(text: text) == .completed { … }`.
  `.targetSelected` confirms only the choice of a target. Handle `.cancelled`
  separately from `.unconfirmed`, when the platform gave no result. Service
  failures throw. Calls that discard the result need no changes.
- Give each row a unique ID across all sections. An ambiguous row cannot
  receive selection or activation. `scroll(to:)` throws `StateUIError.ambiguousItem`
  for repeated IDs. Add that case to exhaustive error switches.
- While typing, unmodified Delete and Shift-Delete edit the field. Use a
  modified shortcut for a record action that must remain available.
- Await `TestWindow.close()` in tests. It checks outstanding page errors and
  coded complaints, including teardown. For an intentional refusal, replace
  a history-only check with `try window.expectComplaint(.unsupportedContext)`
  or the corresponding code. A `TestClock` also advances `onChanged` debounce.
- Integer preferences preserve the full range of the local `Int`. Custom
  `PersistentValue` implementations using `.integer` should delegate both
  directions to `Int.persistentValue` and `Int(persistentValue:)`. Large
  integers can cross the store boundary as decimal digits. Restore rejects
  fractional and out-of-range values. Previously rounded digits cannot be recovered.
- A canvas drawing cannot enqueue a write with either `Binding.post` overload.
  Move it to the handler that changes the model. A refused write through
  a conversion without `back:` also reports `STATE_WRITE_REFUSED`.
  Share work by passing `policy: .through(existing)` directly to handlers.
  `Gate(.through(existing))` creates a separate gate and reports `UNSHARED_GATE`.
- Sample keys and platform support queries check the declared member's owner,
  kind and payload. Use the original declaration, including its value type.
- A name shared by two different state types in one scene or persistent store
  now leaves the later state local (`CONFLICTING_STATE_KEY`). Give distinct
  values distinct keys. An unreadable value reports `UNREADABLE_STATE`.
- Custom elements now reject undeclared members before they reach a host.
  Use the member from its declaring contract and include it in `members`.
- Use `Thresholds` to select a value by numeric lower bounds. For local content
  use `Adaptive(byWidth:)`, `Adaptive(byHeight:)` or a selector taking `Size`.
  See [choosing a layout](docs/interface/layout.md#as-the-room-changes).
- Grid track and cell contract members hold `Thresholds` rules. Wrap constants in
  `Thresholds(value)` when writing those contracts directly. The ordinary modifiers
  still accept the same values and bindings. See [layout](docs/interface/layout.md#as-the-room-changes).
- `Path`, `Draw.fillPath` and `Draw.strokePath` take [PathGeometry](docs/controls/Path.md).
  Build it from points or convert SVG path data once with `stateui path import --file mark.d`.
  Extensions use `PathContract.geometry` in place of `PathContract.data`. Matching segments
  interpolate when the drawing changes. If you already compute each frame in an engine,
  use `.motionLaw(.none)` on the canvas to show those frames immediately.

The entries below come first for whoever moves over. The compiler names every place for most of them; the two
paragraphs here name those that build as they stand and change what runs.

An application's sources move for a key handler standing on the field it serves, where a view sits, where a text's
lines sit and a scroller's bars, each named by its axis, a close that may be refused (`WindowError.closeRefused`), a field's caret and
selection as one value and a complaint as a value; a layout's own
`.measure` is handed a height it was not handed before, so it builds as it stands and may measure otherwise; a list's
item opens on a desktop by one click, and a layout's view and a carousel's card once by a double-click, so an
application builds as it stands, opens a list's item sooner and a card no more than once.

A test's sources move for an act made by its name (`UserAction`) and the test window's two initializers - its
clock taken beside its motion law, its layout and scripted services, each optional, one configuration; an
action's uncaught error now fails its act and a drag of a carried value clicks nothing, so tests build as they
stand and some that passed in silence fail. A test can read a hidden or covered button but cannot click it.
A press cancelled by hiding its target no longer clicks on release. Check the reason with `TestFailure.code`.
A tap on a view that hears none reaches the view around it that hears taps, where it reached nothing before.
The test window answers a control’s `focus()` and `unfocus()` requests. Read the result with `hasFocus()`.

- **A control takes a `Label`: its words, its picture and where that stands, said together.** `Button`, `Toggle`, `Link`
  and `Menu` take a `label:` closure returning one, after what they are for; a control's own `content:` stands beside it.
  Words alone are said as before. `.icon(_:)` and the modifiers placing it leave the controls, placed on a bar too; a style and a state's setters
  say them for every control of a kind, `Style<Button>().iconSize(20)`.

  ```swift
  Button("Save") { save() }.icon("save.png").iconPosition(.top)                      // before
  Button(action: save) { Label("Save", icon: "save.png").iconSide(.top) }            // now

  Menu("More") { entries }.icon("more.png")                                          // before
  Menu {                                                                             // now
      entries
  } label: {
      Label("More", icon: "more.png")
  }
  ```

  A menu, a bar and what stands behind its overflow show the label and never make the content. A page's `.pageIcon(_:)`
  stands as it stood. [Words with a picture](docs/controls/Label.md)
- **A picker's words are its `label:`.** `Picker(items, selection: $x, caption: name)` is
  `Picker(items, selection: $x, label: name)`; a closure written after it, and none, stand as they stood. The closure
  answers a `String` or a `Label`, one of the two for the whole list.
- **A `Label` always says its picture, or that it has none.** `Label(item.title, icon: item.icon)` takes an optional
  picture as a model holds it, and `icon: nil` is the words alone, with no room, gap or alignment of a picture. A label
  written `icon: nil` keeps a style from giving its button or link one. Words that never have a picture are a `Text`.
- **A day and a time say they are in no zone.** Three types are renamed, with no alias left; the compiler names every
  place:

  | Before | Now |
  |---|---|
  | `CalendarDate` | `LocalDate` |
  | `ClockTime` | `LocalTime` |
  | `WallClock`, the type of `application.clock` | `SystemClock` |

  Their initializers, their texts and what a picker does with them stand as they stood. `TimeZoneName` keeps its name.
  [Portable calendar values](docs/concepts/dates-and-time.md#a-day-a-time-of-day-or-a-moment)
- **A key belongs to the field the user types into.** `.onKeyPressed` stands on `TextField`, `SearchField` and
  `TextEditor` alone and hears a key while the field holds the keyboard; a stack, a grid, a `Layout`, a list, a button
  and the other controls take none, and a key pressed while no field holds the keyboard reaches no view - it is a
  shortcut's. Move a handler from a stack onto the field inside it. A key of the whole window - Escape going back,
  F5 - is a shortcut of the button or menu entry doing it, a bare key too: `.keyboardShortcut(.escape, modifiers: [])`.
  `FocusElement` no longer wears `KeyboardElement`, so a helper generic over `T: FocusElement` that calls
  `.onKeyPressed` is generic over `T: TextInput` - or `KeyboardElement` - where the compiler names it.
  [A field's keys](docs/interface/keyboard.md#a-fields-keys)

- **Rectangle corners follow the reading direction.** On `Rectangle`, its style and `CornerRadius.corners`,
  replace `topLeft:topRight:bottomLeft:bottomRight:` with `topStart:topEnd:bottomStart:bottomEnd:`.
  Remove manual swaps in right-to-left layouts. A uniform radius stays the same.

- **Map locations.** Rename `Map.onLocationTapped` to `onLocationClicked`, including its `policy:`
  form. Map providers declare and raise `MapContract.locationClicked` in place of `locationTapped`.
  Marker selection and details still have their own events. `View.onTapped(count:)` keeps its name.

- **Text input selection.** `TextField`, `TextEditor` and `SearchField` in page content offer
  `onSelectionChanged` with a `TextSelection`, including its `policy:` form. Remove matching
  convenience extensions to use the library implementation. A local `TextInput` extension can shadow
  the library method even in generic code. A local `TextEditor` extension takes precedence on that
  concrete type. A programmatic selection sends no event.

- **Page search.** Replace `.titleView { SearchField($query) }` with
  `.toolbar { SearchField($query) }`. Use the binding for edits and `.onSubmitted` for submission.
  For custom controls, styling or selection, put the view in page content. Pages use `.pageTitle`
  for their title. The `TitleView` slot and `TitleViewContract` are removed.

- **Test window diagnostics.** A handler that throws in a test window records a `.handlerFailed`
  complaint. A page that fails during opening remains available for inspection. Use
  `checkForUnhandledErrors()` to assert that the page has no outstanding errors.

- **Toolbar text styles.** Replace `Style<ToolbarLabel>()` with `Style<Text>(.toolbarText)`
  for plain words and `Style<Label>(.toolbarLabel)` for words with an icon. Add `(.bottom)`
  or `(.top)` to either key to refine a single edge.

- **Offline reference.** `stateui explain TextEditor.selection` reads signatures, examples, tests and
  platform evidence from the project's resolved StateUI checkout. A name written for a type answers as
  that type: `stateui explain Style.controlState` as `Styling`, `VStack.alignment` as `Stack`. Use
  `--full` for the full page and `--format json` for tools. Maintainers run `stateui repo explain record`
  and `check`.

- **A list's item opens by a click.** `.onItemActivated` hears a click on every desktop host, where it
  heard a double-click on AppKit and GTK and on WinUI in a list that selects. A double-click opens the item
  once. Return opens the selected item of a list selecting one, on the Web too, whose list now takes the
  keyboard and moves its selection by the arrows. A list selecting many opens nothing by a click or Return.
  Applications build as they stand; a handler that expected a double-click now runs on the first click.

- **A layout's view and a carousel's card open once by a double-click.** `Layout.onItemActivated` and
  `CarouselView.onItemActivated` heard each click of a double-click on AppKit, GTK, WinUI and the Web; a quick run
  of clicks now opens once, at its first click, as a list's does. A tap on a phone or a tablet opens on
  every tap. Applications build as they stand; a handler a double-click ran twice now runs once. For a host: such a
  view wears `ViewContract.takesOneTapPerRun`, and the run its window counts in the host layer takes the rest away.

- **Picker selection.** A picker reflects the final value after a selection handler runs.
  Selecting a duplicate returns to the first matching position without a second event.

- **WinUI menus.** Choosing an item after a menu changes still targets the original command.
  A removed command cannot invoke its replacement.

- **Menus.** Move a `Menu`'s context menu into its entries or a nested `Menu`.
  A `Button` written inside a menu groups its main action, `.menu` and `.contextMenu` in one
  submenu. Empty groups add no separator. A button in page content keeps its usual gestures.

- **Where a text's lines sit is one modifier, a label for each axis.** `.textAlignment(horizontal:vertical:)` replaces
  `.horizontalTextAlignment(_:)` and `.verticalTextAlignment(_:)`: write `.textAlignment(horizontal: .end)` where
  `.horizontalTextAlignment(.end)` stood, `.textAlignment(vertical: .top)` where `.verticalTextAlignment(.start)` stood,
  `.bottom` for `.end`, and both in one call on a `Text`, a value or a state for each. Across, `TextAlignment` stays
  (`start`, `center`, `end`, also a stack's `.lineAlignment`); down, `VerticalTextAlignment` (`top`, `center`,
  `bottom`), on a `Text` and its style alone - a field's words take the width only. `Draw.text`'s `verticalAlignment`
  takes `VerticalTextAlignment`, `.top` where it is left out. `TextAlignmentElementContract.horizontalTextAlignment` and
  `TextContract.verticalTextAlignment` keep their names and their numbers.
  [Controls and input](docs/interface/controls-and-input.md)
- **Where a view sits is one modifier, a label for each axis.** `.alignment(horizontal:vertical:)` replaces
  `.horizontalAlignment(_:)` and `.verticalAlignment(_:)`, and `HorizontalAlignment` and `VerticalAlignment` replace
  `Alignment`: write `.alignment(horizontal: .end)` where `.horizontalAlignment(.end)` stood, `.alignment(vertical:
  .top)` where `.verticalAlignment(.start)` stood, `.alignment(vertical: .bottom)` for `.end`, and both in one call,
  `.alignment(horizontal: $side, vertical: .center)`, a value or a state for each. Across, `start`, `center`, `end`
  and `fill`, which follow the writing direction; down, `top`, `center`, `bottom`, `fill` and `firstBaseline`. A
  horizontal `.firstBaseline` stood as `.start`, and is written so. A label left out leaves its axis where it sits, and
  a style takes the values alike. A state of `Alignment` used on both axes becomes one state for each, or a conversion
  from one. `ViewContract.horizontalAlignment` and `.verticalAlignment` keep their names and their numbers.
  [Layout](docs/interface/layout.md)
- **A scroller's bars are named by their axis.** `.scrollIndicator(horizontal:vertical:)` replaces
  `.horizontalScrollIndicator(_:)` and `.verticalScrollIndicator(_:)`: write `.scrollIndicator(vertical: .never)` where
  `.verticalScrollIndicator(.never)` stood, and both bars in one call, `.scrollIndicator(horizontal: .visible,
  vertical: $shown)`, a value or a state for each. A label left out leaves its bar as it stands, and a style takes the
  values alike. `ScrollIndicatorVisibility` and the members `ScrollViewContract.horizontalScrollIndicator` and
  `.verticalScrollIndicator` stand as they were. [Scrolling](docs/interface/layout.md#scrolling)
- **`GalleryView` is `CarouselView`.** One card at a time, swiped through, now reads as what it does beside
  `ScrollView`, `ItemsView`, `TabView`, `SplitView` and `Layout`: rename `GalleryView` to `CarouselView` and
  `GalleryArrangement` to `CarouselLayout`. The initializers, `.layout(.wheel)`, `.fan`, `.row`, `.deck`,
  `.position(_:)`, `.onItemActivated` and every other modifier stand as they were. The run stops at the first and
  the last card; it does not wrap around. The Gallery's sample is `stateui-gallery://sample/carouselView`.
  [StateUI-authored layouts](docs/controls/CarouselView.md)
- **A custom layout is a `LayoutElement`; a padding is the layouts' own.** `LayoutElement` asks that a view's
  modifiers give the view back (`Modified == Self`) rather than that it be an `ElementView`, so `Layout` wears it:
  `.clipsContent`, `.letsInputThrough`, `.ignoresSafeArea`, `.onFocusWithinChanged`, a border and a style of its own
  now stand on it. `PaddingElement` is no longer part of `LayoutElement`: `Stack`, `ZStack`, `Grid` and
  `SplitView` take a padding as before, a `Layout` takes none - it stands its views from its own top left. An
  extension's element that arranges children names `ElementView` beside `LayoutElement`, and `PaddingElement` where
  it takes a padding; a helper writing `.padding` on `some LayoutElement` asks for `some LayoutElement &
  PaddingElement`. For a host, `LayoutElementContract` no longer wears `PaddingElementContract`; the four layouts'
  contracts wear it themselves. [Custom layout](docs/interface/custom-layout.md)
- **A test makes an act and never takes it apart.** `UserAction` is a value whose acts are its static members,
  where it was an enumeration: `perform(.activate)`, `.type("Ada")`, `.tap(count: 2)` and every other act are
  written as before, and two acts are still equal where they do the same. A `switch` over a `UserAction` needs a
  `default`, and an act carrying a value (`.type`, `.pressDown`, `.slide`) is no pattern in it - the compiler
  says so by "member 'type' expects argument of type 'String'" - while an act carrying none (`.lift`, `.submit`)
  still matches: a test that sorted acts keeps its own enumeration and makes the act from it. In return the
  window gains an act with no test changed.
  [Testing](docs/interface/testing.md)
- **A close may be refused.** `WindowError` gains `closeRefused`: `window.close()`, `scene.close()` and
  `application.closeWindow(_:)` throw it where a page of a window answers that the window stays open
  (`onWindowCloseRequested`), and then close nothing - of a group or a scene, not one window. A `switch` over
  `WindowError` with no `default` names the new case; an application that asks no page is thrown nothing new.
  Each of the three now waits for the pages' answer before it returns where a page is asked, and closes at once,
  as before, where none is.
  [Application and sessions](docs/interface/application-and-sessions.md#asking-before-a-window-closes)
- **A field's caret and selection are one value.** `cursorPosition(_:)` and `selectionLength(_:)` are gone, with
  `TextInputContract.cursorPosition` and `.selectionLength`: write `.selection(TextSelection(start: 2, count: 3))`
  where `.cursorPosition(2).selectionLength(3)` stood, `.selection(TextSelection(start: text.count))` for the caret
  after the words and `TextSelection(start: 0, count: .max)` to select the lot. A state bound by `.selection($x)` is
  a `TextSelection`, written back as the user moves the selection, where the two numbers were told nothing. An
  extension reading the members reads `TextInputContract.selection`.
  [Controls and input](docs/interface/controls-and-input.md)
- **A layout's own measure is handed the height the tree states.** In `.measure`, `context.proposal.height` is the
  layout's stated `height`, or the room of the `ZStack` it stands in where that height is known, on every
  platform; it was always nil. Code written `proposal.height ?? 48` now takes the whole known room there: write
  `min(48, proposal.height ?? 48)` where forty-eight points within the room were meant. Where a toolkit decides the
  height - a column's share, a row's line, a scroller's axis, a page's room - it is nil as before, and a view's own
  `sizeThatFits(width:height:)` answers as before. On the Web `proposal.width` is the width the browser laid the
  layout out to, where it was always nil: a layout taller in a narrower room now stands so there too, and a branch
  written `if let width = proposal.width` now runs. The first ask, before the page is laid out, still hands none.
  [A layout that measures](docs/interface/custom-layout.md#a-layout-that-measures)
- **A complaint is a value with a code.** `Complaints.route(to:)` hands its closure a `Complaint` - `message`, the
  words, and `code`, a `Complaint.Code` naming the complaint (`.repeatedIdentity`, `.supersededRun`, `.elementGone`,
  `.unsupportedContext` for what a context leaves out; nil where the library has given it none yet) - where it handed the words as a `String`. A route that interpolates
  what it hears builds as before and now prints the code in brackets before the words; one that keeps or hands on
  the words writes `complaint.message` where the compiler says "cannot convert value of type 'Complaint' to
  expected argument type 'String'", and a function of a `String` passed as the route is wrapped,
  `Complaints.route { log($0.message) }`. A test asks for the code, `complaint.code == .repeatedIdentity`, where it
  matched the words; the words may be mended between versions, the code stays. The host's log writes the code
  before the words too.
  [Complaints](docs/interface/composition-and-identity.md#complaints)
- **An action's uncaught error fails the act that ran it.** In a test's window an error that an action throws and
  nobody catches now fails its act - `perform(_:)`, or the `flush()` or the clock's advance after a `send(_:)` - as
  a `TestFailure` saying the error, once; the act returned as though nothing had happened. A handler the action's
  write raised counts as the action's. A dialog asked in a test's window (`confirm`, an alert) that its configuration
  does not answer (`TestResponses`) throws in its action, so such an act fails too, naming the act asked for; a
  script's mismatch and the action's own error fail the act together, in one failure. Where a test means the
  error, expect it - `do { try await button.perform(.activate) } catch let failure as TestFailure { … }`; where
  the action is to go on, catch the error in the action. What the page does by itself - as it appears, in its own
  service, as it leaves - fails no act, as before.
  [Testing](docs/interface/testing.md)
- **A drag of a carried value clicks nothing in a test.** A press dragged on a view with `dragValue(_:in:)` and
  let go clicked the view. In a window made with no layout the drag is now refused, saying that the window lays no
  view out, and the press ends there; a press let go where it went down is still the click. Write `.activate`
  where a test means the click. A window made with a `TestLayout` measures its views and carries the drag to its
  surface (`TestElement.drag(to:at:)`), which says whether it was delivered or cancelled.
  [Testing](docs/interface/testing.md)
- **A test's window is made with or without its configuration.** `TestWindow(motionLaw:clock:_:)` makes a window
  with no layout and no scripted services, `TestWindow(configuration:motionLaw:clock:_:)` one measured by a
  `TestLayout` and answered by `TestResponses`. `clock` is new, left out where the window runs its frames itself;
  0.8.6's `TestWindow(motion: .none) { … }` is written `TestWindow(motionLaw: .none) { … }`, and `TestWindow { … }`
  as before. A reference by its full name, 0.8.6's `TestWindow.init(motion:_:)`, is written
  `TestWindow.init(motionLaw:clock:_:)`. What the library
  comes to offer arrives as a parameter with a default, so a call keeps building; a function's full name is no
  part of that promise.
  [Testing](docs/interface/testing.md)
<!-- stateui-rename PlacementLayout Layout -->
<!-- stateui-rename MotionLayout Layout -->
- **Build a custom layout with `Layout`.** Rename the `Layout` protocol in generic constraints,
  extensions and conformances to `LayoutElement` first. Then change `PlacementLayout` (or `MotionLayout`)
  to `Layout`. Its initializers, `placements:` closure and `.measure` work as before.
  In extensions and hosts, the tier is now `LayoutElementContract`. The custom layout's element is
  `LayoutContract` with node type `"Layout"`.
  [Choosing a layout](docs/interface/layout.md) · [Custom layout](docs/interface/custom-layout.md)

- **A bar's look is written for what stands there.** The look of every action on a bar - a button, a menu, a
  link or a picker - is `Style<Button>(.toolbarButton)`, where it was `Style<ToolbarButton>()`, and of every group
  `Style<ToolbarGroup>(.toolbarGroup)`, where it was `Style<ToolbarGroup>()`; `.toolbarButton(.bottom)` and
  `.toolbarGroup(.bottom)` say what changes at the page's foot, standing over them member by member. A placed
  button's or menu's key is a key of `Button`, a placed link's a key of `Link`, where each was a
  `StyleKey<ToolbarButton>`, and a key said before an action's place names its look on the bar, where the bar left
  it out. The look of every setting on a bar is `Style<Toggle>(.toolbarToggle)`, where it was
  `Style<ToolbarToggle>()`, refined by `.toolbarToggle(.bottom)`; a placed toggle's key is a key of `Toggle`, and a
  toggle's own states stand on the bar, where the bar left them out. The bar's own buttons wear the look of their
  bar's edge.
  [Navigation and presentation](docs/interface/navigation-and-presentation.md)
- **One word says how rows show at an edge.** Replace `.barScrollEdge(x)` on a stack, tabs or a sidebar view with
  `.scrollEdge(x)`, or `.scrollEdge(x, at: .top)` for the bar at the top alone; it takes a state as it did. The word
  stands on any view and the nearest one around the rows says it, so a page's content may say its own, and it serves
  the bars and every inset. `BarElementContract.barScrollEdge` is gone.
  [Insets and scroll edges](docs/interface/layout.md#insets-and-scroll-edges)
- **A row of dots hides a single item by `.hidesForSingleItem(_:)`,** where it was `.hidesForSinglePage(_:)`: the
  row of one item is hidden, counted among the items, so twelve items under `.maximumVisible(1)` still show their
  one dot.
- **A gallery's cards take their body as a layout's children do.** `CarouselView.itemBody(_:)` is
  `.layoutBodies(_:)`, the body every card is, as `layoutBodies(_:)` gives every child of a stack or a custom layout;
  a card saying its own `.layoutBody(_:)` keeps it, and `.layoutBody(_:)` on the gallery stays the gallery's own.
  Write `.layoutBodies(.followsLayout(…))` where `.itemBody(…)` stood.
- **Where a picture stands beside words is a tier of its own.** `ButtonContract.iconSide`, `.iconSpacing` and
  `.iconSize` are `IconPlacementElementContract`'s, the tier `IconPlacementElement` a button wears. Code reading the members by their contract names
  them by the tier's.
- **A choice's list and selection are a tier's.** `options`, `selectedIndex` and `selectedIndexChanged` belong to
  `ChoiceElementContract`, which `PickerContract` wears, where they were `PickerContract`'s own: an extension reading
  them writes `ChoiceElementContract.options`. A host's verdicts for them stand in the `ChoiceElement` family.
- **A context leaves out what it cannot draw, and the command stays.** A `Button` written in a menu with a window's
  role (`.primary`, `.cancel`) is the menu's command, the role left out by name, where it stood in no menu; on a bar a window's role is left out the same way. A context menu on a toggle, a
  submenu or a bar's words is left out by name, and so is being enabled on a bar's words. A bar's words carry their
  name for automation, `.accessibilityIdentifier`, as its buttons do - `ToolbarLabelContract` wears
  `AutomationElementContract` - where it kept them off the bar. Only what would silently break still keeps a view
  out: a handle, a handler of an event the context does not raise, a sheet. Being shown from a state,
  `.isVisible($x)`, is carried into a menu and onto a bar - an entry, a line, a submenu, an item and its group of
  its own come and go with the state, the menu or the bar described again alone - where it kept them out. So do
  `.onCreated`, `.onDestroying` and `.onChanged`, which run for the entry or the item as for any view, and
  `.onControlStateChanged` on a bar's action, which is in the states it hears.
- **A split's sizes are given by name.** `SplitView(.horizontal, layout: $split) { … }` replaces
  `SplitView(.horizontal, $split) { … }`: the state of a `SplitViewLayout` the split shows and writes is its
  `layout:`.
- **A map's imagery and a marker's role are named by what they are.** `Map(…).imagery(.satellite)` with a
  `MapImagery` replaces `.kind(_:)` and `MapKind`, and `MapMarker(…).role(.place)` with a `MapMarkerRole`
  replaces `.kind(_:)` and `MarkerKind`: a kind names a control's form, and neither is one. A marker's words are
  `TextElementContract.text`, as every element's words are, where they were `MapMarkerContract.title` - a host's or a
  head's map reads `child.value(TextElementContract.text)`, `MapContract.imagery` and `MapMarkerContract.role`.
- **A command's role is a button's.** `.role(.destructive)` in a menu and on a bar is a `ButtonRole`, as it is on a page, on
  a `Button` and on an extension's own `ActionElement`, where it was an `ActionRole`; that one is a host's alone.
- **A setting in a menu and on a bar is a `Toggle`.** `Toggle("Ruler", isOn: $ruler)` written in a menu is its
  checked entry and written on a bar its two-state item - its picture, keys and look carried there - where it was
  `MenuToggle(…)` or `ToolbarToggle(…)`: those are the entry and the item a toggle becomes, made by the hosts, and
  their initializers and the builders' overloads taking them are a host's (`@_spi(Host)`).
- **A setting's picture is its label's, and so is another for off.** A label that reads the state says one for each:
  `Toggle(isOn: $shows) { Label("Inspector", icon: shows ? "sidebar_filled.png" : "sidebar.png") }`, where a bar's was
  `.icon("sidebar.png", on: "sidebar_filled.png")`. A toggle's button, a bar's item and a menu's entry show it, where the
  platform's menus draw pictures; a switch or a check box among views shows its words alone. A bar marks a setting that is
  on whatever its picture, but for Android's, which shows it by the picture alone. `ToolbarToggleContract.onIcon` is gone:
  `icon` is the one picture a host is handed.
- **Which of a button's words and picture show is one choice, `shows`.** `.shows(.iconOnly)` replaces
  `.showsText(false)` and `.shows(.textAndIcon)` `.showsText(true)`; `.shows(.textOnly)` shows the words alone, its
  picture left out, and `.shows(.automatic)` is what saying nothing does - a button's words beside its picture, a
  bar's item's picture alone. It takes a state, `.shows($shown)`, of a `TextAndIconShown`. Words out of sight still
  name the button to assistive technology. [Images and media providers](docs/controls/Image.md)
- **What an element cannot be without stands in its initializer.** A `Button` is made of its words and its action,
  `Button("Save") { save() }`, where it was `Button("Save").onClicked { save() }`: an action that awaits names its
  gate there, `Button("Load", policy: .ignoreWhileRunning) { … }` or `Button("Save", policy: .through(saving)) { … }`, words from
  a state are `Button($title) { … }`, and a function is `Button("Save", action: save)`. A `Button` takes no
  `.onClicked` - a link keeps it, hearing that it was chosen - and `Button()` is gone, as is a button with nothing
  to do: a picture alone is its words with `.shows(.iconOnly)`, which still name it to assistive technology, and a
  button that only opens a menu is a `Menu`. A button's `.menu { … }` stands beside its action, an arrow of its
  own, and a menu the user asks for away from its click - a held press, the other mouse button - is its
  `.contextMenu { … }`, beside a split's menu too and on a bar its held menu; `.menu(.held)`, `.menu(.split)`
  and `ButtonMenuKind` are gone. Only a `Menu`'s click opens a menu: how a menu opens is what the patch says,
  never whether a click is heard, so a host reads `ButtonMenuElementContract.menuOpening` as the hosts'
  `MenuOpening`. A `ToolbarGroup` is made of its items,
  `ToolbarGroup { Button("Bold"); Button("Italic") }`: `ToolbarGroup()` is gone. A map's marker is given its words
  where it is made, `MapMarker("Royal Castle", at: location)`, where it was `MapMarker(at: location).title("Royal
  Castle")`; `MapMarker(at:)` is a pin with no words, and `.subtitle` stays. A row of dots is made of how many there
  are and which one is current, each a value or a state: `PositionDots(count: 4, position: step)` and
  `PositionDots(cards, position: $shown) { _ in … }`; `PositionDots()` is gone, and the row's count and position are
  no longer modifiers, so a count can no longer stand beside the items that give it. A text of runs is made of them,
  `Text { TextSpan("let ").textColor(.purple); TextSpan("x") }`, where it was `Text().spans { … }`: a text is its
  words or its runs, never both, so one text no longer shows words on a bar and runs on a page, and a text of runs
  on a bar shows nothing, which is said. A button whose click only opens a menu is a `Menu`, in content and on a bar
  alike: `Menu("Sort") { Button("By name") { … } }`, where it was `Button("Sort").menu { … }`;
  a `Label` in its `label:` gives it a picture - beside a submenu's words too, where the platform's menus
  draw pictures; a menu on the menu bar shows its words alone - and `Menu($title) { … }` its words from a state; being
  enabled from a state, `.isEnabled($canMove)`, holds a submenu out of reach as it changes. A menu on a page wears a
  button's style, by a key of `Button`. A `Menu` takes no `.onClicked`, no `.menu` and no role: a button with an
  action of its own and a menu beside it is a `Button` given a `.menu`.
  [Toolbars](docs/interface/toolbars-and-menus.md#toolbars) ·
  [Maps](docs/controls/Map.md#where-the-user-is) · [A place in a sequence](docs/controls/PositionDots.md) ·
  [Text display](docs/controls/Text.md)

- **The debug inspector is reached through the window.** `@Environment(\.window)` gives `window.debugInspector`,
  where the inspector shows, and `window.toggleDebugInspector()`, what an ⓘ does: an application's own ⓘ is a
  `Button`, worded and drawn as it says, on a page's bar or anywhere a view goes -
  `Button("ⓘ") { window.toggleDebugInspector() }`. `DebugInspectorButton` and `ToolbarButton.debugInspector` are
  gone. [Inspector](docs/design/views/inspector.md)

- **A page leaves in two phases.** `.onNavigatingFrom` is gone: it ran in the turn `.onDisappearing` does, and held no
  move back. Write `.onDisappearing` for a page going out of sight, whatever hides it, and `.onNavigatedFrom` for one
  a navigation move left. A page asked before its window closes answers `.onWindowCloseRequested`. In the contracts
  `PageContract.navigatingFrom` goes with it.
  [What a view says of its page](docs/interface/navigation-and-presentation.md#what-a-view-says-of-its-page)

- **A shared gate is a policy.** Every event modifier's `gate:` form is its `policy:` form:
  `.onTapped(gate: saving) { … }` is `.onTapped(policy: .through(saving)) { … }`, and
  `Button("Save").onClicked(gate: saving) { … }` is `Button("Save", policy: .through(saving)) { … }`. An event is heard
  plainly or with a policy, and `.through(_:)` passes it through a `Gate` shared with other handlers and tasks.
  `Task(gate:)` stays. [Handlers that await](docs/interface/concurrency.md)

- **An item given its place on a bar is `Placed<Item>`.** `.placement(_:at:order:)` and `.hidesWithSidebar(_:)` stand
  once, on `ToolbarItem` - which a `Button`, a `Link`, a `Menu`, a `Picker`, a `Toggle`, a `Text`, a `Label` and an
  extension's own item whose node is a bar's element are - and give the item with its place, which takes what the item takes in any order: its
  words, picture, keys, look and handlers read the same said before the place or after. A function answering a placed
  `ToolbarButton` answers a `Placed<Button>`. What a view alone takes - a gesture, a handle, a page's
  furniture - is said before the place, and only a bar takes a placed item. `ToolbarButton`, `ToolbarToggle` and
  `ToolbarLabel` are a host's (`@_spi(Host)`).
  [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)

- **An action on a bar is a `Button`.** `ToolbarButton("Save").onClicked { save() }` is `Button("Save") { save() }`
  written in a bar's builder, or in a group there: its words and being enabled, each from a state too, its
  picture, its shortcut, its own menu - a split Save keeps its click and its menu - its look and the states it is in go
  with it, and `.role(.destructive)` stays destructive. What a view alone takes - a gesture, a handle, a page's
  furniture - is said before its place, and no stack takes a placed one. A handle or neither words nor a picture keep it
  off the bar; a window's role and a width are left out by name, the button staying. `ToolbarButton` stays the element a
  host is handed, made by a host or a conformance case alone.
  [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)

- **A command in a menu is a `Button`.** `MenuItem("Save").onClicked { save() }` is `Button("Save") { save() }`
  written in the menu - a menu bar's, a submenu, a context menu, a button's menu: its words and being enabled, each
  from a state too (`.isEnabled($canSave)`), its picture, its shortcut and its action with its gate go with it,
  and `.role(.destructive)` stays destructive. A window's role is left out by name and the command stays; no words
  keep it out, said so. One with a menu of its own or a context menu opens a submenu: its action first, each menu's
  visible entries after a separator. A list of submenus, `[Menu]`, stands as written. `MenuItem` stays the element a host is handed, made by a
  host or a conformance case alone.
  [Menu bars and context menus](docs/interface/toolbars-and-menus.md#menu-bars-and-context-menus)

- **An on/off setting is a `Toggle`.** `Switch("Wi-Fi", isOn: $wifi)` is `Toggle("Wi-Fi", isOn:
  $wifi).kind(.switch)` and `CheckBox("I agree", isOn: $agreed)` is `Toggle("I agree", isOn:
  $agreed).kind(.checkbox)`; unsaid, a toggle is the form the platform gives a setting - the check box on the Mac and
  the Web, the switch on iOS, Android, Windows and GNOME. Another kind makes the toggle anew, keeping its state and
  its words. Every initializer and modifier stays as it was, `Style<Toggle>().controlState(.on)` and `.off` included;
  `Style<Switch>` and `Style<CheckBox>` are one `Style<Toggle>`, which reaches every form, so a look for one form
  alone is a keyed style, `StyleKey<Toggle>`, its toggles wear; a member one form does not take is marked so in the
  toggle's page of the control dictionary. A host registers `ToggleContract` and makes the control
  `ToggleForm(made:platform:)` says. `Switch`, `CheckBox`, `SwitchContract` and `CheckBoxContract` are gone. [Choices
  and ranges](docs/interface/controls-and-input.md#a-picker-or-tabs)

- **An act goes through a control's handle.** `@Aim(TextField.self) private var field` and `.aim(field)` are
  `@State private var field = Control<TextField>()` and `.control(field)`. The acts keep their names -
  `field.focus()`, `browser.goBack()`, `list.scroll(to:)`, `map.show(_:)`, `panel.presentationChange { ... }`,
  `panel.presentationSample()` - and an application's own are written in
  `extension Control where Target == RatingBar`, where they were in `extension Aim`. A handle is an object a state
  keeps: a view hands it to a child as a plain property, a model keeps it beside its state, and writing another handle
  into the state pins that one. What an act answers changed with it:
  - a handle on no view throws `StateUIError.controlOnNoView` and one on several views `.controlOnSeveralViews`, where
    they were `.aimOnNoView` and `.aimOnTwoViews`; several views wearing one handle are said once, as they are shown;
  - a handle whose view left is on no view, where an aim reached whatever view of the same name stood in its place
    since;
  - `Control.call` refuses an act the control standing there does not take, `.notAnAct(act:control:)`, before
    anything is sent, where `Aim.call` sent it;
  - an act is for the view its caller saw: a view a later render made in the same place fails the call as
    `.notPerformed`.

  In a test, `TestWindow.element(_:)` takes the handle. `Aim`, `.aim(_:)` and `ItemsView.aim(_:)` are gone.

- **A view written in place is a `ViewScope`.** `Group { ... }` is `ViewScope { ... }`: the same view with no
  element and no layout of its own, holding one view. What is written on it to last - `.onChanged`, `.onCreated`
  and `.onDestroying`, `.sheet`, `.popover` - stays as the `if/else` it holds shows another branch, and what is
  about a look stands on the view shown. `Group` is gone.

- **A menu's line is a `Separator`.** `MenuSeparator()` is `Separator()`, the view that draws a line across a
  stack: among a menu's entries - in a menu, a submenu, a context menu and a button's menu - it is the menu's own
  line. It keeps its `.id(_:)`; anything else written on it is about a stack's line and is left out of a menu,
  which StateUI says once. A style of `Separator` reaches the lines of stacks alone. The element a menu's line is
  described as keeps its name, `MenuSeparatorContract`, and so does its page in the control dictionary.
  `MenuSeparator` is gone.

- **Words on a bar are a `Text`, and words with a picture a `Label`.** `ToolbarLabel("3 items")` is
  `Text("3 items")`, written in `.toolbar { }` or a `ToolbarGroup` as before, and
  `ToolbarLabel("3 items").icon("box.png")` is `Label("3 items", icon: "box.png")`. A bar's `Text` keeps its words, its `.id(_:)` and the look a bar's item wears - the
  words' color and font, a background, a border, padding - shown where StateUI draws the bar, the Web's, and left
  to the platform's own look elsewhere, as a bar's buttons are; `Style<Text>(.toolbarText)` styles it - and
  `Style<Label>(.toolbarLabel)` words with a picture - while a plain style of `Text` reaches no bar. What a bar cannot
  show - a line limit, a look from a state, being enabled - is left out, and what no bar honors - a handler, a handle -
  keeps the words off the bar; StateUI names each. `Text($status)` on a bar is read from its state as the bar is
  described: a write changes the bar's words without building the page again. The element words on a bar are
  described as keeps its name, `ToolbarLabelContract`, and so does its page in the control dictionary.

- **A field's clear button is the tier both fields wear.** `TextFieldContract.showsClearButton` is
  `TextFieldElementContract.showsClearButton`, the member of the tier a `TextField` and a `SearchField` both wear, and
  the modifier comes from the `TextFieldElement` protocol, where it came from `TextFieldProperties`. A `SearchField`
  takes `.showsClearButton(_:)` from a value or a state, as a `TextField` does: the button follows the search field's
  own on the Mac and iOS, and where the platform's search field always shows its own or has none, the control
  dictionary says so. Only a `TextField` hides its words: `.isPassword(_:)` stays its own.

- **The adaptive sidebar is a `SidebarView`.** Write
  `SidebarView { Folders() } detail: { Inbox() }`. The sidebar can sit beside
  its detail or overlay it. Existing `.showsSidebar` bindings, page bars
  and sidebar placement keep their behavior. Rename explicit `SplitPane`
  annotations to `SidebarViewPane`.

- **One stack takes either axis.** Use `Stack(.horizontal) { … }` or
  `Stack(.vertical) { … }`. The short forms `HStack { … }` and
  `VStack { … }` return the same type. Change generic constraints on
  the former `Stack` protocol to `StackElement`. Target `Style<Stack>`
  and `StyleKey<Stack>`; use `Style<Stack>(orientation: .horizontal)`
  for a style that applies only to rows. For extensions, `HStackContract`
  and `VStackContract` become `StackContract`. The former tier named
  `StackContract` becomes `StackElementContract`. Use `StackProperties`
  for `HStackProperties`. The former `LayoutContract` tier becomes
  `LayoutElementContract` with safe area members on `SafeAreaElementContract`.
  `MotionLayoutContract` becomes the element's `LayoutContract`.
  Replace `MotionLayout.Modified` and `GalleryView.Modified` with
  `Layout.Modified` and `CarouselView.Modified` for the corresponding types.
- **A wrapped stack inherits its spacing between lines.** Replace stack
  `.rowSpacing(x)` with `.lineSpacing(x)`. To keep adjacent lines touching
  when children have a gap, write `.lineSpacing(0)`. Grid row and column
  spacing keep their meanings.

- **A member's value is a `MemberValue`.** `PropValue` - the value of a property, an event's payload, an act's
  argument and a kept value alike - is `MemberValue`, and a type the host carries says it with `memberValue` and
  `init?(memberValue:)`, where it said `propValue` and `init?(propValue:)`, and a list's own encoding is
  `static func memberValue(of:)`, where it was `static func propValue(of:)`, and a list read back takes a
  `MemberValue` - `static func list(from:)`. Rename them all: a list encoder left under its old name still
  compiles, and the list crosses as the default's `.values(…)` instead.

  ```swift
  // before
  extension Temperature: HostRepresentable {
      var propValue: PropValue { .number(celsius) }
      init?(propValue: PropValue) { … }
      static func propValue(of list: [Temperature]) -> PropValue { .numbers(list.map(\.celsius)) }
      static func list(from value: PropValue) -> [Temperature]? { … }
  }

  // now
  extension Temperature: HostRepresentable {
      var memberValue: MemberValue { .number(celsius) }
      init?(memberValue: MemberValue) {
          guard case .number(let celsius) = memberValue else { return nil }
          self.celsius = celsius
      }
      static func memberValue(of list: [Temperature]) -> MemberValue { .numbers(list.map(\.celsius)) }
      static func list(from value: MemberValue) -> [Temperature]? {
          guard case .numbers(let all) = value else { return nil }
          return all.map { Temperature(celsius: $0) }
      }
  }
  ```
- **A value's protocols say what carries it.** `Walked` is `ChannelValue`, a value a channel can carry;
  `StateValue` is `CarriedValue` and `StateCarried` is `CarriedForm`, so a type of the application's own declares
  `extension Temperature: ChannelValue {}`. `Binding.multi` answers `ConversionSources`, where it answered a
  `MultiBinding`. Rename the conformances; nothing else changes.
- **A control's states are `ControlState`.** `VisualState<Target>` is `ControlState<Target>`, `.visualState(_:)` and
  `.visualState(_:_:)` are `.controlState(_:)` and `.controlState(_:_:)`, `.onVisualStateChanged` is
  `.onControlStateChanged` with the same filter and `policy:`, and a style's scope `StyleScope.VisualState`
  is `StyleScope.InControlState`; `.pointerOver` is `.hovered`, its name `"Hovered"`, the events it follows still
  `pointerEntered` and `pointerExited`. What the states are and how they hold is unchanged: rename the calls. A
  state that sets nothing, or one only `.onControlStateChanged` names, never changes the look: Normal's values
  show while no state with values holds.
- **A state's value is where it is going; the host shows it on a channel, and `$x.journey` is gone.** The state is the
  destination. Where it stands, how fast and its movement are the channel's, which stands while something consumes
  the state - a view showing it, an engine or a reading sampling it, a hand moving it: `$x.motionChannel` is nil
  until then, and taking it starts nothing. `journey.move(to:)` is `try $x.motionChannel?.move(to:)`,
  `journey.stop()` is `try $x.motionChannel?.stop()`, and `journey.snap(to:)` is a movement under `.none` - or,
  where nothing consumes the state, an assignment. Where the value stands is handed to an
  engine, `.engine(sampling: $x) { cycle, sample in ... }`, as a `MotionSample` - its `value`, the `destination` the
  host is taking it to, its `velocity` and the frame's `time`, all of one frame - and `sample.reach(_:)` is what
  `journey.reach(_:)` was, but optional: it answers nil for `.inherited`, which names no law a sample knows, so code
  that relied on the inherited law names one - `sample.reach(.spring())`. What one view shows of a property is read by
  its key, `.samples(\.opacity) { ... }`. A body no longer reads where a value stands:
  ```swift
  // before
  Text("\(Int($fade.journey.value * 100))%")

  // now
  Text($caption)
      .engine(sampling: $fade) { _, fade in
          caption = "\(Int(fade.value * 100))%"
          return .wait
      }
  ```
- **A movement answers a `MotionRun`, which ends one way.** `Arrival` and `arrived() -> Bool` are gone. A channel's
  `move(to:)` answers a `MotionRun`, and `try await run.result()` a `MotionResult`: `.reached` as the value
  stands at its destination - having traveled there, or put there at once - `.superseded` by a newer destination or the
  user's hand, `.stopped`, `.detached` as the state's last consumer went, or
  `.notStarted(reason)` where no movement was made: a channel kept past its last consumer (`.noConsumer` - nothing is
  written), a destination its validator refused, a conversion with no way back, an engine's state given a law that
  animates (`.none` lands it at once), laws that disagree. `run.resultSoFar` reads the same without waiting.
  `try await $x.journey.move(to: 1).arrived()` becomes `try await $x.motionChannel?.move(to: 1).result()`; code that
  tested the `Bool` asks `result == .reached`.
- **A state travels under the law declared for its binding, whichever control shows it.** A write that names no
  motion animates under the law a view declares for the binding - `.motionLaw(law, for: $x)`, on any view that
  stands while it should hold - else the application's, else the library's standard one. The `.motionLaw(_:)` of a
  control showing the state no longer decides it: two controls showing one state travel alike whichever was built
  first. An element's `.motionLaw(_:)` animates its own described properties as before. A law that should change is
  declared from ordinary state: `.motionLaw(slow ? a : b, for: $x)`. Two views declaring different laws for one
  state disagree: its writes land at once and a movement of it is refused, which is said - a movement under `.none`,
  which lands, alone goes through.
- **A conversion works out a destination from destinations.** `$x.convert { ... }` and
  `.multi($a, $b).convert { ... }` give the result's destination from their sources' destinations and nothing else;
  a control showing the result animates it under the law declared for the result - `.motionLaw(_:for: result)` -
  and never under a source's. `Journey.convert` and `Binding.multi` over journeys are gone: what must follow a value
  frame by frame as it moves is an engine sampling it and writing a state, as above. The way back runs when the
  result itself is written - by the user through a control, or by the program - and never on a frame of the
  result's animation, so a rounded result no longer rounds its source while it travels. A conversion with no `back:`
  is read-only: a write to it is refused and said, and a movement of it answers `.notStarted(.readOnlyConversion)`. A
  program's write to a result is one the conversion gives back unchanged, or it is refused. A conversion's closures
  read only the states they are handed and write none.
- **An animated state crosses to an application's control as `.animated`.** `StatePassage.journey` is
  `StatePassage.animated`: `setValue(RatingBarContract.rating, on: state, as: .animated)`. The host animates the
  property on the state's channel, and what the native control reports lands on the state as the user's before its
  event is raised, so an event handler that wrote the reported value back - `rating.journey.snap(to: $0)` - goes.
- **A view's frame is read by its key.** `.frame(into:)` is gone. A view's two rectangles are properties it
  shows, read like any other: `\.layoutFrame` is where its layout puts it, `\.presentationFrame` the rectangle around
  what is drawn of it, and `\.layoutFrame.width` - `x`, `y`, `width`, `height` - one number, delivered as that
  number changes. A reading is handed where the view stands as it begins, takes a cadence, and is delivered as the
  platform's layout pass ends or once the frame showing it is shown.

  ```swift
  // before
  Grid { tiles }
      .frame(into: $room)

  // now
  Grid { tiles }
      .samples(\.layoutFrame, into: $room)
  ```

  A host built on `StateUIHost` answers `NativeElement.viewFrameReadersChanged()` with what it does as a patch is in:
  it follows its view while the tree reads where it stands. Its `standingValue(_:)` says where a scroller stands
  within its reach and what a slider and a stepper show, which a reading of them delivers.
- **A frame has one reading.** `.onFrameChanged` is gone. Write `.samples(\.layoutFrame) { … }` for it,
  `.samples(\.layoutFrame[in: .global]) { … }` for `in: .global`, and `\.layoutFrame.width` where one number is needed.
  For a handler that awaits, read the frame into a state and write `.onChanged(state, policy:)` on it. In the
  contracts `ViewContract.frameChanged` is gone, and `ViewContract.layoutFrame` holds the report's eight numbers.
- **A geometry reader is handed `ViewGeometry`.** Its content took a `Rect`: `rect.width` is `geometry.size.width`, and
  `rect.x` is `geometry.frame.x`. `GeometryReader(in: .global) { rect in … }` is
  `GeometryReader { geometry in … }` reading `geometry.frame(in: .global)` where it needs it. The content is built again
  only for what it reads.
- **A list takes its layout as a layout.** `ItemsView(…).itemsLayout(layout)` is `ItemsView(…).layout(layout)`.
- **A reading reads what a view shows, by its key.** `.samples($fade, into: $shown, cadence)` becomes
  `.samples(\.opacity, into: $shown, cadence)` on the view that shows `fade`, or `.samples(\.opacity) { ... }`. It
  is taken once the frame showing it is shown, so its pace is counted in the time the host animates by, and the
  last value of a movement always arrives.
- **An engine that animates a state is mounted for it.** A plain `@State` is animated by
  `.engine(animating: $x) { cycle, motion in ... }` while its view stands: `motion.value`, `motion.destination` and
  `motion.velocity` are where it stands, `motion.update(value:velocity:)` shows a frame and `motion.finish()` lands it
  and ends the movements waiting on it. An engine that wrote `journey.value` and `journey.velocity` under
  `.engine(tracking:)` moves there. A state has one animator: two, or one beside a `.motionLaw(_:for:)` of the state,
  disagree - none animates, writes land at once, a movement is refused `.notStarted(.conflictingDeclarations)` and
  both places are said. `move(to:_:)` with an animating motion of its own is refused on such a state as
  `.notStarted(.incompatibleAnimator)`; under `.none` it puts the state at its destination at once, and under
  `.inherited`, or `move(to:)`, it hands the destination to the engine. Its view gone, the movements handed to it end
  `.detached` and the state is the host's to move again. `@State(animatedBy: .engine)` and `AnimationOwner` are gone:
  drop `animatedBy:` from the declaration. No hand moves a state an engine animates: an `.interaction` naming it moves
  the program's other states and is said once, and an engine mounted while a hand holds the state takes it, a movement
  waiting for the hand ending `.superseded`. `.engine(following:)` and `.engine(tracking:)` wake an engine as a state
  they name is written; `.engine(sampling: $x, $y)` on every frame a sample of a state it names changes, handed the
  samples of that frame. The speed an engine reads and gives is its value's `Velocity`, a type `ChannelValue` names:
  signed amounts a second, one for each lane. A number's is a `Double`, a point's a `Point`, a rectangle's a `Rect`
  and insets' are `Insets`; a color's is `[Double]` - red, green, blue, alpha, so `[2, -2, 0, 0]` - where
  `journey.velocity` was a `Color`, which holds no channel below nought and read a falling one back standing still. An
  application's own `ChannelValue` type has `[Double]` too unless it names another with `velocity(lanes:)` and
  `velocityLanes(_:)`. A speed of another count than the value's lanes, or of a number that is none, is refused and
  said.
- **A spring's numbers are held alike wherever one runs.** A motion's and a layout body's spring take the same
  floors - a response to the millisecond and at least 1, a damping of at least 0.05 - so a layout body's damping
  below 0.05 is 0.05, as a motion's always was.
- **A custom layout's views are bodies it names.** `LayoutDynamics` and `.dynamics(_:)` are gone:
  `.dynamics(.spring(response:damping:))` is `.layoutBodies(.onChange(response:damping:))`, and
  `.dynamics(.none)` is `.layoutBodies(.none)`. `LayoutBody` has three values - `.none`, the view at its place at
  once; `.onChange(response:damping:)`, a spring answering a change of the layout, which every view is unless said;
  and `.followsLayout(response:damping:)`, which lags behind a moving place too - and a view's own
  `.layoutBody(_:)` wins over its
  layout's: a view saying `.followsLayout` in a layout of `.none` now moves, where it stood still before.
- **A custom layout's parameters travel under the law declared for them.** `.parameterMotion(_:)` is gone: declare
  the law for the parameters' binding, `.motionLaw(.spring(response: .milliseconds(240)), for: $turn)`, from ordinary
  state where it should change. A hand let go short of a rest comes onto it under the same law.
- **What the hand moves is one declaration, `.interaction(_:)`.** A custom layout's `.axis(_:input:range:keyframes:
  snaps:periodic:)` no longer says the hand: an `Interaction` names the state and the input - for parameters of
  several axes, the field of that axis (`.value($orbit.turn, gesture: ...)`), else the state itself - and says the
  rest - `.interaction(.value($turn, gesture: .translation(.horizontal, unit: .frontItem))
  .reversed(true).range(0...6).snaps(.every(1)))`. Several axes moved at once are `Interaction.simultaneous([...])`;
  an interaction said again takes the other's place, and two values moving one axis are refused together.
  `LayoutInput` is `InteractionGesture`: `.scroll(way)` is `.translation(way, unit: .frontItem)`, `lengthPerUnit: n`
  is `unit: .points(n)`, `.pages(way)` is `.swipe(way, unit: .containerLength)`, and a bare `.swipe(way)` is
  `.swipe(way, unit: .frontItem)` - left bare it now moves a point a unit; magnification and rotation keep
  their names. A unit is a point unless said - say `.frontItem` where the hand should carry the view in front.
- **A value grows as the hand moves right or down.** It grew as the hand moved left or up. A row of cards whose
  growing number moves them left says `.reversed(true)`; every `.scroll`, `.swipe` and `.pages` moved over says it.
- **A throw is the interaction's release.** `.throwMotion(_:)` is `.release(.projected(_:))` on the interaction -
  on several at once, every one of them - and on a `CarouselView`, `.release(_:)`. Unless said a value is thrown on
  as a glide of 800 ms at the longest, where a layout threw by 400 ms of `cubicOut`: say
  `.release(.projected(.eased(.milliseconds(400), curve: .cubicOut)))` to keep the throw it had.
- **An axis maps, and names its segments.** `.axis(_:range:keyframes:segments:periodic:)` - `.axis(range:...)`
  for parameters that are one number - says where the
  arithmetic is asked and where a segment begins, for the hand and the program alike. A layout whose arithmetic
  takes where the motion set out says `segments:` where it said `snaps:`; keyframes no longer take the hand's
  snaps in - name them among the keyframes where the layout should rest on the arithmetic's own answer. The
  mapping's range and the hand's are two: the hand's is the interaction's `.range(_:)`.
- **A swipe given no snaps moves nothing,** and says so, where it swiped from end to end of its range.
- **A value the hand holds stands under the hand.** While a hand moves a custom layout's parameters, their state's
  channel shows them where the hand has them: an engine sampling them is handed that place, bound for the snap the
  state itself names, and every control wearing the same state follows the hand, where it stood on the snap last
  passed. A value with no snaps is going where the hand holds it, written as the hand moves - it was written only
  once it rested. Of two snaps as near, a value let go takes the one the hand was going toward.
- **A write of the program takes a value from the hand.** Written while a hand held it, a value went where the
  program sent it until the hand's next move took it back. The write ends the hand's gesture now: the value
  travels where the program sent it from under the hand. Say `.programWrites(.deferLatest)` on the interaction for
  a hand that keeps the value until it lets go.
- **What the hand moves is every view's `interaction` program.** `ViewContract.interaction` takes the place of a
  custom layout's `translationOrientation`, `pans`, `magnifies`, `rotates`, `translationUpdated`, `wheelStepped`
  and `pinchRotationUpdated`: the hand's hold, its move and its release are the host layer's
  (`HandHolds`), on the state's own channel, and the core hears their reports. A host goes on handing
  what its toolkit tells to `MountedElement.hear` and reading `hearing` and `handWay`; the host layer registers
  the program for every element (`everyElementRuns`), and a realization records `ViewContract.interaction` only
  where its toolkit tells less of the hand. `HostPatch.interaction` carries the program, and a layout program
  answers `frontItemUnit`.
- **`panX(_:)` and `panY(_:)` are an interaction.** `.panX($x)` is `.interaction(.value($x, gesture:
  .translation(.horizontal)).release(.stay))`, and down alike with `.vertical`; both on one view are
  `Interaction.simultaneous([...])`. The state is carried on a channel now, so a write of the program travels on
  the same value. `ViewContract.panXChannel` and `panYChannel` are gone, with `HostRuntime.takeGestureValue`.
- **Reading a frame changes no motion.** A layout whose frame, or a frame under it, was read stood every child at
  its place at once, and a stated size in it changed with no travel. A reader changes nothing now: children travel
  under their layout's `.motionLaw(_:)` and a size under its view's, read or not. A size or a place worked out from a
  measurement says `.motionLaw(.none)` itself - on the view for its size, on the layout for where it puts its
  children. A host built on `StateUIHost` no longer sets `TravelingPlaces.framesRead`.
- **A frame is read where the layout puts the view.** A reading of `\.layoutFrame` reports the
  layout's rectangle: a view traveling to a new place reports where it is going, once, where it reported every step of
  the way. The steps are the presentation's (`\.presentationFrame`, below). In the contracts
  `VisualElementContract.frame` is `ViewContract.layoutFrame`.
- **A hand's speed is no longer written into a value.** `$x.journey.velocity = update.velocity.x` is gone with the
  setter. A throw is a movement of its own: a cubic-out movement sets out three times as fast as it averages, so one
  to `update.total.x + update.velocity.x * seconds / 3` over `seconds` goes on at the hand's speed and slows to rest.
- **A placement is no value a state carries.** `Placement.carried`, `Placement.init(carried:)` and
  `Placement.lanes` are gone, and `Placement` is no `LaneValue`: a custom layout hands the host its views' places
  typed, so nothing reads a placement as twelve numbers any more. A `Placement` is what `placements:` answers, as
  before.
- **A custom layout's arithmetic is handed a context.** `placements:` takes a `LayoutPlacementContext` in place of the
  room's `Rect`: the room is `context.bounds`, and `context.subviews` are the views, which the arithmetic may measure.
  ```swift
  // before
  } placements: { room, turn in
      names.indices.map { Placement(Rect(Double($0) * 80 - turn, 0, 72, room.height)) }
  }

  // now
  } placements: { context, turn in
      names.indices.map {
          Placement(Rect(x: Double($0) * 80 - turn, y: 0, width: 72, height: context.bounds.height))
      }
  }
  ```
- **A host's own types say their host.** A UIKit application's delegate subclasses `UIKitApplicationDelegate`, where it
  was `StateUIApplicationDelegate`; a Web element of the application's own is a `WebDOMElement`, where it was a
  `WebPageElement`; the web view's backends registered by a GTK and a WinUI head are `GTKWebViewBackend` and
  `WinUIWebViewBackend`, where they were `WebViewGTK` and `WebViewWinUI`. The names alone change.
- **A test's act says what it is.** What a test does to a view is a `UserAction`, where it was a `UserAct`. The name
  alone changes.
- **Public types say what they are.** For `Icon` use `ImageSource`, for example `Image(.share)`. `Section` (an ItemsView's) `ItemsSection`, `Location`
  `MapLocation`, `LocaleTag` `LanguageTag`, `ScrollEdge` `ScrollEdgeLook`, `GalleryArrangement` `CarouselLayout`,
  `ContainerShape` `BoxShape`, `ItemDrag` `ItemDragUpdate`, `ConnectionProfile` `NetworkTransport`,
  `EnergySaverStatus` `EnergySaver` and `WebNavigated` `WebNavigationEnd`; a host reads how a button's menu opens as
  `MenuOpening`, where it was `ButtonMenuOpening`.
  `DisplayRotation`'s turns are `.none`, `.quarter`, `.half` and `.threeQuarters`, where they were `.rotation0` to
  `.rotation270`. The names alone change.
- **A tier, an element and two members say what they are.** The space between letters is `letterSpacing`:
  `.letterSpacing(_:)` and the tier `LetterSpacingElement`, where they were `.tracking(_:)` and `TrackingElement`, and
  its sample key is `\.letterSpacing`. A text's decorations are the tier `TextDecorationsElement`, where it was
  `DecorableTextElement`. A map's marker is a `MapMarker`, built by `MapMarkerBuilder`, where they were `Marker` and
  `MarkerBuilder`. Rename `MarkerContract` to `MapMarkerContract`,
  `DecorableTextElementContract` to `TextDecorationsElementContract` and
  `TrackingElementContract` to `LetterSpacingElementContract`. For the other
  renamed elements, `FillContract` becomes `SurfaceContract` and `SpaceContract`
  becomes `SpacerContract`. Which picker a `Picker` is - a menu, segments or radio
  buttons - is its `PickerKind`, set by `.kind(_:)` and styled by `Style<Picker>(kind:)`, where it was its
  `PickerPresentation`, `.presentation(_:)` and `Style<Picker>(presentation:)`. The contracts' names follow, and with
  them the dictionary's pages and every host's marks.
- **The ways on the screen, a theme and a size say what they are.** The ways a scroller scrolls and a dragged view
  follows the hand are one `Orientations` - `.horizontal`, `.vertical`, `.all` or `[]` - where they were `ScrollAxes`;
  a drag given none, `.drag([])`, is refused. The application's theme is a `Theme`: `application.theme` and
  `info.theme`, and `ApplicationInfo(theme:)`, where they were `ColorScheme`, `application.colorScheme`,
  `info.colorScheme` and `ApplicationInfo(colorScheme:)`. `ScrollAnchor` is `ScrollAlignment`, `SwipeDirection` and
  `SwipeDirections` `ScreenDirection` and `ScreenDirections`, `LocaleInfo` `UserLocale`, `LocalizationCatalog`
  `LanguageCatalog`, `IconPosition` `IconSide` and `TextStyle` `TextRole`. For a host, a size is `Size`, beside
  `Point` and `Rect`, where it was `LayoutSize`; `HostLocaleInfo` is `HostUserLocale`, and
  `HostBoundary.setColorScheme(_:)` and `setLocaleInfo(_:)` are `setTheme(_:)` and `setUserLocale(_:)`.
- **A text's role, a bar's buttons and a split view's pane say what they are.** The step of the platform's type ramp
  a text stands at is its font's role, `.font(.title)`, where it was `.textStyle(.title)`, and its member is
  `FontElementContract.textRole`, where it was `textStyle`. How a bar's items stand and the room
  between its groups are `.barItemLook(_:)` and `.barGroupSpacing(_:)`, where they were `.toolbarStyle(_:)` and
  `.toolbarSpacing(_:)`; with `at: .top` or `at: .bottom` each says it of that one of a page's two bars. The pane of a split view whose part of the bar a toolbar item stands in is a
  `SidebarViewPane`, where it was a `ToolbarPart`, and the tier of a menu's and a bar's items is `ItemElement`, where it was
  `MenuItemElement`. For a host, the act showing the application in a theme is `ApplicationContract.useTheme`, where
  it was `useColorScheme`, and a toolbar group's pane is `ToolbarGroupContract.pane`, where it was `part`. The
  contracts' names follow, and with them the dictionary's pages and every host's marks.
- **A surface says what it is.** The view that takes the room it is offered, made of a material, is a `Surface`, where
  it was a `Fill`: `Surface(.blur(.regular))`, styled by `Style<Surface>`, its contract `SurfaceContract` and its node
  type `"Surface"`. A shape's `fill` stays what paints its inside. The dictionary's page and every host's marks
  follow.
- **A view at a page's foot is an inset.** Replace `.bottomBar { … }` on a page's content with
  `.safeAreaInset(edge: .bottom) { … }`, and its `scrollEdge:` with `.scrollEdge(x, at: .bottom)` after it. It stands
  clear of the keyboard as it did, on a page and in any panel. A `ScrollView` or an `ItemsView` whose rows are to pass
  under it says `.ignoresSafeArea(.bottom)` itself, with no layout around it. `BottomBarContract` and the node type
  `"BottomBar"` are gone; the bar a page's `.toolbar(.bottom)` items stand on is the one bottom bar. For a host, that
  bar's place is `FootBarPlace`, where it was `BottomBarPlace`, and `chromeBottomBar` is gone.
  [A view at the foot](docs/controls/SafeAreaInset.md)
- **A spacer says what it is.** The room that pushes along a stack is a `Spacer`, where it was a `Space` - "space"
  stays the word of a coordinate space and the key: `Spacer()`, `Style<Spacer>`, its contract `SpacerContract` and its
  node type `"Spacer"`.
- **Labels and members name what they hold.** `ItemsView`'s handle scrolls by `scroll(to:alignment:)`, where it was
  `anchor:`; a scroller's ways are `.orientations(_:)`, where they were `.axes(_:)`; a button's icon stands at
  its label's `.iconSide(_:)`, where it was `.iconPosition(_:)`; how a bar's items stand is a `BarItemLook`, where it was a
  `ToolbarStyle`; a battery's energy saver is `battery.energySaver`, and `Battery(energySaver:)`, where they were
  `energySaverStatus` and `Battery(energySaverStatus:)`; how a button's menu opens is its member
  `ButtonMenuElementContract.menuOpening`, where it was `menuKind`; a gallery's shape and a collection's layout are
  each set by `.layout(_:)`, where it was `.arrangement(_:)`; and the transports a device's network uses
  are `connectivity.transports`, made by `Connectivity(networkAccess:transports:)`, where they were
  `connectionProfiles`. The contracts' members follow (`ScrollViewContract.orientations`, `ButtonContract.iconSide`),
  and with them the dictionary's pages and every host's marks. For a host,
  `HostConnectivityInfo(networkAccess:transports:)` reports them, a drag's ways are `HostDrag.orientations`, a text's
  role `TextLook.role` (`standing(roleSize:roleWeight:)`), a scroll target's `ItemsScrollTarget.alignment` and a
  menu's opening `MenuOpening(holdsMenu:written:)`.
- **Events and fields say what they carry.** A text dropped on a view is heard by `ViewContract.textDropped`, where it
  was `dropped` - `.onDropped` stays, beside `filesDropped`; the items an `ItemsView` holds standing are told by
  `ItemsViewContract.itemsReachChanged`, where it was `realizedChanged`; a dragged item's bounds are
  `ItemDragUpdate.bounds`, where they were `room`; and a television is `FormFactor.television`, where it was `.tv`.
  The contracts' members follow, and with them the dictionary's pages and every host's marks. For a host, a heard drop
  is `HeardInput.textDropped(_:)`, where it was `dropped(_:)`, and a press is made by
  `PressUpdate(phase:at:total:velocity:bounds:)`.
- **A control reports an event of a contract it wears.** `ControlReports.report(_:_:as:)` takes its event from a
  `WornContract` - the element's own contract or a tier it wears - as `raise(_:_:)` does. An event of an
  application tier, which every call refused at run time, no longer compiles: the host raises those, and an
  application hears them through `HostEvents.on`.
- **For a host: a report says who wrote, and a movement's end says how.** `HostBoundary.report(_:through:origin:)` and
  `report(_:updating:through:at:origin:)` take a `WriteOrigin` - `.user` for a control the user moved, `.animation`
  for a frame, `.measurement` for a size read, `.program` for a halt the application asked for - and the frame's time;
  `complete(_:as:)` takes a `HostMotionResult` in place of a `Bool`, and the movements an engine ended come in
  `HostCycleResult.finished`. A state an engine samples or animates, or a reading reads, with no property showing it,
  reaches the host in `HostPatch.consumed`. The host layer does all of it; a host built on `StateUIHost` changes
  nothing.
- **For a host: a channel's types say channel.** `HostJourney` is `HostChannelLanes`, `HostJourneyUpdate` is
  `HostChannelLaneGroups` and `HostBoundary.journey(from:)` is `channelLanes(from:)`; in the host layer
  `JourneyCompletion` is `StateChannelCompletion`, and what `StateChannelOutput` called `journey` and `report` are
  `standing` and `reported`. The names alone change.
- **For a host: what an attachment and a law are called.** `HostStateBinding` is `HostStateAttachment`, whose `kind`
  is its `door` (an `AttachmentDoor`, was `StateKind`, whose `.property` is `.animated`) and whose `mode` is its
  `direction` (an `AttachmentDirection`, was `StateMode`); what holds one calls it an attachment
  (`StateChannelOutput.attachment`, `StateChannel.attachment`). The aliases `HostStateMode`, `HostStateKind`,
  `HostLaneKind` and `HostStateValue` are gone - write `LaneKind` and `CarriedForm`. `HostMotionLaw` is
  `MotionLawArithmetic` and `HostMotionSample` `MotionLawInstant`. A `MotionLaw` is called a law wherever it is held
  or handed: `HostChannelLanes.law`, `HostDescribedMotion(law:)`, `HostLayoutMotion(law:)`. The host layer does all of
  it.
- **For a host: the tree's and the boundary's values say what they are.** `HostTransition` is `HostDescribedMotion`
  (`HostPatch.describedMotions`), and the layout's own motion is `HostPatch.layoutMotion`; `HostPlacementRun` is
  `HostPlacements` (its `places`), `HostCycle` `HostCycleResult` and `HostCurveCommand` `HostArclessCommand`. An
  `ElementID` is `.numbered` or `.named`, where it was `.auto` or `.manual` (`isNamed`); `HostDeclaration.Element` is
  `HostDeclaration.DeclaredElement`, and a record's `.unrealized` says its `reason:`. The host layer does all of it.
- **For a host: a key says it is one.** `Prop`, `Event` and `Act` are `PropertyKey`, `EventKey` and `ActKey`, and
  `KeyName` is `InternedName`; the alias `HostValue` is gone - its type is `MemberValue`. The host layer does all of it.
- **For a host: the host layer's types say what they are.** `HostPresenter` is `RuntimeToolkit`
  (`HostRuntime.toolkit`), `ApplicationLifecycle` `SessionPhases` (`HostRuntime.sessionPhases`, its `Told` and `Moves`
  now `Heard` and `Changes`), `HandPace` `FramedHands` (`framedHands`) and `LayoutMotion` `TravelingLayouts`
  (`travelingLayouts`, while `TravelingPlaces.layoutMotion` holds the layout's own motion). `DescribedMotion` is
  `DescribedMotions`; `SidebarSlide` is `SidebarSlides` and `SplitSlide` `SidebarSlide`; `Arrangement` is
  `ArrangementMotion`, and `TransitionSurface` `TravelingProperties`. `WindowPresentation` is `ShownWindow` (its
  `sizeLimits`, its `backNavigation`), `WindowFrame` `WindowFrameRequest`, `WindowBounds` `WindowSizeLimits`,
  `WayBack` `BackNavigation` and `WindowRecord` `KeptWindow`; `ItemsCells` is `ItemHolders`, `ItemsHolding`
  `ItemHolder` and `ItemsPlacement` `ItemsSpans` (its `margins`). A space of pure functions says so:
  `RangeArithmetic`, `ExtentArithmetic`, `ItemsGridArithmetic`, `FieldWidthArithmetic`, `SheetSizeArithmetic`,
  `PressedFillArithmetic`, `ColorChoiceArithmetic`, `TextAndIconArithmetic`, `InputWordsArithmetic`,
  `MapFramingArithmetic` and `DrawingOrderArithmetic`. The rest: `FrameReporter` is `ViewFrameReporter`,
  `PinchReading` `FingersReading`, `PointerMiddle` `FingersMiddle`, `ScrollMovement` `UserScroll`, `PinchStep` and
  `RotationStep` `PinchSteps` and `RotationSteps`, `SpeedReading` `GestureVelocity`, `CanvasPen` `CanvasSettings`,
  `LocalTime` `LocalDateTime` (`ActToolkit.localDateTime()`), `ChosenBand` `SelectionHighlight`, `BarCapsule`
  `CapsulePlace`, `TextEdge` `TextSide`, `AccessibilityWords` `AccessibilityDescription`
  (`MountedElement.accessibilityDescription`), `DragAndDrop` `DragAndDropOffer` (`MountedElement.dragAndDropOffer`),
  `DropTarget` `DragOver`, `BandWords` `BandTextColor`, `KeptWord` `KeptValueWord`, `HostAccents` `HostAccent`,
  `HostThemes` `HostTheme`, `DiagnosticText` `Diagnostics`, `PathChange` `StackPathChange`, `Numbered`
  `NumberedTable`, `InteropActs` `RegisteredActs`, `WebHistory` `WebHistoryWays`, `WebDocument` `WebDocumentAddress`,
  and `RenderTally` `ApplyTally`; a driver's `Question` and `FileDialog` are `ShownQuestion` and `ShownFileDialog`.
  The names alone change.
- **For a host: the host layer's members say what they are.** What was a speed is a velocity throughout the host
  layer: `HandReading.Report.velocity`, `HandReading.lifted(at:velocity:)`,
  `FingersReading.Report(_:scale:degrees:velocity:)`, `GestureVelocity.velocity(at:)`,
  `HandHolds.hand(_:moved:velocity:on:)` and `MotionLawArithmetic.spring`'s `velocity:`. `DragRecognition.held()` and
  `isHeld` are `longPressed()` and `wasLongPressed`, as the platform's long press is never called a hold;
  `HostQuestion.cancelling` is `cancelCaption`; a driver's `held()` - the requests taken and stopped - is
  `heldRequests()`, `Session`'s too; `FrameImpact.arrangement` is `arrangesParent`; `ItemsTap.chosen` is `selected`
  and `ItemHolders.userChose(_:)` `userSelected(_:)`; a tabbed view's `TabChoice` is `TabSelection` - its `chosen`
  `selected`, its `choose(_:of:)` `select(_:of:)` - and `HostRuntime.tabChosen(_:from:to:)` `tabSelected(_:from:to:)`;
  `ElementID.hostValue` is `memberValue`; `MountedElement.ownPlacementRun` and `runDirection` are
  `ownPlacementProperties` and `placementDirection`; `HostRuntime.windowStateChanged(_:inBackground:activated:)` and
  `SessionPhases.report(_:inBackground:activated:)` take `inBackground:` where they took `minimized:` - a window
  minimized, hidden or out of sight, as `SessionPhase.background` says it. `StateChannels.presentedValue` is
  `standingValue`. The side of their room words stand at is `TextAlignment.side(in:)` and
  `CanvasArithmetic.wordsSide(_:)`, where they were `edge(in:)` and `wordsEdge(_:)`, and the frames of described
  motions are taken by `DescribedMotions.takeFrames()`, where it was `takeOutputs()`. A layout's law from the
  application is `TravelingLayouts.applicationLaw`, where it was `applicationMotion`; the tab a native element shows
  selected is `NativeElement.selectedTabIndex`, where it was `chosenTab`; and a picker's words as the tree writes them
  are `PickerOptions` - its `options`, written by `write(_:selectedIndex:selectedIndexChanged:)` - where they were
  `PickerChoices`, `choices` and `chosen:`. The names alone change.
- **For a host: one rule says it once.** Which edges a page's bars show is told to its native element,
  `showBarEdges(_:)` handing a `BarEdge` for each side - its look, whether it holds the line - where a host asked
  `TopBarEdge` and `BottomBarPlace` as the page scrolled. A stack runs along an `Orientation`, the
  library's own, where `StackArithmetic.Axis` copied it: a host's stack view is made with `orientation:`. The look a
  bar's items wear is `HostRecord.barItemStyling` and `HostRecord.barItemStyling(notPlanned:)`, where `BarItemLook` held
  them. What only Apple's platforms draw stands in StateUI.Apple: `PlatformIcon.sfSymbol` there, and a marker's look
  wears a `MapMarkerLook.Symbol` - `.building`, `.star`, `.magnifyingGlass` - whose `sfSymbol` StateUI.Apple names.
- **For a host: a layout says its room.** `TravelingPlaces.begin(width:)` is `begin(width:height:)`: a view
  entering or leaving wholly out of its room is moved out of sight: past its layout's room where that clips its
  content, else past the nearest scroller or page above, read off the frames the host reports.
- **For a host: a layout says how a child comes.** `TravelingLayouts.place` and `TravelingPlaces.place` take `enter:`
  in place of `fadeIn:`, handed a `LayoutEntry` - `.joining(under:)` a layout already standing, under the law its
  children animate by, or `.appearing` with its layout - for every child given its first place;
  `ArrangementMotion.fades` is `joins`. `MountedElement.fadesIn(presentsOpacity:)` and `fadeIn(_:under:)` are
  `entersMoving(presentsOpacity:)` and `enter(_:as:)`, which decides the entry: by the view's transition, else the
  fade. A host built on `StateUIHost` hands the entry on as it handed the law.
- **For a host: a view may be kept as it leaves.** `NativeElement` gains `keepsExits` - whether the view keeps a
  child that left, drawn where it stood and out of its layout; a view keeps none unless it says so.
  `MountedElement.presentedChildren` is what stands in the native view, the active and the kept, beside
  `arrangedChildren`, the active alone: a host takes a kept view out as it arranges its holder again, which the
  tree asks as the exit ends. The
  tree keeps a dropped child that declares an exit, within a window's budget (`MountedTree.exits`, a
  `RetainedExits`), and `ExitResult` gains `.limited` and `.detached`. `MountedTree.removeMotions` and `unmounted`
  are gone.
- **For a host: an element leaves in two steps.** `NativeElement.leave()` is `deactivate()`: the element stops
  being the application's, and everything its native half attached outside the tree lets go. A mounted element has
  a `lifecycle` - `.active`, `.exiting`, `.released` - with `deactivate()` and `release()` between them, each said
  again doing nothing, and `leave()` both at once. What an element answers by itself is guarded by it in the host
  layer: a toolkit's callback already on its way as its view left hears no input, tells no handler, writes no
  state, opens no link and moves no focus. `MountedElement.isLeaving`, a view fading out as it is hidden, is
  `isFadingOut`. A host built on `StateUIHost` renames the one method.
- **For a host: a custom layout runs a layout program.** Its room and its views' places cross typed in
  `HostPatch.layout` (`HostLayoutProgram`), and `HostCycleResult.stirred` names the layouts to ask again; the host layer
  says the room, asks the places and tells the program how a view is measured. A host's `NativeElement` answers
  `measured(width:height:)` - its view's own size and first baseline in a room offered - and its ZStack hands
  `ZStackArithmetic.size(of:padding:width:height:isCustomLayout:program:)` the element's `programSize`. `Size` is
  declared in `StateUI`: a source naming it imports `StateUI` beside `StateUIHost`. The program answers where the
  layout puts each child at the parameters the host names (`place`, a `HostLayoutAnswer`: a view's key, target and
  body) and writes nothing, so the host layer asks it in its own frame, at the sample its channel reached: a frame
  of the parameters' way costs no cycle of the core, and the views stand where that frame's sample puts them. The
  host layer keeps where a motion set out, by the marks the program's axes name (`HostLayoutAxis`), measures what
  a layout built again moved, keeps each child's way and steps it on the display's frames, and tells the layout
  once it rests (`LayoutContract.settled`). A host built on `StateUIHost` changes nothing for it.
- **For a host: the Web relay's clock reads the date and the time.** The WebAssembly import `local_time` is
  `local_date_time`, `stateui_web_local_date_time` in C, since it answers the day and the time of day together.
- **A platform's own icon as a picture is `.platform(_:)`.** `ImageSource.icon(_:)` is `ImageSource.platform(_:)`,
  so a picture no longer says the word twice:
  `Image(.icon(.star))` is `Image(.platform(.star))`.
- **A grid's run of rows or columns is made by its factories alone.** `GridTracks(_:count:)` is gone:
  `GridTracks(.fixed(90), count: 3)` is `.fixed(90, count: 3)`, as `.automatic(count:)`, `.fill(count:)` and
  `.proportional(_:count:)` say the others.
- **A rectangle and a point are written with their labels.** `Rect(_:_:_:_:)` and `Point(_:_:)` are gone:
  `Rect(0, 0, 120, 40)` is `Rect(x: 0, y: 0, width: 120, height: 40)` and `Point(20, 0)` is `Point(x: 20, y: 0)`,
  the one spelling each has.
- **A view the hand takes by itself says so itself.** `Layout.itemDrag(begins:)` and `ItemDragStart` are gone:
  the view says `.interaction(.drag(_:begins:))`. `.itemDrag(begins: .longPress)` is
  `.interaction(.drag(.all, begins: .longPress))` on each view, and `.itemDrag(begins: .perpendicular)` on a layout
  that scrolls sideways is `.interaction(.drag(.vertical, begins: .directional))`; `.onItemDismissed` is told as
  before, and `.onItemDragged` is `.onItemDragUpdated`, named as its event `itemDragUpdated` and as `.onPanUpdated`
  is. Said inside the view's own body, the drag leaves the layout building no view again as its order changes. The
  event carries a fifth value, the view's place among the layout's views, so a handler written on the event itself -
  `onEvent(LayoutContract.itemDragUpdated) { phase, at, velocity, still, index in ... }` - takes five values
  where it took four; `.onItemDragUpdated` hands one `ItemDragUpdate`, which names the view by its item's `id`.
- **A view says its own dismissal.** `Layout.onItemDismissed(directions:threshold:_:)` is
  `.onItemDismissed(_:)`, with its `policy:` form: which throw dismisses a view is the view's to say -
  `.interaction(.drag(.vertical, begins: .directional).dismissal(directions: .up, threshold: 120))` in its own body.
  A view whose item no handler removes now comes back to its place, once every handler has ended.
- **A press held is a long press.** `.onHeld(minimum:_:)` is `.onLongPressed(minimum:_:)`, with its `policy:`
  form; a button's menu a held press opens is its `.contextMenu` (`ButtonMenuOpening.held` is gone). An
  extension reads `ViewContract.longPressed` and `ViewContract.longPressDuration` for `held` and `holdDuration`,
  and a test sends `DriverAction.longPress`. "Hold" names only the hand's hold on a value or a view it moves.
- **A part of a state is a binding.** `$draft.title` and `$rows[2]` are `Binding<String>` and `Binding<Row>`:
  `StatePart` is gone. A field of a record goes wherever a binding goes - `TextField($draft.title)`,
  `Slider($draft.progress)`, `.opacity($draft.progress)`, a child's `@Binding`, `convert`, `engine(following:)` -
  and the control writes it into the record as it stands, the record written once and its other fields kept. A
  body that reads a field through its binding is built again when that field changes, and not when another does;
  `draft = Draft()` reaches every control lent a field of it. Where a type was written, write `Binding`:

  ```swift
  // before
  let title: StatePart<String> = $draft.title
  TextField(title.wrappedValue).onTextChanged { title.wrappedValue = $0 }

  // now
  TextField($draft.title)
  ```

  A read through a field's binding in a body no longer makes that body a reader of the whole record. `$model.name`,
  through a class held in a state, reads, writes and posts as before; handed to a control it is said once, shows
  the value as built and writes nothing back - the property's own state is `model.$name`.
- **How a change travels is a `MotionLaw`.** The value that says it - `.eased`, `.spring`, `.glide`, `.none`,
  `.standard`, `.inherited` - is `MotionLaw`; the type `Motion` is gone. Code that names the type takes the new
  name, and a law written where one is expected stands as it did.

  ```swift
  let quick: Motion = .eased(.milliseconds(200))      // before
  let quick: MotionLaw = .eased(.milliseconds(200))   // now
  ```
- **A view says its law with `.motionLaw`.** `.motion(_:)` and `.motion(_:_:)` are `.motionLaw(_:)` and
  `.motionLaw(_:_:)`, the application's `application.motion` is `application.motionLaw`, and `TestWindow(motion:)` is
  `TestWindow(motionLaw:)`.
  A state's law is declared for its binding, `.motionLaw(_:for:)`, below.

  ```swift
  VStack { … }.motion(.spring())        // before
  VStack { … }.motionLaw(.spring())     // now
  application.motion = .none            // before
  application.motionLaw = .none         // now
  ```
- **A test window animates every movement.** In a `TestWindow` a property described anew under a `.motionLaw` used to
  be put at its new value at once; it travels now, on the window's clock, as a state's movement always did. A test
  that reads such a property straight after `send(_:)` reads where it has got to: advance the clock, `perform(_:)`
  the act, or open the window with `motionLaw: .none`.
- **A test window's stacks move their children as a host's do.** In a `TestWindow` a child a change moved within a
  stack or a `ZStack` used to stand at its new place at once; it travels now, on the window's clock, under its
  layout's motion law or the application's, and what it holds moves with it. A child given its first place and one a
  resized window moved still stand there at once. A test that reads such a frame straight after `send(_:)` and
  `flush()` reads where it has got to: advance the clock, `perform(_:)` the act, or open the window with
  `motionLaw: .none`. A reading of `\.presentationFrame` is handed each place on the way and the place it lands at,
  one of `\.layoutFrame` where it goes. A frame read in the parent's space, `\.layoutFrame`, is now
  the view's place in the view holding it, as on every host, where a test window said where it stood in the window.
  [Testing](docs/interface/testing.md)
- **StateUI's own applications and service are named under `dev.stateui`,** where each was under `com.stateui`: the
  Gallery is `dev.stateui.gallery`, HelloWorld `dev.stateui.helloworld`, and the Gallery's Android Java package
  `dev.stateui.gallery`. A device keeps an install of the old name beside the new one until it is removed, and a
  Google Maps key for Android allows `dev.stateui.gallery`. On a Mac the service's launch agent is
  `dev.stateui.service`: a service laid by `stateui service install` before is taken away by
  `launchctl bootout gui/$(id -u)/com.stateui.service` and removing
  `~/Library/LaunchAgents/com.stateui.service.plist`, then laid again by `stateui service install`.
- **A picture is a written name, and its dark file is found by its name.** A file named `edit_dark.png` beside
  `edit.png` in the application's `Resources/Images` is drawn in its place while the dark theme is in force, and no
  code names it: `ImageSource(light:dark:)` is gone, and a dark file named any other way is renamed. A name with a
  value in it is a picture too, so `ImageSource(_:)` is gone - what holds a picture, a model's field, holds an
  `ImageSource`, which hashes - and bytes are `.bytes(_:)`, where they were `ImageSource(bytes:)`. An icon of the
  platform's own is a member of `ImageSource` by its meaning's name, `.share`, where it was `.platform(.share)`:
  a file is written in quotes and an icon after a dot. `PlatformIcon` is no longer an application's to write;
  `ImageSource.platformIcons` lists the icons, and a picture says its name.

  ```swift
  Image(ImageSource(light: "edit.png", dark: "edit_dark.png"))       // before
  Image("edit.png")                                                  // now, edit_dark.png beside it
  Image(ImageSource(card.art))                                       // before, art a String
  Image(card.art)                                                    // now, art an ImageSource
  Image(ImageSource("photo_" + String(number) + ".png"))             // before
  Image("photo_\(number).png")                                       // now
  Image(ImageSource(bytes: avatar))                                  // before
  Image(.bytes(avatar))                                              // now
  Image(.icon(.share))                                               // before
  Image(.share)                                                      // now
  ```
- **A font is one value.** `.font(_:)` takes a `Font` - its step of the platform's type ramp, its family, its
  size, its weight, its slant and digits, each said or not - where `.textRole(_:)`, `.fontFamily(_:)`,
  `.fontSize(_:)`, `.fontWeight(_:)` and `.fontAttributes(_:)` each took one: the five are gone from every
  element in a font, a style and a control state. A font says only the parts written, so a part said stands over
  the same part of a style and leaves the rest. A part that follows a state is named by its label -
  `.font(size: $size)`, `.font(weight:)`, `.font(role:)`, `.font(attributes:)` - where the modifier took the
  state. A family is a `FontFamily`: a name in quotes, or one of the platform's own two after a dot, `.system` and
  `.monospaced`, which every platform answers with its own font - a name such as `"Menlo"` is found on one platform
  and falls back on the others. An extension reading `FontElementContract.fontFamily` reads a `FontFamily`, where it
  read a `Name`; the tier's five members are named as before. `.isFontAutoScalingEnabled(_:)` is written as before.
  [A font](docs/controls/tiers/FontElement.md)

  ```swift
  Text("Inbox").textRole(.title)                                     // before
  Text("Inbox").font(.title)                                         // now
  Text("Total").fontSize(20).fontWeight(.bold)                       // before
  Text("Total").font(.size(20).weight(.bold))                        // now
  Text("A quieter title").textRole(.title).fontWeight(.regular)      // before
  Text("A quieter title").font(.title.weight(.regular))              // now
  Text("let total = 3").fontFamily("Menlo").fontSize(13)             // before
  Text("let total = 3").font(.monospaced.size(13))                   // now, each platform's own
  Text("Welcome").fontFamily("Inter")                                // before
  Text("Welcome").font(.family("Inter"))                             // now
  Text("59 s left").fontAttributes(.monospacedDigits)                // before
  Text("59 s left").font(.attributes(.monospacedDigits))             // now
  Text("Preview").fontSize($size)                                    // before
  Text("Preview").font(size: $size)                                  // now
  Style<Text>().fontSize(15)                                         // before
  Style<Text>().font(.size(15))                                      // now
  ```
- **A link is a button holding an address.** `Link("…", address: …)` is written as before, and stands as before; its
  node is a button's, in a link's form. So a link takes what a button's words and box take - `font`, a picture,
  `padding`, a `shape` and a `stroke`, a `keyboardShortcut`, its look while it is pressed - and a part of its
  content follows its press, `.controlState(.pressed, of: Link.self)`, where no host reported one. A button's menu
  and its role in a window do not compile on a link. `Style<Link>()` is a link's look as before, its picture
  among it: a button's style never reaches a link. For an extension and a host, `LinkContract` is gone: a link's address is
  `ButtonContract.address`, its form `ButtonContract.kind`, where they were `LinkContract.address` and a node type
  of its own; a host's verdicts for a link stand in the button's families, and its link stands in its button's
  view. [Links](docs/controls/Link.md)
- **A picture with frames runs them unless it is told to stand.** An `Image` whose view says nothing of
  `isAnimating` runs its GIF's or animated WebP's frames on a Mac, where it stood on the first frame - as it runs
  them on an iPhone, an iPad, Windows, Android and the Web; write `.isAnimating(false)` where a picture should
  stand. It builds as it stands and moves where it stood still. GTK shows a picture's first frame.

### New

- [PackLight](apps/PackLight/README.md) uses [CapacityKit](lib/Extensions/CapacityKit/README.md),
  an independent package with an animated gauge. The [component package guide](docs/interface/component-packages.md)
  shows how to write a component and add its product to an application.

- [Canvas](docs/controls/Canvas.md) can draw from its size, a value or a group of
  channel samples. A grid can select tracks and cells by its inner width. Use
  `Adaptive` when the content also changes. `MotionVector` carries fixed-length series, and
  `PathGeometry.trimmed(from:to:)` reveals part of an outline by length.
  A change handler can [wait for a pause](docs/interface/composition-and-identity.md#waiting-for-a-pause).

- **A `DatePicker` and a `TimePicker` edit one `Date`.** `DatePicker($appointment.startsAt)` and
  `TimePicker($appointment.startsAt)` show the day and the time of day a moment falls at in the device's zone, and each
  writes the moment, keeping what it does not show down to the fraction of a second. The model needs no second field and
  knows nothing of StateUI. A time the device's clock skips that day is refused, one it shows twice keeps its distance
  from UTC, and a change of the device's zone moves the pickers and not the moment.
  [One moment in two pickers](docs/concepts/dates-and-time.md#one-moment-in-two-pickers)
- **Models without an interface.** The package offers `StateUIFoundation` as a product of its own: `LocalDate`,
  `LocalTime`, `LocalDateTime` - a day and a time in one value - and `TimeZoneName`, with the platform's C library, for a
  package that links no renderer. `import StateUI` shows the four by itself.
  [Which import and which type](docs/concepts/dates-and-time.md#which-module-to-import)
- **The four are `Codable`, each as one string:** `"2026-12-24T14:30:15.237"`, milliseconds kept, whatever language the
  device speaks.
- **A test window's list rows stand at their measure.** A row of an `ItemsView` in a `TestWindow` stands at its own
  height, or at the measure a `TestLayout` gives its identifier, and the rows after it fill the room that is left; its
  cells are reused after a scroll, as a platform's are. A list's spacing stands between its rows and a grid's columns
  side by side. Once the target is measured, `scroll(to:alignment:)` resolves `.nearest` from the row and offset
  visible before the request, within the list’s scroll range. A row nothing measures stands at the estimated row size, and its `frame()` says what would measure it
  instead of returning an invented size.
  [Testing](docs/interface/testing.md)
- **A list says which items its user sees.** `ItemsView.onVisibleItemsChanged(_:)` hands the identities of the items
  in its viewport, in data order - headers, footers and rows built beyond it left out - as they change, and
  `preservesScrollPosition(true)` keeps the first visible item where it stands as the records change.
  [Observe the viewport](docs/controls/ItemsView.md#which-items-are-in-sight)
- **Frames by a key of your own.** `frameKey(_:)` names a view's frame by a value of the application's, independent
  of its identity, and the nearest `onFramesChanged(for:_:)` of that key's type receives every named frame together
  as a `FrameSet` in its own space: `frameSet[key]` the whole rectangle, `visible(_:)` the part its clips show,
  `contains(_:in:)` a point's test, `revision` its count of changes.
  [Drag and drop](docs/interface/gestures.md#drag-and-drop)
- **A menu's or a bar's commands written once.** A helper returns the same builder content as its caller and stands
  inside it as its own: `@MenuBuilder` hands `MenuEntries`, `@ToolbarGroupBuilder` items of one group
  (`ToolbarGroupContent`) and `@ToolbarBuilder` whole groups (`ToolbarContent`); an empty one adds nothing, and a
  menu leaves out the separators its pieces leave leading, trailing or repeated.
  [Reuse commands in a panel](docs/interface/toolbars-and-menus.md#several-commands-at-once)
- **Whether the platform honors one case of a member.** `device.honors(_:on:value:)` answers whether the host
  realizes one case of a closed vocabulary on an element - a bar's plain items,
  `device.honors(BarElementContract.barItemLook, on: ToolbarContract.self, value: .plain)`; a member it realizes
  only in part answers false without a case's evidence.
  [Check one appearance](docs/concepts/environment.md#what-the-platform-honors)
- **A layout measures a child it does not stand.** `Placement.measureOnly`, among the placements a `Layout` returns,
  keeps a child measured - its size read as the others' are - but neither drawn nor reached, so a layout choosing
  among variants by their sizes stands one and measures them all, on every host.
  [Layout](docs/interface/layout.md)
- **A value dragged within a window.** A `LocalDrag<Value>` names an area: `.dragValue(_:in:)` lets the hand carry a
  view's value, and the ZStack around the area's sources receives it. `onLocalDropUpdated(in:_:)` hears each
  `LocalDropUpdate` - `value`, `phase`, `at`, `layoutDirection` - and `onLocalDrop(in:proposing:preview:perform:)`
  decides: its proposal answers each move with an operation, or nil to refuse, which the platform's own drag shows
  (`ZStackContract.localDropRefused` for a host); its preview binding holds the operation proposed; and a release
  performs it only where the proposal, asked again, still equals the preview.
  [Drag and drop](docs/interface/gestures.md#drag-and-drop)
- **A chosen file's contents are replaced in place.** `ChosenFile.replaceContents(_:)` writes new bytes to a document
  the user chose, and says why it could not as a `DocumentWriteError`: read-only, access lost, a destination that
  only exports, another write to the same address, a failure before writing - or `outcomeUnknown`, where the
  provider cannot say whether the bytes landed.
  [Update a selected document](docs/interface/asking-the-platform.md#update-a-selected-document)
- **A scenario a test repeats; a second window in a test's application.** `TestScenario(id:intent:page:steps:)`
  names a page and its steps once, and `run(configuration:)` plays them and returns each step's result.
  `TestApplication.openWindow()` opens one more window of the application's default window group, as *File ▸ New
  Window* does.
  [Repeat a scenario](docs/interface/testing.md#repeat-a-scenario),
  [Test a scene with two windows](docs/interface/testing.md#test-a-scene-with-two-windows)
- **A list with no room says so.** A list with items that stands with no room once its page settles says
  so in the log, once, under `Complaint.Code.emptyViewport`: its size, its parent and why - on every host and in a
  test window alike. A list in a column with no height of its own is one, on the platforms where a column gives it
  none; a list folded by its own `.height(0)` says nothing.
  [Collections](docs/controls/ItemsView.md#what-an-item-is)
- **A grid's tracks come as a list too.** `.rows(_:)` and `.columns(_:)` take any collection of `GridTracks` beside
  the runs written one by one, so a list worked out as the program runs needs no spelling out:
  `.columns(fields.map { .fixed($0.width) })`. An empty list says what `.columns()` says.
  [Grid](docs/controls/Grid.md)
- **One plan places a layout's views and says its size.** The arithmetic and `.measure` of a `Layout` are
  both handed a `LayoutContext` - the room offered as `proposal`, and the views - so a function of the
  application's, `plan(_ context: some LayoutContext<ID>)`, answers both: `placements: { context in
  plan(context).placements }`, `.measure { context in plan(context).size }`. Placed, `proposal` is the room the
  layout stands in, both sides known; measured, a side is `nil` where none is offered.
  [Layout](docs/interface/custom-layout.md)
- **A page stands its title at the bar's start.** `.pageTitlePosition(.start)` on the view a page shows - or from a
  state, `$position` - stands the title right after the way back and the sidebar's toggle, the actions at the
  other edge, on every platform; `.automatic` leaves it where the platform stands it: at the bar's start on a
  desktop and on Android, in its middle on iOS and on the Web.
  [Application and sessions](docs/interface/navigation-and-presentation.md#what-a-view-says-of-its-page)
- **A page answers whether its window closes.** `.onWindowCloseRequested { … }` on the view a page shows, or on an
  arrangement where a page stands, is asked before the window closes and answers `true` or `false` - after a
  question to the user where it wants one. Its user's request - the close button on a desktop, Back at the root on
  Android - and a program's close ask the same pages, once for every request made while they answer; a refusal
  keeps the window with everything in it as it stands. An iPad's scene swiped away, a browser's tab and the
  application quitting are not asked. In a test, `try await window.requestClose()` asks as the user does and
  answers whether the window closed.
  [Application and sessions](docs/interface/application-and-sessions.md#asking-before-a-window-closes)
- **A field's selection is a state.** `TextSelection(start:count:)` is the part of a field's text that is selected -
  the caret alone where it holds no character - counted in characters as a reader sees them on every platform.
  `.selection($selection)` on a `TextField`, a `SearchField` or a `TextEditor` carries it both ways: the field shows
  each selection written, and writes back the one its user makes by the keyboard, the pointer or a finger, the
  words first where typing moved it; `.selection(_:)` with a value places it once, and a count past the words' end
  is held to them, so `count: .max` selects the lot. In a test, `perform(.selectText(TextSelection(start: 1,
  count: 2)))` selects as a user does and `value(TextInputContract.selection)` reads it. A search field on WinUI
  keeps its caret to itself.
  [Controls and input](docs/interface/controls-and-input.md)
- **A link in a box, an action as its words alone.** A `Link` is always the platform's link and a `Button` its
  button; a link in a box, or an action as its words alone, is painted - once for the application by a keyed style,
  `Style<Link>(.boxed)`, `Style<Button>(.wordsAlone)`, which takes none of the states `Style<Button>()` gives every
  other button. [Links](docs/controls/Link.md)
- **A toolbar standing in content.** `Toolbar { … }` is a page's bar as a view: it stands where it is written, as
  wide as its room, and holds what `.toolbar { }` holds - buttons, toggles, menus, words, room and groups, an action
  behind More - each platform showing it with its own bar. Its look is a bar's (`.barBackground`,
  `.barForegroundColor`, `.barItemLook`, `.barGroupSpacing`, `Style<Toolbar>`), its items wear the styles of a
  bar at a page's foot, and holding nothing it takes no room.
  [Navigation and presentation](docs/interface/toolbars-and-menus.md#a-toolbar-in-content)
- **A button's own content.** `Button("My account", action: open) { … }` stands views of your own in place of the
  button's words and picture - passive ones: words, pictures, shapes and their layouts - while the button stays one
  control, pressed through its content and named by its words; in a menu and on a bar it shows its words and its
  picture. Content is written in the initializer, after the action - `Button("…") { action } content: { … }` where
  the action is written in place; a button's first closure is always its action, and a view written there is an
  action whose result the compiler warns is unused. `.controlState(_:of:)`, on a view or in its style, says how a
  part looks while the button holding it is in a state, with no content made again. A host makes the control anew
  as content comes or goes (`ControlContentElement.showsContent`). A button with a `.menu` takes content the same
  way, the arrow beside it; a `Menu` shows its words and its picture, and holds none. A control of your own that
  holds content says its `contentOwner`.
  [Interaction and actions](docs/controls/ControlContent.md)
- **A toggle's own content.** `Toggle("Notifications", isOn: $on) { … }` stands views of your own where the
  toggle's words stand - its switch or its box beside them in every form, its button's face in `.kind(.button)` - on
  every platform. A tap on the content does what a tap on the words does; a part follows the toggle's value with
  `.controlState(.on, of: Toggle.self)` and `.off`; content follows a toggle's words, so a toggle of no words takes
  none. In a menu and on a bar the toggle shows its words.
- **A link's own content.** `Link("Documentation", address: a) { … }` stands views of your own in place of
  the link's words on every platform; its address, its one opening and its name - its words, named anew as they
  change, the content left standing - stay the link's. In a menu and on a bar the link shows its words.
- **An inset along any edge.** `.safeAreaInset(edge:spacing:) { … }` stands a view along the top, the foot, the start
  or the end of any view, which keeps clear of it - several at once, the last written the outermost. A `ScrollView` and
  an `ItemsView` take `.ignoresSafeArea` themselves, so their rows pass under a bar or an inset, the first and the last
  stopping clear, and the edge there shows as `.scrollEdge(_:at:)` says. Written from a state, `.scrollEdge($edge)`
  builds nothing again, so a field in an inset keeps the keyboard. Written on a stack, tabs or a sidebar view, an
  inset is the arrangement's own: it stands around the pages and stays through a push or another tab. In the contracts
  `LayoutContract.ignoresSafeArea` is `SafeAreaElementContract.ignoresSafeArea`, worn by a scroller too.
  [Insets and scroll edges](docs/interface/layout.md#insets-and-scroll-edges)
- **A tab view hears the user's selection.** `TabView.onSelectionChanged { }`, and its `policy:` form,
  runs once after the tab the user chose is written - with `.selection(_:)` or without, written before it or after;
  the application assigning the selection, or the user choosing the tab already shown, is heard by none. The tab
  the user chose lands on the selection as the user's, so a converted state takes it by its way back as a gesture.
  [Tabs](docs/interface/navigation-and-presentation.md#tabs)
- **A toggle's words take a font.** A switch's, a check box's and a toggle button's words take `font` and
  `isFontAutoScalingEnabled`, as a text's do, and stand in the platform's own font where the toggle says none.
  [Choices and ranges](docs/interface/controls-and-input.md#a-picker-or-tabs)
- **The room between a row's dots is its own.** `PositionDots.spacing(_:)`, a value or a state, sets how far apart
  the marks stand whatever size `.dotSize(_:)` gives the dots; until it is said, their size is that room too.
  [A place in a sequence](docs/controls/PositionDots.md)
- **Nine platform icons for a panel's acts.** `PlatformIcon.maximize` and `.restore` - two arrows apart and together,
  corner to corner - `.splitRight` and `.splitDown`, `.newWindow`, `.move`, `.preview`, `.save` and `.unlock`, a
  padlock standing open beside `.lock` - `Label("Lock", icon: locked ? .lock : .unlock)` - each drawn by its
  platform: an SF Symbol, a Segoe Fluent glyph, the GNOME theme's symbolic icon (the host's own where Adwaita has
  none), a Material Symbol on Android, and StateUI's own on the Web. [Images and media providers](docs/controls/Image.md)
- **A toggle as a button.** `Toggle(...).kind(.button)` is a button that stays pressed while it is on - AppKit's
  on/off button, UIKit's selecting button, Android's and WinUI's `ToggleButton`, GNOME's toggle button, the Web's
  pressed button. In a `Toolbar` a toggle saying no form takes it, as a bar draws a setting.
  The button shows its label's picture as a button does, and `.shows(.iconOnly)` stands the picture alone, its words
  naming it; a switch and a check box still leave a picture out, which is said. [Controls](docs/interface/controls-and-input.md)
- **A toggle's button stands in a box and places its picture as a button does.** `Toggle` wears `BorderElement`,
  `PaddingElement` and `IconPlacementElement`: `.background`, `.stroke`, `.lineWidth` and `.shape` draw its button's
  box, `.padding` keeps room inside it, and
  its label places its picture. A box the tree paints is the button's face on and
  off - the platform's on look, filled in the tint, stands only where nothing is painted; a style's `.controlState(.on)`
  gives one of its own. A switch and a check box draw their own control and leave these out, which is said. In a
  `Toolbar` a toggle saying no form or style is as plain as the tools beside it: it shows its state by a picture for each, or by a fill its
  style gives while on. [Controls](docs/interface/controls-and-input.md)
- **A picker's values show by pictures.** `Picker(values, selection: $x) { … }` takes a `Label` for a value, its words
  with their picture, `icon: nil` for one with none; `.shows(_:)` asks for the words or the
  picture alone, words out of sight still naming the value to a screen reader. A picker in a menu or on a bar shows
  them too, but in Android's and GNOME's menus, which hold words alone. An iPhone's segment draws one of the two alone, and a browser's list words alone.
  [Choices and ranges](docs/interface/controls-and-input.md#a-picker-or-tabs)
- **A picker as a bar of tabs.** `.kind(.tabBar)` is the platform's bar of tabs standing by itself: floating glass at a
  page's foot on an iPhone and a Mac. It selects a value and shows no pages. A `switch` over `PickerKind` of your own
  takes the new case. [Choices and ranges](docs/interface/controls-and-input.md#a-picker-or-tabs)
- **A label's picture on any side of its words.** `Label("Photos", icon: "photos.png").iconSide(.top)`, or from a state;
  `.automatic`, the default, is before the words on a page, and in a `Picker` where the platform's control puts a
  value's picture. `IconSide` gains the case, `.automatic`, which a button reads as `.start`, and `allCases`; a `switch`
  over `IconSide` of your own takes the new case. [Words with a picture](docs/controls/Label.md)
- **On Linux a tabbed view's tabs show their pictures** beside their titles.
- **A picker on a bar.** `Picker(values, selection: $x)` written in `.toolbar { }`, in a bar's group or in a
  `Toolbar` is a button saying the value it holds - its placeholder while it holds none - whose menu offers the
  values as one group, the held one checked; a choice there writes the selection and the button says it, as it does
  a write of the program's. Its form and its words' look are left out there, said by name; a bar's overflow holds its
  values. [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)
- **A search on a bar.** `SearchField($query)` written in `.toolbar { }`, `.toolbar(.bottom) { }` or a `Toolbar` is a
  search on that bar. `.toolbar(.searchEdge) { … }` is the bar the platform searches a page from - the foot on an iPhone,
  the top elsewhere - and `.collapses(.always)` stands it as its magnifier however wide the bar. On the top bar it is
  the toolbar's search item at a Mac's toolbar's end, kept in sight as other items give way, the
  system's search controller on an
  iPhone and an iPad, the bar's search action on Android, the search box in a Windows title bar's middle, a
  magnifier revealing a search bar under GNOME's header bar, a field at a browser's bar's end folding into its
  magnifier where room runs out. What the user types lands on the state and the program's words stand in the field, neither
  describing the page again. Use `.isFocused(into:)` to react before the first letter. A control handle
  can request and release focus on the bar. On Android a focus request opens the field behind the magnifier.
  A page holds one on its two bars, a `Toolbar` one of its own; a second one and its look are
  left out and typing heard by `.onTextChanged` keeps it off, said by name; no `ToolbarGroup` takes one. A host reports
  the edge with its device (`HostDeviceInfo.searchEdge`) and lays a strip's search out by `BarPart.search` and
  `BarSearchFold`. An
  extension's element that raises no event for a value the user changed reports it with `ControlReports.report(_:_:)`.
  Ending the search the platform's way - cancelling it, collapsing it, its toggle - empties the state with the field.
  [A search on a bar](docs/interface/toolbars-and-menus.md#a-search-on-a-bar)
- **A link in a menu and on a bar.** `Link("Documentation", address: …)` written in a menu, a context menu, a page's
  bar, a bar's group or among a panel's tools is the command opening its address, as a link on a page does - the
  address a state holds is the one it holds when chosen; `.placement(at: .overflow)` and `.hidesWithSidebar` place it
  on a bar, as they do a button. [Menus](docs/interface/navigation-and-presentation.md)
- **Room on a bar.** `Spacer()` written in `.toolbar { }` is the bar's own room - its flexible space, or with
  `.width(12)` its fixed space - where the bar keeps room among its items (a Mac's bars, the bar at a page's foot on
  iPhone, iPad and the Web). [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)
- **A spacer asks a length and keeps it while there is room.** `Spacer().preferredWidth(24)` in a row,
  `.preferredHeight` in a column - or either from a state, `$gap`, which travels: a stack only as long as its
  children counts the gap, in more room every spacer grows from the length it asks by the same amount, and short of
  room the spacers give it back in proportion, down to their least, before any words in the row yield. A row that
  wraps breaks its lines at it. Every platform, the browser's own flexbox on the Web, gives the same numbers.
  [Spacer, Surface and Separator](docs/controls/Spacer.md)
- **Words in a menu head its section.** A `Text` written in a menu - a context menu, a menu bar's, a button's - is
  the heading of the section it starts: a line parts it from the entries before, the entries after it to the next
  line are its own, and a heading over nothing stands as nothing. A Mac shows a section header, an iPhone's and an
  iPad's context menu its section's title, GNOME its section's label, the Web a group labelled with the words; the
  iPad's menu bar, Android and Windows show the line alone.
  [Menu bars and context menus](docs/interface/toolbars-and-menus.md#menu-bars-and-context-menus)
- **A choice in a menu is a `Picker`.** `Picker(sizes, selection: $size)` written in a menu - a menu bar's, a context
  menu, a button's - stands there as its options, a group of their own, the selected one checked as each platform
  marks a choice of one: a Mac's checked items, an iPad's and an iPhone's menu of single selection, Android's
  checkable group, WinUI's radio entries, GNOME's radio items, the Web's `menuitemradio`. Choosing another writes it
  through the binding before `.onSelectionChanged` hears it; the checked one chosen again says nothing, and a row the
  menu showed before its options moved chooses nothing. A choice in a submenu is `Menu("Sort") { Picker(…) }`.
  [Menu bars and context menus](docs/interface/toolbars-and-menus.md#menu-bars-and-context-menus)
- **A link's words may be a state's.** `Link($caption, address: "https://…")` and `Link($caption, address: $page)` show
  the words a state holds, written by the host as they change, with no render - as `Button($title)` does; each of
  the words and the address follows its own state. [Links](docs/controls/Link.md)
- **`stateui` builds side by side.** Two builds run at once where each writes a folder of its own - an application
  for two hosts, two hosts' suites, a suite beside an application - where one build held the machine before. A build
  holds its SwiftPM scratch folder, a suite and an application's launch the device they work on, and a build waiting
  says for whom; two runs of one host's suite, and everything on one device, still take turns.
- **A plan runs its suites at once.** `stateui repo test --plan portable` and `--plan native` run as many of their
  suites at a time as the machine carries - one for every two processors and every four gigabytes of memory - where
  they ran one after another; what the suites say is still told in the plan's order, each suite whole, and a
  suite's end is said the moment it comes. The library's tests run in processes side by side.
- **A conformance round takes several hosts.** `stateui repo conformance run --host appkit --host uikit --host
  android --host web --changed --record` runs the hosts' families at once and renders the documents once after
  them, where each host was a run of its own that rendered them again; `--device`, once a device, goes to the host
  it is a device of. A round's phases stand under their host (`host:appkit tests`), one host's too, and a round
  no longer holds a host's API records: the host's own suite and `stateui repo api check --host <host>` do.
  A host worked on another machine joins the round - `--host winui --host gtk --device "Windows 11" --device
  Ubuntu` beside the Mac's own - each on the machine named for it, a machine working one host of a round; that
  machine runs the families alone (`repository/conformance` takes `documents`, `false` there), so a guest no
  longer builds the root's tests to hold documents the Mac holds itself. A machine not named, or a name that is
  no machine working the host, is refused before any host starts.
- **A guest's tool Parallels lost is started again.** Where `prlctl exec` loses the guest's `stateui` before running
  it (`PrlJob_GetResult`, `PrlJob_GetRetCode`) - most often where two guests are asked at the same moment - the tool
  starts it anew, five times in all, where the work failed saying "The served stateui ended its output"; a
  connection once opened is never asked twice.
- **Reading a project never waits for a build.** `stateui` asks SwiftPM for an application's description in a
  scratch folder of its own (`.build/describe`), so a project is read at once beside a build or a test run of that
  application, where it waited until they ended.
- **A toggle may stand its control alone.** `Toggle("Wi-Fi", isOn: $wifi).shows(.iconOnly)` takes its words out of
  sight - they still name it to assistive technology - and any other choice shows them; on a bar it chooses as an
  item's does, and a menu, which always shows an entry's words, leaves it out by name.
- **A toggle turns from the keyboard.** `Toggle("Ruler", isOn: $ruler).keyboardShortcut("r")` turns it while its
  window is in front, as a click does - against what it shows, whoever turned it last - its control holding the turn
  and `.onToggled` hearing it once; written in a menu or on a bar the shortcut stands beside the entry or on the item.
  A host turns it through `RuntimeToolkit.turn(_:)`, which every toolkit now gives.
- **An image draws an icon of the platform's in its `tint`.** `Image(.platform(.star)).tint(.orange)`, from a state
  too; where none is said the icon stands in the color of the words around it, as before, and a picture of the
  application's keeps its own colors. A `Label`'s `textColor` colors its icon as its words, as a button's does.
  [Images and media providers](docs/controls/Image.md)
- **`Label` is words and their picture.** `Label("Home", icon: .home)`, its
  words from a state too, `Label($status, icon: .refresh)`: a control's description, and a view of its own; among views StateUI composes it the same on every platform, its
  picture before its words in a row, the words naming it to a screen reader; on a page's bar it is the bar's own
  words with their picture. A glyph stands at the platform's size and a file at its pixels unless `.iconSize(_:)`
  writes the square; the two stand in the row's middle, 6 points apart unless `.iconSpacing(_:)` says otherwise - both left out on a bar,
  by name. Its words take a text's look, its row a padding, a border and a background.
  [Words with a picture](docs/controls/Label.md)
- **A setting in a menu or on a bar is a `Toggle`.** `Toggle("Show Ruler", isOn: $showsRuler)` written in a menu is
  the menu's entry for it, checked as the state is, and on a bar - in a group of one or of several - its two-state
  item; `.placement` and `.hidesWithSidebar` place it there. A choice writes the state once, before `.onToggled` hears
  it, and the application's write is heard by nobody; being enabled may come from a state too. A form or a tint
  written on it is left out, said by name; a handle, a gesture or no words keep it out, said so too. An entry or an item given a picture or a keyboard shortcut is still
  written `MenuToggle` or `ToolbarToggle`.
  [Menu bars and context menus](docs/interface/toolbars-and-menus.md#menu-bars-and-context-menus)

- **A run's words from a state.** `TextSpan($status)` shows the words a state holds: the run reads them as it is
  shown, so a write changes that run's words alone and builds no view again.



- **Resizable split views.** `SplitView(.horizontal) { … }` and `SplitView(.vertical) { … }` arrange panels with adjustable dividers. A panel's `.splitLength` sets its initial share or length. `.dividerThickness` reserves the gap, and `.divider { … }` supplies its appearance.

- **A view the hand holds is in `.dragging`.** `.controlState(.dragging) { $0.scale(1.18) }` on a view with its own
  drag, `.interaction(.drag(…))`, is its look while the hand holds it: from the drag taking it - after the long press
  where it begins so - until it is lifted, taken away, thrown or its drag goes. It comes after `.disabled` and before
  `.pressed`, and `.onControlStateChanged` hears it once each way, never for the hand's moves. The host layer tells
  it as `ViewContract.heldChanged`. A control state's change - a press, a bound `isEnabled` - no longer builds the
  view that returned the control.
- **A control state covers a property a binding carries.** `.scale($zoom).controlState(.pressed) { $0.scale(0.94) }`
  shows 0.94 while pressed, where the binding's value showed and the setter was lost; the binding's channel goes on
  for every other view, a movement of it, `stop()` and a sampling engine, and the control shows the channel's value
  again as the state leaves.
- **A custom layout placed by no parameters.** `Layout(items) { … } placements: { context in … }` is a
  layout worked out of its room and its views alone, with `.measure { context in … }` for a size of its own: no
  state is lent, none is made, and the host carries no channel for it. It is placed again when its room changes,
  a view measures otherwise or a state named in `.following(_:)` is written; where another description puts a view
  elsewhere, the view travels there as in any `Layout`. A layout whose parameter never moved
  - `parameters: $still` - is written so. Its parameters' type is `NoLayoutParameters`; `LayoutParameters` now refines
  `LayoutAxes`, what any layout is placed by, and an application's own parameters change no line. What needs real
  parameters does not compile on such a layout: `.samples(\.parameters)`, `.axis(…)`, `.onSettled`.
- **An engine samples a state.** `.engine(sampling: $x, $y) { cycle, x, y in … }` runs before a frame is shown and
  is handed where each state stands on it: a `MotionSample` each - `value`, the `destination` the host is taking it
  to, `velocity` in the value's `Velocity`, and the frame's `time` - all of one frame, in the order the states are
  named. It runs once every state named has a sample and again when one changes, its speed included; it answers
  `.wait` or `.again`. What it writes is shown on the same frame. A field that is an axis of its state is sampled
  as that state's own number, and `sample.reach(_:)` says where a law alone would carry the value, of a sample kept
  after its view left too. An engine and a layout's `placements` command no channel: `motionChannel?.move(to:)` and
  `stop()` are refused there and said - a handler commands a channel.

- **A binding's channel: `motionChannel`.** `$width.motionChannel` is the channel a state moves on, there while
  something consumes the state - a view showing it, an engine or a reading sampling it, a hand moving it:
  `try channel.move(to: 200)` sends the state there - every view showing it together - and answers the movement, and
  `try channel.stop()` stops it where it stands. It is nil while nothing consumes the state, so
  `try $width.motionChannel?.move(to: 200)` moves the width if it is consumed and writes nothing otherwise;
  `width = 200` is the write that holds shown or not. A field has a channel of its own, and a field that is an axis of
  its state the channel of that axis alone. A `MotionChannel` kept past the state's last consumer refuses, with
  nothing written. On a state an engine animates, `.none` puts it at its destination at once. Commands sent in one
  handler before a frame has passed are heard in their order, each with its own motion and result - under a hand that
  waits too.
- **One state for a view that travels and a view that sets it as it stands.** `Rectangle().width($limit)` beside
  `Slider(0.5).maximum($limit)`, mounted in either order: the bar travels to a new limit, and the slider's maximum
  is the new limit at once. A state handed to both was refused with a complaint; a state an element's own host
  feeds still is.
- **A law for a binding: `.motionLaw(_:for:)`.** How a state's destinations travel is declared once, on any view, for
  the binding: `.motionLaw(.eased(.milliseconds(300)), for: $width)`. Every view the binding is handed to moves under
  it together; a plain write, and a `move` that names no motion, travel under it, and where no view declares one the
  state travels under the application's law. `@State(motion:)` is gone: declare the law for the binding. A field takes
  its own, `for: $table.zoom`, and so does a conversion's result. Places that declare different motions for one
  binding are said once: until they agree its writes land at once and a movement of it answers the new
  `.notStarted(.conflictingDeclarations)`, `.none` alone going through.
- **A view's property is read by its key: `samples(_:_:_:)` and `samples(_:into:_:)`.** `Slider($level).samples(\.value)
  { shown in … }` hands the closure what the thumb shows, on its way too, and `.samples(\.width, into: $shown,
  .every(.milliseconds(100)))` reads it into a state at a cadence. The key is a key of `SampleKeys`, so a
  key of another kind of view or a value of another type does not compile. A reading begins with what the view
  shows at rest, delivers only a value that changed, and reads what the control shows - a scroller sent past its
  end reads its end. A state read into lands at the value read; naming another state begins the reading again,
  and that state is handed what the view shows. A view that comes to show nothing of the property delivers
  nothing. A reading into the state that moves the property, into one that state is worked out of, or into a
  conversion's result is said and reads nothing, and so is one of a property the platform does not show on that
  view. A control of an application's own names its property's key with `SampleKey`.
- **A reading is taken once its frame is shown.** `.samples(…)` delivers a reading after the frame it reads is
  presented - never a frame ahead of the view - and before a movement's `result()` is answered, so whoever awaited
  the movement finds the last reading taken. A reading held back by its cadence keeps no frames running: the display
  rests until the window's end, where one frame delivers what stands.
- **A stop takes where the views stand.** `try $width.motionChannel?.stop()` stops every view showing the state
  where it last stood, the state holding that value as the call returns; it throws, and the movement goes on, where
  the state refuses that value or is a conversion's result with no way back, and a state at rest is left alone.
  A movement of a conversion's result goes back to
  its sources by `back:`, whole or not at all; with none it answers `.notStarted(.readOnlyConversion)` before anything
  is written.
- **A control on a field that is an axis is that axis.** `Slider($table.zoom)` beside a layout on `$table` shows the
  field on every frame of its way, a drag of it moves that axis alone, and a movement or a stop through
  `$table.zoom.motionChannel` is that axis's.
- **A view the hand has taken taps nothing as it is let go.** A drag of the view's own -
  `.interaction(.drag(_:begins:))` - takes the press it began from, as a pan does: a view lifted by a long press and
  put down where it stood is no longer tapped open by its release, whatever its platform tells.
- **Two views of one transition id are one to the eye.** `.transitionID(_:)` shares a view's presentation on its page:
  as a view of that id leaves and one of the same id comes elsewhere on the page in the same change - in another
  holder, or another kind of view in its place - the one coming takes over from the one leaving where it was drawn,
  how fast it was moving and its corner, and grows onto its own place under its own `.motionLaw(_:)`; going back
  during the movement turns it from where it has got to, as fast as it was going. The two stay two views, of any
  kinds: what is shared is where each is drawn, its size and its corner. `.transitionScope(_:)` on the same view
  narrows where the views meet to those naming the same scope, so a component's title written once meets only the
  title of the same card; a scope with no transition id is said. A transition id is what a view is drawn as, not who
  it is: `.id(_:)` and a `ForEach`'s items share nothing, and among the same siblings one `.id(_:)` on two views of
  one kind is one view continued. One change carries as many transition ids as it holds: a row of tiles laid out again
  as a grid sends each tile onto its own cell, with no `Layout`. Where no single partner is found - none, two of
  one id, another window or page, a view coming with a `Layout` laid out in a room of nothing, which places
  nothing - each goes by its own `.transition(_:)`; a transition id standing on more than one view of the page as the
  change runs - two leaving, two coming, or one staying beside them - is said once where `Complaints.route` sends it,
  else to the host's log, else on the standard output; a view coming with the `Layout` that places it - a card
  coming back from its detail into its deck - is one with its partner. A host compares no value: the core hands it
  numbers. On its way the entering view is drawn in front of what it passes over - every sibling in a stack, what
  stood before it in a layout that layers its children - until it lands. Where the layout that held the leaving view
  keeps a view that leaves - a stack, a grid, a ZStack - the two are drawn as one: the leaving one goes along onto
  where the entering one lands; they cross over near the smaller, a rounded corner - a rectangle's, a layout's rounded
  shape - going from the one's to the other's as drawn, whatever either is scaled to, and only the one in front, the
  larger, fades, so the two never let through what lies under them. What goes along is the view with the transition
  id, with what it holds: anything else that left with it - a caption under a picture - stands where it is drawn and
  fades out there, so a view meant to travel whole has the id itself.
- **For a host: a layout draws its children in one order.** `DrawingOrderArithmetic.of(_:placedBy:inFront:)`, and
  `TravelingPlaces.drawingOrder(of:placedBy:)` over the children's mounts, replace
  `ZStackArithmetic.drawingOrder(of:placedBy:)`: a run's ranks, else the tree's order, and last a child a shared
  entry carries in front (`TravelingLayouts.drawsInFront`). `NativeElement` gains `orderChildren()` - draw the
  children again in that order, at once, with nothing placed again. The order covers the views kept as they
  leave too: `TravelingPlaces.drawingOrder(of:kept:placedBy:)` takes every view a layout presents by its mount,
  in the order they stand (`MountedElement.presentedMounts(item:)`), and stands each kept one after the view it
  stood after (`DrawingOrderArithmetic.of(presented:placedBy:inFront:)`) - one place on every host, where each
  drew it its own way before; a host's layout is told its kept views with their mounts. A driver's
  `drawingOrder(of:)` reads the views a layout presents, the kept ones among them.
- **For a host: a custom layout's first pass asks its program.** A host's custom layout view stands its children
  by `MountedElement.placementInRoom` in the room of the pass that lays it out - the run shown where it places
  every child the layout holds, else its program asked then - and takes that run without asking for another
  pass: each child's first place is its program's, never across the layout's room.

- **A change says how what it started ended.** `Control.presentationChange { ... }`, on the handle of any view, runs
  the writes at once and answers a `PresentationChange`: `applied()` waits until the host took them, and `settled()` until
  every movement they started under that view has ended - `.settled`, `.interrupted` where one did not come to rest
  where it was sent, or `.notPresented` where nothing shows the view. It watches the properties the writes
  move under a view's own `.motionLaw(_:)`, the places a layout carries its views to, the entry of a view the writes
  bring, the exit of one they drop, the numbers of states the writes change that the view shows, and in a custom
  layout each view they send to another place; a movement started later is no part of it, and it stops nothing. For a host:
  nothing to write - a render carries the change beside its patch (`HostRender.changes`) and the host layer answers
  it.
- **A view's handle says how it stands now.** `Control.presentationSample()`, on the handle of any view, answers a
  `PresentationSample`: `layoutFrame`, where its layout puts it; `presentationFrame`, the rectangle around what is
  drawn of it; and `translation`, `scaleX`, `scaleY`, `rotation` and `opacity` as it is drawn at that moment -
  mid-movement, where the movement has got it to. One reading, following nothing; a view not yet laid out or no longer
  shown throws. For a host: `NativeElement.frameNumbers()` hands the numbers a frame report says, on demand, and the
  host layer answers the act (`ViewContract.presentationSample`).
- **A view says how it comes and goes.** `.transition(_:)`, on any view, names the effect the view comes from as the
  tree gains it and the one it goes to as the tree drops it: a `TransitionEffect` - `.opacity`, `.translation(x:y:)`,
  `.scale(_:)`, `.outside(_:)` out of sight, combined in the order written - in a `Transition`, `init(enter:exit:)` or
  `symmetric(_:)`. The view travels from the effect to how it stands, under its own `.motionLaw(_:)`, else the
  application's, in place of the fade a view joining a standing layout otherwise comes with. It enters as it joins
  what already stands, and with `initialAppearance(true)` as it appears with its page too; given to a view already
  standing, a transition moves nothing. A view the tree drops is the application's no more at once - the views around
  it take its place - and is drawn until it has gone to its exit's effect, two seconds at most, where the host keeps a
  view as it leaves: on every host, in a stack, a grid and a ZStack. A view that comes back under the same `.id(_:)` -
  a name, a number, a UUID - or as the same item of a `ForEach` while it is still leaving goes on from how the leaving
  one is drawn, at its speed - another view, with its own state and handlers. A view holding a web view or a map goes
  at once on every host: its engine would run on for as long as it was drawn.
- **A gesture taken away ends once, as cancelled, the same on every platform.** A press, a pan, a pinch, a value
  under the hand and a view the hand carries each end as `.cancelled` when the platform takes the touch, a scroller
  around the view begins to scroll, or the view stops being a target - disabled, or drawn at no size: no tap, no
  swipe, no throw, no dismissal. It is told once, and nothing more of that touch is heard, though the view be a
  target again before the touch ends. A view's own `.press` effect lets go as the hand takes the layout it stands
  in. A view drawn at no size - its own scale or a holder's nought - is under no hand. In a test,
  `.cancelPress` takes a press away; every host's conformance driver takes one away by its toolkit's own
  cancel.

- **A view thrown away.** A drag's `.dismissal(directions:threshold:motionLaw:)` lets the hand throw the view out of
  the room that holds it; `.onDismissed` hears a `Dismissal` - the way it went, the hand's speed - once it is out,
  on any view. A press catches a view on its way out, and a view nobody removes comes back.
- **A view answers the hand itself.** `.interaction(.press(values:_:))` draws a view by the `PresentationOffset`
  its effect answers for a `PressUpdate` while a press stands on it - moved, turned and scaled about its middle,
  only the `PresentationValues` it names. `.elasticPress()` is the press most views want: the view grown a
  little, pulled toward the finger and stretched the way it is pulled, on a spring of its own. A press is
  watched, never taken.
  `.interaction(.drag(_:begins:))` gives the view to the hand along its `Orientations` - at once, after a long press,
  or by a first move its one axis leads (`DragStart`) - over what stands beside it, and back onto its place let
  go. Neither moves a state.
- **A layout measures its views.** Each of `context.subviews` answers how large its view is in a room offered:
  `view.sizeThatFits()` the size it takes by itself, `view.sizeThatFits(width: 200)` the size its words
  take wrapped to 200 points, as a `Size`; `firstBaseline(width:height:)` where its first line rests. A view is found by
  its place or by its item's identity (`context.subviews[id: item.id]`). A layout that measures is worked out again
  when a view of it is sized anew.
- **A custom layout says its own size.** `.measure { context, parameters in ... }` answers the layout's `Size`
  from the room offered (`context.proposal`) and its views; without it the layout takes the room it is given, as
  before. A row that becomes a column where the room runs out is one layout of the same views, each keeping its
  state and the keyboard.
- **Every layout's children can be bodies.** `.layoutBodies(_:)` on a `VStack`, an `HStack`, a `Grid` or a `ZStack`
  says how each child comes onto a new place - `.onChange(...)` on a spring when the tree changes the
  layout, `.followsLayout(...)` also when the place moves on a frame, `.none` at once - and
  `.layoutBody(_:)` says it for one child, which wins. A layout that says neither moves its children under its
  `.motionLaw(_:)`, as before.
- **An interaction of its own.** `Interaction`, `InteractionGesture`, `InteractionUnit` and `InteractionRelease`
  are values: nothing is recognized or timed until a view wearing one stands. A value given no `.range(_:)` has
  no end. `.release(.nearest(_:))` comes onto the nearest rest with no throw, and `.release(.stay)` leaves the
  value where the hand left it.
- **The hand moves a state on any view.** `.interaction(_:)` is every view's: a rectangle moved by
  `.translationX($offset)` and given `.interaction(.value($offset, gesture:
  .translation(.horizontal)).range(0...240).snaps([120]))` is dragged between three places with no handler and no
  view built, and a button writing `offset` sends it on the same value. A state nothing draws is carried for the
  hand alone. `.containerLength` is the view's own length; `.frontItem` is a custom layout's, and is refused
  elsewhere.
- **A write of the program under the hand.** `Interaction.programWrites(_:)` takes an
  `InteractionProgramWrites`: `.interrupt`, unless said - the value written travels where the program sent it from
  under the hand, and the gesture holds its other values on - or `.deferLatest` - the state is going where the
  program sent it at once, the value stays under the hand, and let go it travels where the program sent it last. A
  write of another number of the same state leaves the hand its own either way.
- **Snaps with no range.** `.snaps(.every(1))` on a value given no range is every whole number, worked out and
  never listed, and a list stands as written; only `.endpoints` needs a range.
- **A view's two rectangles.** `\.layoutFrame` is where the view's layout puts it, and `\.presentationFrame` the
  rectangle around what is drawn of it - every step of its way to a new place, and its own `.scale`, `.rotation`
  and move. Each has its key, so one view is read into two states: `.samples(\.layoutFrame, into: $placed).samples(\.presentationFrame, into: $drawn)`.
- **A custom layout follows a state an engine works out.** `.following($tilt)` runs the arithmetic at a write of
  where the state is going, as before; where it needs where a value stands on its way, an engine sampling it writes
  a state the layout follows - `.engine(sampling: $tilt) { _, tilt in leaning = tilt.value; return .wait }` with
  `.following($leaning)` - and the arithmetic runs with it on that same frame.
- **A test winds its window's time by hand.** `TestWindow(clock:)` takes a `TestClock`: the page mounts moving no
  time, `element.send(_:)` does an act and waits for nothing, `window.flush()` runs the work that is ready at the
  present time, and `try await clock.advance(by:)` moves the time on a display frame at a time. A movement travels
  only as far as the test advances the clock, so a test stops half-way, reads, interrupts and goes on, with no
  waiting. `perform(_:)` in such a window fails and names `send(_:)`; an ordinary window works as before, and sends
  and flushes too.
- **A press in phases.** `UserAction` gains `.pressDown(at:)`, `.drag(to:)`, `.lift` and `.cancelPress`: a pan at
  the speed the clock gives its moves, its end or its being taken away, and - let go where it went down - a tap or a
  click.
- **What a view presents.** `element.presentation()` answers a `TestPresentation`: the view's opacity, translation,
  scale and rotation where a movement has got them to, whether it takes input and how assistive technology meets it.
  Its `id`, a `TestViewID`, may be kept and asked again with `window.presentation(_:)`, and `generation` tells one
  mounting of a view from the next.
- **An `@Observable` model's properties are bindings.** A model another package owns is held in a `@State` as it
  is - the deprecation warning on that line is gone - and `$player.title` is a `Binding<String>` to that property:
  `TextField($player.title)`, `Slider($player.progress)`, a child's `@Binding`. The model's own writes are heard
  while something shows the property, a reader of one property is built again for that property alone, a control's
  report runs the setter once and stands at what the model kept, and after `player = ExternalPlayer()` the same
  bindings edit the new model - a movement under way ends `.detached`, and a hand holding the old model's value
  lets go. A conversion of a model's property takes the user's choice through its `back:`, never a program's write. An adapter of `@State` properties copying an
  `@Observable` model is no longer needed; one following a delegate or a stream is.
- **For a host: a state may come to be another model's.** `HostStateChange` gains `renewed`: the common host layer
  ends the state's animation unanswered and takes every lane a hand holds of it. A host that goes through
  `StateChannels.receive` has nothing to write.

### Fixed

- UIKit retains native symbol proportions on bars and tabs. A search appearing or disappearing
  under the title moves the page with it, respecting Reduce Motion.

- **VoiceOver meets a button as a button on iPhone and iPad.** A `Button`, a `Link`, a checkbox, a `Picker`, a `Slider` and a
  `TextEditor` with no `.accessibilityLabel` of their own were read as bare words or not at all, and a `Stepper` or a row of
  choices given a label lost its parts. A button with a menu beside its action keeps its `.accessibilityIdentifier`.
- **A test window places a grid's cell standing behind a branch in its own column,** and an overlay and a sheet over the whole window,
  as the application does.
- **A long list on iPhone and iPad tells its end and keeps its place** as iOS prepares rows ahead of the ones in sight: the end was
  sometimes never told, and an item scrolled to stood a few points off.
- **Back goes to the page before the one shown** where tabs stand on a stack, each tab with a stack of its own: it took the
  tabs away whole. Android's Back does so from a page hiding its bar in a sheet, too, instead of closing the sheet.
- **Android's Back stays on a page with no way back.** On a pushed page saying `.showsBackButton(false)` it closed the application.
- **A row that wraps keeps its line in its own room.** On a phone one row in five - a date beside its time, two buttons - broke
  onto a second line its page kept no room for, over what stands under it.
- **A search on an iPad's bar folds as its page says it now:** `.collapses` changed while the page stood took hold only as it was
  opened again; and one that always folds stands open while it holds words, which its magnifier hid.
- **A long text of many colors opens in half the time on Android:** neighbors of one size, font or color share its mark instead of
  carrying one each.
- **A word typed into a `TextEditor` no longer freezes a window on Windows.** In a stack holding a share of a grid the editor was measured
  anew at every pass, and XAML drew nothing from there on, at every second width of the window.
- **A window closed on an iPhone is followed by a new one.** `window.close()` left the screen black, and no link brought anything back.
- **`device.honors` answers for a control the application registers itself,** a map on Android, Windows, GNOME or the Web: it said no.
- **A bar over tabs offers its way out.** On Android, an iPhone and an iPad a tab whose stack stands at its first page
  has a Back button to the page before the tabs, and a sheet of tabs on a stack its close button on every platform. On
  Linux a tab's page saying `.showsBackButton(false)` keeps the user from leaving, where the button and the gesture let
  them. Tabs with none to show keep the bar they stand under - a stack's Back, a sidebar's button - and a plain page
  opened from an iPhone's More list has one Back, to the list.
- **An iPhone's More list no longer offers to edit the order of the tabs,** which the next change of the page undid.
- **A list on an iPhone taken to its top by a tap on the status bar stays there** as the keyboard shows or a bar changes.
- **A closed popover takes no shortcut.** A button in one stating `.keyboardShortcut` ran while nothing of it was in sight.
- **A shortcut on Linux works as soon as its control is shown,** where a toggle or a menu's entry shown later waited for a
  change of the page's title or bar.
- **A tab that comes later no longer opens by itself** in a `TabView` with no `.selection(_:)` whose selected tab went.
- **Return on the Web presses the button holding the focus,** not the page's main action. An open menu keeps Return from
  submitting a field behind it, Escape closes the front popover before a field behind it discards an edit, and a question
  keeps its own keys.
- **A menu's or a popover's own button closes it on the Web,** pressed while it stands open, as on every platform. A
  menu's opened another in every browser, and a popover's opened it again under a finger in Safari.
- **A menu or a popover opened in a sheet takes the user's click on the Web,** and the sheet's sidebar button works. Escape
  closes a context menu there without closing the sheet, a menu opened in a popover leaves the popover open, and a popover on a
  view in a closed one, on a covered page or in another tab waits for it, where it opened over the page shown. One open as its page
  is covered goes and comes back with it, and on a phone one coming with a page stands by its view, not across the screen.
- **A bar's search keeps the keyboard as its last letter is taken off,** where one that always collapses and began with words -
  a filter kept from the last time - folded into its magnifier under the hand on a Mac, an iPhone, an iPad and the Web.
- **A tap on a button of a toolbar standing in a list's row is the button's on the Web,** where it opened the row too, and a press
  on a choice of a `Picker` never chooses the value put in its place meanwhile.
- **The nearest context menu alone opens on the Web,** where a view's opened under its holder's; a sheet or a page coming over an
  open one takes it down, and a finger held for one opens it once and taps nothing as it lifts.
- **A row tapped in a list on a phone's page is a tap alone on the Web.** Half a second later its context menu opened, or its
  `.onLongPressed` was heard, over whatever the tap had opened; and the lift of a long press opened the row.
- **An arrow on a strip of tabs on the Web changes the tab alone,** not a page's command stating the same arrow too, and a
  shortcut held with Shift runs while a menu is open.
- **A menu of a Mac's toolbar open while the bar changes runs what it shows,** where an item could run the one that came
  into its place.
- **A toolbar in content with a context menu runs its own actions on Android** after the menu was open.
- **An iPad's application survives its scene coming back with a popover open,** and the question it asked is answered.
- **A tab opened from the More list on a phone is heard** after the tabs were few and grew many again.
- **A `DatePicker` and a `TimePicker` stand in a row on iOS.** Beside anything in an `HStack` each asked for an endless
  width and stood past the screen; each asks for its own, and for another as its value changes: a day no longer turns
  into `10/11/2027`, nor the time beside it into a second line.
- **A sidebar's foot stands still as it first slides in on iOS.** Held by `.safeAreaInset(edge: .bottom)`, it traveled down
  from the top, or up over the home indicator, the first time the sidebar opened.
- **An inset's ground is tinted by as much of its page's color as the page lets through on Windows.** Over a window
  blurred in a faint color a sidebar's foot stood as a bright band.
- **A picker on Linux follows the calendar's arrows.** A month or a year turned took the calendar's own day with it, and
  a click on that day there told nobody: 15 January could not be picked after 15 July.
- **A value a state refuses is no event.** A control's handler heard a value its state had refused and the control had
  gone back from, one reported through a state the control was no longer tied to, and one for a model, or a place in its
  list, that has gone; so did a picker's, a tab's, a list's and a menu's setting's. A control over a conversion with no
  `back:` shows its value and takes no choice: where its handler wrote the source, `Toggle(isOn: $mode.convert { … })
  .onToggled { mode = … }`, say the way back, `convert { … } back: { … }`.
- **A page of a tab shows its toolbar without a stack.** On an iPhone, an iPad and Android the `.toolbar { }` of a page
  standing in a tab with no `NavigationStack` showed nowhere, and on an iPhone and an iPad its `.toolbar(.bottom) { }`
  neither. Each page now has a bar of its own, as a window's page has.
- **A sheet's page shows the bar at its foot everywhere.** On an iPhone, an iPad and Linux `.toolbar(.bottom) { }` showed
  nowhere in a sheet with no stack; on a Mac, an iPad, Linux and a wide Android screen a sheet as large as its page has
  room for the bar too, where the bar took it from the page. A sheet takes its top bar from a `NavigationStack` in it on every platform - on Linux
  tabs in a sheet stood under a header bar without one - and the library says once that a page's actions for it stand
  nowhere.
  [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)
- **A choice made for one value never lands on another.** On Android a calendar or a clock left open as its picker came to
  show another state's day, or another model's, closes. A row of an open menu chooses the value it was shown for, wherever
  that stands once the options change, and nothing when it is gone or the picker was disabled. Two values of one name that change places are told apart - a
  picker's menu on a Mac showed the second of them alone - and a picker, tabs, a list and a menu's setting still showing one model never write a choice into the model that replaced it.
- **A picker of days shows its state's day as its range moves.** Narrowed below the day and widened again, the range left
  the picker at its old end while the state held another day. On Android a calendar open as its range moves closes, where
  a day past the new range could still be chosen.
- **Tabs beside a sidebar have their bar on Android.** The title, the actions and the button that opens the sidebar were
  missing; and a tab the user chose changes the bar of the stack around the tabs at once.
- **Tabs can always be reached on Linux.** Tabs in a tab show both rows, and a page saying `.showsNavigationBar(false)`
  keeps the tabs and the bar at its foot.
- **A sheet follows its page's size.** One as large as its page kept its height as the page grew or shrank with nothing on
  its bars changing: on a Mac, an iPad, Linux and a wide Android screen it stands as large as the page asks now, a row that
  faded out included; and one whose page comes to hold a list, a custom layout, a map or a web view takes the platform's
  standard size on every platform.
- **A setting on a bar shows what its state holds.** On a Mac at a page's foot, and on Linux and Windows, a `Toggle` on a
  bar stood turned over after `.onToggled` took the turn back, or its state refused it; on Windows one in the menu bar too.
- **A list leaving in the middle of a glide stays where it is seen on Windows.** While the application was busy it jumped
  back.
- **In a browser a day typed past the limit chooses nothing** where the field stands at the limit already: the day its
  state holds comes back as the limit lifts.
- **An action no bar shows takes no shortcut.** One declared for the top bar of a sheet with no stack still ran by its key,
  as did one hidden with the sidebar or with its page's bar; one the hidden sidebar hands to the detail's bar keeps it.
- **On Linux an entry of a menu written anew under the user's hand is the one they chose,** not the one come to its place.
- **On Android the status bar's words are read on the bar of tabs beside a closed sidebar.**
- **A second `.selection` on a `TabView` replaces the first whole.** The first binding was still written, and could refuse.
- **On Android a scroll to an item follows it through a sort.** An item asked for far off and moved by the application
  before the list was laid out was never reached, and the call waited.
- **A `TimePicker` keeps the millisecond of the time it is given.** A `LocalTime` of a scene or a window lost it as its
  picker was made. A time the user picks has a millisecond of 0.
- **A picker's `.medium` time shows its seconds on Android,** where it wrote `:00` for any; and an open calendar or clock
  goes to a value the program puts in meanwhile.
- **Radio buttons keep their choice on Windows.** A `Picker` of the kind `.radio` whose options changed their words or
  their pictures showed nothing selected, and one whose `.onSelectionChanged` put another value back went on showing
  the user's. Both show the value the state holds.
- **A setting disabled while its menu is open stays as it is.** Choosing it in the menu opened before turned it.
- **A picture come back stands at the gap said now on Android.** A button or a toggle whose gap changed while it had no
  picture showed the picture at the gap before.
- **A toggle standing as a button keeps its accessibility name** on iOS and the Web: a change of its picture put its
  words back in its place.
- **A menu button behind the bar's More keeps its picture and its being enabled on iOS.**
- **A list at its end stays there as its columns turn.** A grid a rail or a narrower window left fewer columns moved its
  last items out of sight.
- **A grid's items stand in their columns on Windows,** wherever it is scrolled as its width turns. A scrolled grid began
  a row with the item it held on to, and every row in view stood a column or two off until the grid was scrolled to its
  start.
- **A scroll to a far item is answered on Android** where what the list keeps clear turns before it arrives: the list
  stayed at its old place, and the line after `try await list.scroll(to:)` never ran.
- **A tab picker given a color still shows what is selected on Android.** With `.textColor` alone every tab looked alike.
- **A link's words stand beside its picture on Android** in a row taller than they are: they stood at its top.
- **A picker's segments and tabs scroll on a narrow page on the Web.** The last ones stood out of reach.
- **A named picker keeps its role for a screen reader on the Web,** and so does a `Toolbar`.
- **A picker on a bar lives one life.** Its `.onCreated`, `.onChanged` and `.onDestroying` ran twice.
- **A page's scroller moved by a layout or a bound margin counts its clearance anew** where no inset stands around it.
- **A picker on a bar whose picture the page cannot find shows its words on the Web.**

- A list preserving its scroll position waits for held cells to finish
  layout before accepting the leading item's offset after a prepend.

- A local drop clears its preview and refusal when its surface changes area or leaves.
  Ending the drag also releases the preview state.

- A test window reveals the selected item when an arrow key moves past a gap,
  including at the clamped end of a list.

- **A double click opens one item where its first click moves another under it.** On Windows and Linux a double
  click's second click started a run of its own when it landed on another view, so a layout's item the first click
  had moved under the pointer opened too; a run of clicks on views counting runs is now their window's, whichever
  view a click lands on. A finger's taps stay each view's own, as on every touch platform.
  [Interaction and actions](docs/interface/gestures.md)
- **A key pressed while an input method composes words is the method's.** On a Mac, on an iPad or iPhone with a
  keyboard, on Linux and on the Web, a field naming the arrows or Escape took them from Japanese or Chinese input
  choosing a word, and a button's bare Escape acted on them; while words are composed the field hears none of them and no
  shortcut acts, a key held with Command, Control or Alt (Option) excepted.
  [Interaction and actions](docs/interface/keyboard.md#a-fields-keys)
- **A bare Space shortcut gives way to a field being typed into.** A button's `.keyboardShortcut(.space,
  modifiers: [])` - a player's play and pause - pressed the button while the user typed a space in a field, and the
  space was not written. Space now gives way there as a character's key does, and presses the button wherever no
  field is being typed into.
  [Interaction and actions](docs/interface/keyboard.md#a-shortcut)
- **A shortcut on an entry of a button's menu chooses it on every platform.** An entry of a `Menu` in content or of
  a button's `.menu` only showed its keys while the menu stood closed: on a Mac pressing them chose nothing, on Windows
  only Escape alone chose it. They now choose it as they choose a menu bar's entry, while a field holds the keyboard
  too. A context menu's entry still only shows them. [Interaction and actions](docs/interface/keyboard.md#a-shortcut)
- **An awaited scroll to an item returns once the item stands.** `try await list.scroll(to:)` returned as the host
  asked its list to scroll, before the glide and before the item's row was built, so the handler's next line - a
  field in that row taking `focus()` - found nothing. It now returns once the item stands where it was asked, its row
  built; a later scroll, the user moving the list, or the item or the list leaving ends it first with
  `CancellationError`. On Android an item farther than a screen is jumped near and glided to the rest of the way, as
  long as a near glide. [Interaction and actions](docs/interface/gestures.md)
- **A handler ending in `CancellationError` is not reported.** A cancellation out of a handler reported a handler
  failure unless the run had been superseded; any cancellation now ends its run quietly.
- **A chosen document's write says its own outcome.** A read-only document said `outcomeUnknown` on GTK and
  `accessLost` on Android, a document whose grant was revoked said `readOnly` on Android, and a whole write that failed
  on Apple's platforms said `outcomeUnknown` though nothing was touched; each now says `readOnly`, `accessLost` and
  `failed`. [Interaction and actions](docs/interface/asking-the-platform.md#update-a-selected-document)
- **On WinUI a layout lets a press through its own background.** A layout with a `.background` and
  `.letsInputThrough(true)` took every press where it painted, and a `SplitView` let nothing through, holding its
  empty space to watch the pointer and its overflowing panes' scrollers; both now let a press on their empty space
  reach what stands beneath, the background still drawn - a wheel over an overflowing pane's empty space scrolls
  nothing then. [Controls and input](docs/interface/controls-and-input.md#turned-off-or-out-of-the-way)
- **A list in a pane the user drags shut says nothing.** A list in a `SplitView`'s pane dragged to nought complained
  that its parent gave it no room and asked for a height; a pane shut by the user is the user's choice, and the list
  now stays silent there. [Controls and input](docs/controls/ItemsView.md#which-items-are-in-sight)
- **Content let under a header and back keeps its rows still.** Turning `.ignoresSafeArea` on content under a
  `.safeAreaInset` moved it on the layout's motion while the depth its scroller keeps clear of the header turned at
  once, so the first row dropped by the header's depth and traveled back; the content now takes its place at once.
  [Layout](docs/interface/layout.md)
- **On the Web a page's scroller let under its bar keeps its author's padding.** A `ScrollView` with `.padding`
  in content that ignores the safe area lost that padding on every edge it ran under: the bar's depth took its place.
  It now stands beside it, the first row the padding's depth below the bar.
  [Layout](docs/interface/layout.md)
- **A scroller is as tall as its content on GTK, Windows and the Web.** One standing at its content's size that had
  run under an inset or a bar stayed taller by what it had kept clear there, after its content ended above it.
- **On iOS a list in a row stands at no width and says so.** An `ItemsView` in an `HStack` with no width of its own
  was laid out by UIKit at a width of no number, and UIKit reported an invalid frame; it now stands at none, as a
  list in a column with no height of its own does, and says it has no room. A `TextEditor` that does not grow asked
  a row for the same width of no bound; it now asks for none.
  [Controls and input](docs/controls/ItemsView.md#which-items-are-in-sight)
- **On Android a field keeps the keyboard through a moment without room.** An editor or a field holding the
  keyboard lost it for good when a layout gave it no height for a moment - as a rotation does - and the words typed
  next went nowhere; it now takes the keyboard back once it has room, and the application hears nothing of it.
  [Controls and input](docs/interface/controls-and-input.md)
- **On AppKit Undo takes back typing in a `TextEditor`.** Typing in an editor gave Edit ▸ Undo nothing to take
  back; it now does, in the editor holding the keyboard alone, as in a field, and a write of the editor's text by
  the application clears the editor's steps, so Undo never changes words the user did not type.
  [Controls and input](docs/interface/controls-and-input.md)
- **On the Web a `Layout` measured by another `Layout` stands at its size.** The outer layout stood 0 high from
  its first frame: the page measured the inner one's box as nothing until its program wrote its size, and the outer
  never heard it come. A layout its program sizes is now measured by its program, and a size written anew tells the
  layout around it, which writes its own size anew - so the outer follows the inner as its words change.
  [Layout](docs/interface/layout.md)
- **A sidebar's foot stands at the foot in Safari.** Safari 27 measured it as tall as the whole sidebar, so it lay over
  the menu and blurred it.
- **A picker as wide as its words shows them whole in Safari.** It stood 46 points narrower: `Picker` in a stack that
  gives it its own width read "Ea" for "Ease out".
- **An application brought back with several windows starts on Windows.** A page took a layout pass for each picture,
  figure, gradient and round corner it shows, WinUI gives up after some hundred steps of all the windows together, and the
  application ended at its start. Such a page takes a handful of passes now, and an exception that ends an application
  leaves its words in the log.
- **A line cut short ends in an ellipsis on Windows.** `.lineBreak(.tailTruncation)` in a room narrower than the words cut
  the line in the middle of a letter.
- **A local drop's refusal shows on the platform's own drag.** Where `onLocalDrop(in:proposing:preview:perform:)`
  proposes nothing, the drag answers with no operation - the no-drop cursor in GTK, in a browser and on Windows, the
  forbidden mark on iOS - where every point of the surface used to look taken; on a Mac a release over a refused point
  slides the picture back rather than vanishing. Android marks no refusal. The release is decided as before, by the
  proposal at the point. [Interaction and actions](docs/interface/gestures.md)
- **A field tells no selection while an input method composes its words.** A state bound with `.selection(_:)`
  and `onSelectionChanged` heard the caret inside the marked words on every host, and on iOS and the Web the caret
  after a commit a second time; a commit that kept the marked words as they stood was heard by no selection on
  Android. The words are still told as they are composed; the selection is told once the composition ends, once.
  [Controls and input](docs/interface/controls-and-input.md)
- **On iOS and the Web a text size changed while the application runs lays the page out again.** The words took
  the new size - Dynamic Type, the browser's font size - but every size a layout kept stayed the old one: a paragraph
  stood at its old height over the next, and a `Layout` choosing a variant by its views' sizes kept the one chosen
  before, cut. As the text size changes, each `Layout` measures its views again and every kept size goes.
  [Layout](docs/interface/layout.md)
- **On AppKit a click on a button in a view that can be dragged survives a hand that moves.** A button in a
  header the hand can drag took no click when the mouse moved a point between press and release - the header's
  drag began at once; a press now drags the view only past four points. [Interaction and
  actions](docs/interface/gestures.md)
- **A `Layout` whose room changes under the hand keeps its children in place as it is drawn.** Dragging a split's
  divider or a window's edge, the children of a `Layout` with placements trailed the new room by a frame - a panel's
  bar stepped behind the divider beside it, the more the faster the hand; they now stand where the placements put
  them in the room drawn. [Layout](docs/interface/layout.md)
- **A shortcut stated twice in one window reaches the control nearest the keyboard.** Two panels each with its own
  `Save` and ⌘S saved the first panel wherever the user typed; now the panel holding the keyboard saves, its `Save`
  disabled stops the key short of the other's, and with the keyboard in no view the first enabled one takes it. Two as
  near are said in debug at the press, no longer as the window is built. [Interaction and
  actions](docs/interface/gestures.md)
- **On AppKit a native button below a dragged view takes its click in a split.** A bar's button standing in a view
  that can be dragged, inside a split - a panel's own bar - took no click of the mouse, while the
  keyboard and assistive technology still pressed it: the split's watch over the pointer claimed the press. It
  now watches without claiming. [Interaction and actions](docs/interface/gestures.md)
- **On the Web Undo never brings back words from before the application's write.** After the application wrote a
  field's text, Undo in Chrome replayed the typing from before it on the new words - "Linus" turned "LinusAda"; the
  field's steps now go with the words they were taken on, as Firefox drops them itself, and another field's typing
  stays to undo. A stepper's field, and typing held in a field's case or cut to its bound, leave the same nothing
  to undo. Safari still keeps the steps. [Controls and input](docs/interface/controls-and-input.md)
- **On AppKit a toggle button is named by the author's label.** A `Toggle` of the button kind given
  `.accessibilityLabel` was met by its own words - or by none where it showed only a picture or nothing - and the
  label was lost; it now names the toggle as it names a check box and a button.
  [Interaction and actions](docs/interface/gestures.md)
- **On AppKit what a view hides from a screen reader with its contents comes back.** A view given
  `.accessibilityPresence(.hiddenWithContents)` and then shown again stayed empty to VoiceOver for good - a button
  shown again was met by nobody, and Studio's panel headers were never met at all. Brought back, every view is met
  with what it holds again, and a slider, a stepper, a date's or a time's picker, a segmented picker or a search
  field hidden with its contents shows a reader none of its parts.
  [Interaction and actions](docs/interface/gestures.md)
- **On Android an editor a layout moves keeps its focus.** A split whose panes no longer fit takes them into a
  scroller as it lays them out, and a group arranges the children it holds; an editor among the views so moved lost
  the focus to the first view that took it. It keeps the focus now.
  [Layout](docs/interface/layout.md)
- **A test window's frames follow a changed size or margin.** Under the window's motion law a view given a new
  width, height or margin kept the frame it had before for good, however far the clock advanced; it now stands where
  it began at a flush, travels as the clock advances and stands where it goes once the movement ends.
  [Testing](docs/interface/testing.md)
- **A ZStack's local drop has one owner.** Two drops declared on one ZStack - `onLocalDrop` twice, or beside
  `onLocalDropUpdated` - left the one heard second without its lift: its preview stood after the drag, or nothing was
  performed. The later declaration now owns the surface, the earlier is left out, and the library says so
  (`UNSUPPORTED_CONTEXT`).
  [Interaction and actions](docs/interface/gestures.md)
- **On the Web a variant a layout only measures is measured at its size.** A layout choosing among variants by
  their measure - `Placement.measureOnly` for the ones it does not stand - read the hidden ones on the Web as having
  no size, and so chose wrongly; such a view now keeps its box out of sight and reach, as on every host.
  [Layout](docs/interface/layout.md)
- **On WinUI a layout takes a press where it draws nothing, as on every host.** A stack, a grid, a ZStack, a
  custom layout and a split view standing over another view keep a press in their empty space from reaching it; each
  lets it through with `.letsInputThrough(true)` - and a button inside still takes its own. WinUI hit-tested a layout
  only where it painted, so what stood beneath was reached by default.
  [Layout](docs/interface/layout.md)
- **A page's view keeps what it says of its page inside an inset or an identity scope.** A title, an icon, a
  background, a phase or a link said on a page's content, or in its `body`, before `.safeAreaInset` or
  `.identityScope(keeping:)`, reaches the page as it does written after them, where it said nothing and was
  complained about; a title from a state stays the page's channel. What is written after the modifier stands over
  the content's, and the inset's bar and the views the scope keeps still say nothing of the page.
  [What a view says of its page](docs/interface/navigation-and-presentation.md#what-a-view-says-of-its-page)
- **An ignored inset or identity scope keeps the page visible.** Applying
  `.safeAreaInset` or `.identityScope(keeping:)` to a navigation stack, tab view,
  or sidebar view could remove the entire arrangement. StateUI now reports the
  modifier and skips it, including on a composed view that builds the arrangement.
  [Page content](docs/interface/navigation-and-presentation.md#what-a-view-says-of-its-page)
- **A selection of thousands of items is taken at once.** Taking the user's selection of a list compared each item
  with every one taken before it; it now takes each item once, so selecting all of ten thousand items costs as much
  as reading them.
- **A text's words stand whole as its place moves.** A text whose words change while its box travels - a count going
  from "9 builds" to "10 builds" - shows its new words whole from the first frame, laid out where the box is bound,
  where the growing box cut their start for a few frames; a button's box, and a text's ground, still cut what stands
  past them.
- **A button's wrapped words stand centered on an iPhone and an iPad.** A button whose words wrap onto several lines
  stands each of them in its middle, as on a Mac and the Web, where every line stood at the button's start; a link's
  words keep the reading's start.
- **An editor nothing sizes stands a line tall on a Mac, an iPhone and an iPad.** A `TextEditor` that does not grow
  with its words, given no height - in a stack, under a panel's title - stands a line of its words tall and scrolls
  the rest, as on Windows, Android, GNOME and the Web, where it stood no room at all and showed nothing.
- **A button's words stay on their line under a fast slider on an iPhone and an iPad.** A button whose box moves
  fast - its icon's spacing on a slider dragged quickly - gives its words, framed where the box is bound, the whole
  room they were laid out for, where a pixel lost to rounding broke a word such as "Media" onto two lines.
- **Words a hair too wide stay on their line as their box moves.** A text or a button whose new words make it less
  than half a point wider or narrower - one digit for another in a count, a slider moving a button's spacing - takes
  its new size at once rather than traveling to it, so its words never stand for a few frames broken onto a line its
  box cuts.
- **A picture's frames stop and run on an iPhone, an iPad, Windows and Android.** `.isAnimating(false)` on an `Image`
  showing an animated GIF or WebP stands it on the frame it reached, and `true` runs it again, on UIKit, WinUI and
  Android Views as on a Mac, where UIKit showed the first frame alone; the Gallery's Image sample shows its switch
  only where a platform does so.
- **A place that jumps as its room moves travels there.** Where a layout program's room moves by itself - a slider
  writing its width, a window resized - a child put further than the room moved, as two fields side by side become
  one under the other, comes onto its new place on its body's spring rather than jumping; one big step of the room,
  past a hundred points in a frame, as a window maximized, brings every changed place on its way. Places following
  the room stand where it puts them at once, so a window's edge dragged leaves nothing behind.
  [Motion](docs/concepts/motion-and-channels.md)
- **On the Web a text's changing words stay on their lines.** Words changed while their box travels are laid out at
  the width they need - a count rising every frame broke onto two lines in the frame of its former words, and a
  sample reading its own frame then built without end - and a box changing its size by a fraction of a pixel, one
  digit for another, stands at its slot's size rather than breaking its words a line short on a dense screen.
- **On the Web a stack's parent follows it.** A row removed, added, hidden or shown grows and shrinks the layouts
  around it on the way, as on every platform; they stood at their new sizes at once.
- **On the Web an open drawer has a top of its own.** A sidebar over a narrow window shows the application's name and
  the toggle that closes it over the drawer, on the drawer's ground, as a sidebar beside its page does; the drawer
  covered the bar's toggle and showed no name.
- **On the Web a search field on the bar stands as the bar's buttons.** Among a page's actions or in its title's
  place it is a capsule of the bar's items' look and height with its magnifier; it stood as a bare field.
- **On the Web an editor stands within its panel.** An editor in a split's panel shrinks with the panel, as on every
  platform, rather than standing past the split at its own least height, and it has no handle of its own to resize
  it: its size is its layout's, and a size the tree does not know went at the next placing.
- **A label's and a button's new words show at once as their box travels.** Words that change while their place
  travels are laid out where the box is bound, the box growing its own size around them and cutting them on the
  way, on every platform; beside a sliding sidebar the detail's texts grow with the slide, their words laid out where
  they will rest. A button no longer jumps to its words' width as it sets out, nor keeps showing its former words
  until its box holds the new ones, and words never break onto other lines at the widths between.
  [Motion](docs/concepts/motion-and-channels.md)
- **An address naming no scheme opens nothing on any platform.** A link holding an empty address, or one with no
  scheme (`docs/intro`), opens nothing as it is chosen - on a page, in a menu or on a bar - its click heard still,
  and `application.launch` of one answers false without asking the system. Each platform refused such an address in
  its own way; one rule decides it now. [Links](docs/controls/Link.md)
- **WinUI stands a foot's leading items at its start.** The items of `.toolbar(.bottom)` placed at `.start` stood
  beside the trailing ones, at the bar's far end; they stand at its start, as on the other platforms.
- **WinUI stands a sidebar's leading items at its pane head's start.** The items of a sidebar page's `.toolbar` placed at
  `.start` stood beside the trailing ones, at the head's far end, as a foot's did; they stand at its start.
- **A tab view's selection follows the tab shown when its tab goes.** Where the tabs are described without the one
  the selection names, the platform shows another - the one at its place, else the last - and the selection now
  takes it, where it kept naming a tab that was gone; with no tabs it keeps its value. No observer of the user's
  selection hears it. [Tabs](docs/interface/navigation-and-presentation.md#tabs)
- **On Windows a link reaches the copy of an application that started last.** Every program an application had
  started from - a debug and a release build, a copy elsewhere - stood in Windows' chooser of a link as one more row
  named by the link's scheme. A start now takes away the registrations of the application's other copies - only
  those it recorded itself - and registers its links under the application's own name and picture.
- **A tab moved stays shown.** Tabs described in another order kept showing the PLACE the tab shown stood at -
  another tab, which nobody chose - where no selection was bound; the tab shown now stays shown, at its new place, on
  every platform. [Tabs](docs/interface/navigation-and-presentation.md#tabs)
- **The bar at a page's foot takes the room between its groups.** On the Web its groups stand as far apart as
  `.barGroupSpacing(_:)` says, a value or a state, as the window's bar does; they stood the stylesheet's room apart.
- **A bar's item stays itself as another comes before it.** An item with an `.id` standing alone on a bar was made
  anew as an item written before it came or went - a search the user had opened closed; its group is now who the item
  is on its bar.
- **A Mac's search field's ✕ empties the search.** The field's own clear button was heard as a submitted search, the
  state keeping its words; it is heard as the words emptied.
- **A disabled search field in a Mac's title stands disabled.** AppKit's toolbar search item enabled the field it held,
  whatever the tree said; the field takes input as its element says.
- **Segments that do not fit a row stand one above another on Android.** A `Picker(...).kind(.segmented)` - radio
  buttons there, Android having no segmented control - stands its options in a row while their own widths fit the
  room it is given, and one above another where they would not, as Android lists a choice of a few; the row squeezed
  its last option until its words broke letter by letter. [Controls](docs/interface/controls-and-input.md)
- **A picture not found leaves a button its words.** A `Button` or a toggle's button showing its picture alone
  (`.shows(.iconOnly)`) whose picture names a file the application holds under none of its names stood empty on
  Android, Windows, Linux and the Web; its words stand in the picture's place now, as on Apple's platforms - the Web
  as soon as the browser finds none of the files.
- **A choice that selects nothing new is heard by nobody.** A `Picker` - on a page or in a menu - whose user chooses
  the value it holds, at its place or an equal value at another, or a place no value stands at, writes nothing and
  runs no handler: `.onSelectionChanged` hears another value selected, as it says, and a handler that ignores what
  comes while it runs stays free. A Mac's pop-up chosen again on its own item ran it before.
- **An entry the menu bar no longer shows does nothing.** A menu bar's entry another of its id declared further in
  stands in place of stays mounted; a click queued or held from before, or its shortcut, chose it still. Now a choice
  of an entry no page of its window composes - the arrangement's, its sidebar's, a sheet's - does nothing.
- **On Windows an icon is met as an image.** Narrator met an `Image` of a platform's icon as a group, where it met a
  picture from a file as an image; both are images now, as on every other host.
- **On GNOME the keyboard opens a view's context menu.** A focused button or control with a context menu opens it
  with Shift+F10 and the Menu key; it opened only from the pointer.
- **An empty page title names no window.** A page whose title is empty left its window unnamed on macOS, Windows
  and Android while the other hosts named it after the window's own `title`; now every host names the window after
  the page on show while its title says something, else after the window's `title`, else the platform's own name.
- **On Windows a bar's long words leave its actions in the window.** Words at the start of a page's foot or of a
  sidebar's part of the bar longer than its room - or many buttons there - pushed Save and More past the window's
  edge; the start is now bounded by the room its end leaves, and what it holds past that room steps behind its own
  More, the words an entry nobody chooses there.
- **A page's foot wears the look written for its bars.** On the Web the bar at a page's foot stood its buttons
  bare on a desktop whatever `barItemLook` said; a look written for the bars - rounded, on glass - now stands its
  foot's items too, a new one reaching them as it changes, `at: .bottom` says the foot's alone, and a desktop's foot stays bare only where nothing is
  said.
- **In a browser, a split button's arrow is a button of its own.** Its arrow was a part inside the button, which no
  keyboard reached and no screen reader met; a page's split is now two buttons standing as one - the arrow beside the
  button, named by the platform's word for more, opened by Enter, Space or a click - and looks as it did.
- **In a browser, a disabled split button's arrow opens nothing.** The browser told the arrow's part a click though
  its button was disabled, and the split's menu opened.
- **On an iPhone or an iPad, a button holding a menu left out is met by none.** Its menu counted as an element it
  held, so left out alone it still let VoiceOver read its words and its split's arrow; a button's menus are no
  element shown in it.
- **On a Mac, VoiceOver reaches a split button's arrow and its context menu.** The arrow, a part inside the button,
  was met by no one, and asking the button for a menu always opened the split's; the button now offers its arrow as
  an action of its own, named by the platform's word for more, and asking for a menu opens its context menu where it
  holds one.
- **On Android, TalkBack reaches a split button's menu by its arrow.** TalkBack takes no part of a press, so a split
  button's menu opened only by a long press - which its context menu takes where it holds one; the button now offers
  its arrow as an action of its own, named by the platform's word for more, which the application does not hear.
- **On Linux, an element left out of what a screen reader meets stays out.** GTK takes a widget's hidden state for
  whether it is shown, so an element written `.accessibilityPresence(.hidden)` from the start was met by Orca once
  its window showed, and a switch's words were read beside it; such an element now takes GTK's role for what is not
  presented, and a picture is met as an image.
- **On Linux, a presence or a heading said once a view is shown reaches Orca.** GTK takes a widget's role only
  while no screen reader has met it, so an element left out, met again or made a heading after its window showed
  stood as it was. The panel holding the view now takes it out of the window and puts it back in its place - the
  same widget, its children and its keyboard focus kept - with the role written while it is out. A layout said to be
  met no longer asks GTK for a role it refuses.
- **On Linux, a split button's action is named by its words.** libadwaita names a split's main part by the split
  itself, which said nothing, so Orca met Save's or Export's action as "More Options" - the words of its arrow. The
  split now says its words, and the words written anew, as its label; its arrow keeps the toolkit's own.
- **On Windows, a spinner and a button are met as they say.** WinUI's progress ring writes whether Narrator meets
  it each time it turns, stops or enters the window - met turning, skipped still - over what the element said: a
  turning spinner left out was met, one said to be met was skipped while still, and one saying nothing was met
  still once anything about it was written again. What the element says now stands after the ring's own. A button
  left out with its words met them again once its picture or its line break changed; its new words are left out
  with it.
- **In a browser, an element left out alone says nothing.** A picture given words, a heading or words with a hint,
  left out of what a screen reader meets, was still met by its words; such an element now carries none of its own.
  A control - a button, a field, a toggle, a slider, a progress bar - or a spinner left out was met all the same,
  the browser meeting what takes focus or says a state whatever its role; it is now hidden whole. A list left out
  was met again once its entries changed; it now stays out.
- **On a Mac, a page with a long text opens at once.** A `Text` of many lines - a listing, a log - was measured in time that
  grew with the square of its lines: eight hundred of them held the window for seconds.
- **On a Mac, a question asked while another stands shows after it.** It was lost as the first was answered, and no
  question or file dialog showed again while the application ran.
- **On a Mac, a sheet closed beneath another leaves the one above.** The sheet above went too, and the window stopped
  following its states.
- **In a browser, a link opens the window that was closed.** An application that closed its window left an empty page that
  followed no link until it was loaded again.
- **A switch's long words stand on more lines.** On an iPhone, an iPad and a Mac words wider than their room ended in an
  ellipsis; a check box on a Mac and on GNOME cut them the same way.
- **On Android, a picker as wide as its words shows them whole.** Beside a spacer its closed field cut the last letters.
- **On a Mac, VoiceOver meets a picture once, as it is told.** An `Image`'s words, being left out and its steps
  reached the view around the picture while VoiceOver met the image inside it, named by an icon's own words: a
  picture hidden from the screen reader was still read, and one given words was read twice. The view around it is
  now the one element, an image named by the author's words or else the icon's.
- **A browser's button showing its picture alone stands at its own height.** Stretched across a column, it grew with
  its width - a small picture drawn as wide as the column made the button as tall, pushing what followed out of the
  window; its own height is its picture's now, as on every other platform, and the picture still fills a button given
  a size.
- **A bar's button whose menu holds nothing keeps its action behind the overflow.** On the Mac, an iPhone or iPad and
  Android it stood there as a submenu of nothing, its action out of reach; it is now its own entry there, on every host.
- **A separator hidden in a menu is gone from it.** `Separator().isVisible(false)` in a menu, a context menu or a
  button's menu drew a line there all the same; it now stands in none. A separator a state hides still draws its line,
  and says so.
- **A desktop's bar at a page's foot stands its buttons bare.** On every desktop - the Mac, GTK, WinUI and a desktop
  browser - the foot's buttons are clear at rest and lit under the pointer, and no group stands on a ground there - a
  group of one neither - its groups told apart by room; the bar at the top keeps its look. On the Mac a split button
  at the foot is a button and an arrow beside it, each opening as before, its menu by the keyboard too. A phone's
  foot stays its toolkit's; in a browser on a touch screen the foot's buttons now wear the bar's glass, where they
  wore a page button's raised ground and outline.
- **A browser's bar at a page's foot keeps its actions in reach.** Words longer than its room pushed its actions and
  its More past the window's edge; the bar stands as wide as its room, and the words end short in an ellipsis.
- **A press let go beside a bar's button is over in a browser.** The button kept its pressed look until it was pressed
  again, and its `.onReleased` was never heard.
- **Words on a bar read as words.** A `Text` of runs, or one whose words come from a state after it is shown, is met
  by VoiceOver on UIKit with its whole words, where it was left out; a bar's words with a picture on AppKit show it as
  a glyph, no element of its own to assistive technology, where they drew it at its own size; words Android moves
  behind a bar's More for want of room are an entry nobody can choose there; words longer than the room at an AppKit
  page's foot end short in an ellipsis beside its actions, where they ran under them; on GTK a bar's words end short
  too, where a long caption widened the whole page past its window.
- **An outline nought wide is no frame on every platform.** `.lineWidth(0)` on a `Button` or a `TextField` takes away the frame the platform draws around it too - a bezel, a field's own border, a theme's underline or a template's border; one nothing outlines keeps the platform's own.
- **The Web measures a view whole.** A view's size is the browser's to a fraction of a pixel, so words placed at their measure are no longer cut short by a fraction, and a view under a hidden holder is measured at its own size - a workspace's tab or tools a narrow room hid stand again once it widens.
- **A control in a branch its bound state disables takes no click, and is not left pressed.** A branch disabled
  through `.isEnabled($enabled)` showed its controls disabled but never told their native views, so a native button
  there - on Android - still clicked; a branch's turn reaches the views in it as the frame lands it, and a click or a
  press reaches no handler from a view no input reaches, while a release always ends a press begun before.
- **A scroller a program glides is not taken by its own settling.** A layout pass that aligns a scroller the program
  moved to a fraction of a point - AppKit's, as a view beside it is described again - was read as the user's scroll
  and ended the movement `.superseded`; a word within half a point of where the toolkit stood the scroller in the
  program's write is the program's.
- **An answer no result answers to is never read as reached.** A movement answered by a host with a number nothing
  codes, or with none, ended as reached; it ends `.detached`, and is said.
- **Return takes the keyboard down on iOS and Android.** A field submitted by a return that says Done, Go or
  Search, or that says nothing of its own, gives up an on-screen keyboard, as `SubmitLabel` now says: on iOS no
  return did, and a page with no scroller left no way to close the keyboard. Next hands it on, as before; Send
  leaves it up for the next message. On Android a text field that names no return offers Done. On iOS a drag of
  a `ScrollView` or an `ItemsView` takes the keyboard down with the finger, the road out of a `TextEditor`.

- **A frame an engine writes on is worked out once.** Where an engine wrote a state a view shows, a turn taken
  between two display frames worked a frame of its own out: every animation stepped, the engine ran again and
  every moving view was set a second time. What a host answers a frame's own writes now asks for no cycle.
- **On iOS a press on a custom layout ends when the page scrolls it away.** A finger that went down on a layout
  and moved across its axis - the page's scroller taking the hand - left the press standing: its end was never
  told, and what the press held or drew stayed. It ends as taken away, once.
- **A field of an observable model follows the model it is shown of.** A model exchanged inside its model
  (`deck.track = other`) was edited by what the user typed into the one before, where the report came before the
  exchange was heard; a root exchanged for one holding the same model left the field deaf to the new root; models
  exchanged back and forth were heard once more at each return; a build reading a field whose type does not
  compare asked for its own render again; and `$holder.model.title` shown after
  `$holder[dynamicMember: \.model.title]` wrote nothing back.
- **A value posted to a field keeps what a change of the whole reads.** `title.post("one")`, a posted change of
  the record that reads its title, then `title.post("two")` ran the change over the title before the first post.
- **A field of a conversion's result is written over its sources as they stand.** `$converted.x = 2` straight
  after a source was written sent the source's value before back with it.
- **A way back into two fields of a record is asked of the record whole.** A record its owner takes was refused
  where one field alone, laid in the record before, made one it does not.
- **A position of a list that is gone takes no report, and one back none of the element before.** The control is
  put back where it stood; until the host heard that another element stands there, its word is refused.
- **An axis sent where it is going already begins again alone.** `try $table.zoom.motionChannel?.move(to:)`
  with the zoom's own destination took the hand off the other axes.
- **The stop of an axis is its number's under an engine too.** One at rest stopped the engine's whole movement,
  and a stop left the fields' readers at the destination before.
- **A row removed is freed with its field's last user**, and a field's conversion kept past its view keeps no
  state.
- **A conversion's arithmetic writes no model.** A write through a binding past an object is refused there, as a
  state's is.
- **Parameters that keep a stored number no axis names are said.** The host carries a layout's parameters by
  their axes: the number was lost without a word once a view showed the state.
- **A layout placed by one number of a state of several stands at that number.** `Layout(…, parameters:
  $pair.zoom)` was asked for its places at the state's first number on the host's frames, whichever it was
  handed. The hand's value of that number is the layout's own axis, measured by its view in front too.
- **A hand measured by the view in front stands on the layout's own axes alone.** `.frontItem` on a value of
  another state than the layout is placed by was measured by whichever of the layout's axes shared its lane, or
  moved nothing without a word. It is said, and the host is handed no hand for it; `.points(_:)` and
  `.containerLength` measure any value.
- **A frame the user scrolls on is one cycle.** A scroller's move said at a frame's start ran a cycle of its own
  before the frame's: an engine answering `.again` ran twice in one frame of the display. When a scroll and a
  delayed press arrive together, `.onChanged` reads the value the engine computed for that scroll.
- **An engine is not woken by what the host answers its own write.** An engine sampling a state, that wrote that
  state ran again when the host showed the write, and again - for ever, where each run
  wrote. Another engine sampling the state still hears the change. If a handler then changes the same number,
  the first engine hears the handler's value too.
- **A converted state only an engine consumes follows its source.** `.engine(sampling: $x.convert { … })` with no
  view showing the result was handed the first result for ever: nothing worked the conversion out again.
- **Engines that feed one another settle on one frame.** An engine following or sampling what another engine
  wrote ran a cycle later where it stood earlier in the order - a frame late, and in a turn that stepped every
  animation between two frames of the display. It now runs in a round of the same frame: one presentation carries
  what every engine wrote, and a layout following an engine's result is asked on that frame whichever was declared
  first.

- **A custom layout that leaves stands its views where its program put them.** As it faded out, or went along
  with a card opening into its detail, every view in it was drawn across the layout's whole room, the last one
  over the rest, until it was gone.

- **A view that joins says where its layout puts it, and nothing before.** A handler of a view's frame heard one
  frame too many on two hosts as the view joined a layout already standing. On UIKit a stepper, a spinner, a date
  picker and a time picker said the size they are made with, at their parent's corner, before the layout placed
  them. On the Web a web view said the box it had before its size was written: the frame's document loads as its
  element is put in the page, and that call from the page ended by itself in the middle of the one laying the page
  out - a call made inside another is now a part of it.

- **A view held by its long press over a custom layout goes with the hand, whichever way.** On Android and the Web
  a held icon dragged along the layout's own way stood still: the layout took the hand from it and turned nothing.
  On iOS and macOS the same rule now decides which gesture begins, so the layout's pan never takes a held view's
  touch.

- **On macOS a press dragged on a view drawn larger or smaller tells how far the hand went.** A pan on a view a
  layout draws at a scale heard the distance divided by it: an app pulled slowly on a home screen flew off the top.
  A view lifted larger by its long press and let go at once landed a place short of the hand.

- **On Android a short, fast throw of a view the hand carries reads its speed.** The speed was read where the finger
  stood in the moving view, so a card thrown up 90 points in 60 ms read as moving down and was never dismissed.

- **On Android a faded layout draws what stands past its edges.** A layout fading out cut the views drawn beyond its
  bounds - tiles switched back mid-way between a grid and a row stood cut flat at its bottom for a few frames.

- **On GTK an app no longer crashes when a gesture's release removes the view it was on.** Pulling an app closed on a
  home screen freed a controller GTK was still dispatching the release to.

- **On Android a second finger reaches the view it lands on.** While one finger held a view, a switch or a button
  pressed with another did nothing: a layout gave every finger of the touch to the view the first landed on, which
  took the second for a pinch.

- **On an iPhone in landscape a page's scroller stays on the screen.** A scroller let under the bars laid what it
  scrolls down as wide as the screen, moved in by the left side and past the right; it lays it between the sides it
  keeps clear.

- **On Android a picture growing under the fingers no longer stops them.** A picture shown larger was read again at
  more pixels on the UI thread - a ring of cards spread past a step stood still for half a second on a phone. A
  later reading is now made beside the UI thread while the view shows what it holds.

- **On WinUI a picture growing no longer blinks out.** An SVG was drawn again for every pixel more, and WinUI stands
  an image blank through each drawing - a ring of cards spread under two fingers vanished for frames. A vector
  picture is now drawn again only as it crosses a step of its size, on every host, and on WinUI the new drawing is
  made under the one shown, which stays until it is drawn.

- **A program's write takes from the hand only what it writes.** A write of a number two fingers held also took
  from the hand the numbers it moved on the same view, and every other number of the fingers - a zoom sent while a
  light table was spread, turned and panned stopped the pan and the turn.

- **A zone's offset on the Web is the one at the zone's own noon.** `application.clock.utcOffset(of:on:)` read the
  offset at noon UTC, so on a day a zone changed its clock in the morning - Samoa on 2 April 2011 - it answered the
  day before's.

- **WinUI's display facts are those of the screen the window stands on.** The density, refresh rate and rotation
  were the system's and the main screen's, whichever screen the window stood on.

- **A WinUI application that drew a canvas closes cleanly.** Its last window closed, it ended by an access
  violation as the process let go of Direct2D's devices after WinUI; the devices now stand for the process.
- **WinUI's and GTK's screen is the first window's.** The display's facts are read again as another window becomes
  the first - the first one closed - and on WinUI as a window first moves onto another screen.

- **What a size under a hand pushes goes with it.** A view whose width or height follows a slider or a drag, read by the
  body that shows it - `Text("\(Int(width))").width($width)` - or by a `GeometryReader` in it, glided behind the hand
  beside its neighbors: a panel in the middle of its stack left the middle and jumped back as the hand stopped. What
  the size pushes now stands where it puts it in every frame; what the same change adds or moves still travels.

- **A pen pressed to the screen says where it is.** `.onPointerMoved` runs for a pen and a mouse from their press to
  their letting go on an iPad and on Android as on the other platforms. A finger presses and lets go alone: Android
  told its moves as a pointer's.

- **A pointer standing still moves nothing.** A move to where the pointer last moved to over a view is no move: GTK
  tells one after each layout under a still pointer, and a view whose own move lays it out again - a count of its
  builds beside where the pointer is - was built a hundred times a second, a core burned, with the mouse at rest.

- **On the Web a listener let go leaves nothing hung.** A handler a press, a long press or an event hung in a web
  view's own document - one the page could no longer reach among them - its listening to the frame's loads, the
  reads a load hands on a turn later, and a long press still waiting stayed after their listener was let go.

- **A field of a converted result written records no read.** Writing `$converted.x` read the result as an
  application does, so a body or an engine writing it came to depend on the conversion and its sources.

- **An engine following a converted result alone wakes as it changes.** With no view showing the result, its
  destination was never worked out again and the engine never woken; the engine now keeps the conversion as a
  sampling one does.

- **A change posted to a whole by other steps reads what was posted before it.** `$a[dynamicMember: \.b].post { … }`
  between two posts to `$a.b.c` read the value before the first: the second post dropped it, not seeing the change's
  part as its whole.

- **What leaves a control state carries its motion back within one message.** A control state left in a render
  whose handlers wrote state - a button enabled as a sibling appeared - lost the transition back of a value it took
  away; and a named view removed and written again in that message kept the properties of the one that left.

- **A press where the pointer stands moves it nowhere.** A press and its letting go made the next move to the same
  point a move again.

- **An offset written before a scroller's first layout yields to scrolling neither way.** A scroller told to
  scroll neither way before its first layout still went to the offset written earlier as it was laid out.

- **A wrapped line stands where its alignment says when a space held to its most width leaves room.** A growing
  child capped short of its line made the line stand at its start, whatever `lineAlignment` said.

- **A conformance case that lets a refused launch pass is no proof.** A case catching a driver's refusal to start
  an application marked its members ✅; and ◐ says the first reason of every case that did not prove a member, so a
  family run in parts says what it says run whole.

- **A host makes a deep tree in less stack.** A level of the tree cost a host some 8 KB of stack in a debug build,
  more with every property an element holds; an element is now made before its patch is applied, and a level costs
  some 4.5 KB.
- **On WinUI a scroller the program moves as its room shrinks stands where it was sent.** Where the room shrank -
  a view growing below it - before WinUI had moved the scroller, one sent to its end came to rest short of
  its new end, and one sent away from its end went back to it.

- **A test window honors its motion law from the first render.** With a
  `TestLayout`, an awaited scroll needs a list frame with room on both axes.
  While the list has no room, the request keeps its first row and offset
  across insertions. Removing the target or list cancels the request.
- **A place read in the safe area counts from the page's own.** `in: .safeArea` read a page's height of bar on Android,
  and on Windows, a Mac and the Web a banner or a sidebar beside the page: a view at the very top of its page's content
  reads zero on every platform now. [Frame readings](docs/interface/frame-readings.md)
- **A scroller at its end stays there as its own room shrinks.** Where a keyboard, or a bar growing beside it, took the
  room from a `ScrollView` or an `ItemsView` left at its end on iOS, a Mac or the Web, its last rows went under the
  edge; and on Android and Linux a `ScrollView` at its end followed content that came under it, past all of it. It
  stays with its last row, and content coming at the end moves nothing.
  [Scrolling](docs/interface/layout.md#scrolling)
- **An item scrolled to stands again as the list's room turns.** On Android, on Windows and on the Web a bar growing
  over a list covered the item `scroll(to:alignment:)` had just brought there. [Scrolling](docs/interface/layout.md#scrolling)
- **On Android a grid whose columns change shares its width anew.** A grid made wider or narrower at once - a panel
  shown beside it, a window resized, less motion asked for - laid its items in the new columns with the old ones'
  spacing, uneven until the list scrolled.
- **On Linux a click opens the item clicked after others have left,** and a grid's items keep their columns' spacing.
  A row that stood there before the change answered for the place it had been bound at.
- **A list lays its items beside what covers its side.** On an iPhone and an iPad a list running under the screen's
  sides laid its rows as wide as itself, past its other edge, and a row under the bars counted them twice; on Android
  and Linux a grid counted columns in the room its side was covered in, each narrower than its items' least.
- **On Android content under the screen's sides stands clear of them.** A `ScrollView` scrolling one way, and the
  actions of a bar at a page's foot, stood under the navigation buttons of a phone on its side.
- **A list left at its end on the Web stays there as the keyboard rises** on a page whose content runs under the
  screen's bottom edge, and rows behind a page's bars are not counted as visible.
- **An action of the other column's stack stands on its part of the bar.** One a `NavigationStack` or a `TabView`
  declared for the other part of a sidebar view's bar, or whose part moved there with the sidebar hidden, was nowhere.
  [Sidebar view](docs/interface/navigation-and-presentation.md#sidebar-view)
- **On Android a page that hides its content keeps its bars.** While its content was hidden - a list not loaded yet -
  a page laid out neither its top bar nor the one at its foot. [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)
- **On Android an activity left by Back is let go.** Its window's views stayed in memory until the next activity
  started; an answer that comes late, a file or a request, still reaches whoever awaits it.
- **On a Mac an item coming on the toolbar leaves the keyboard where it is,** and an overlay stands over a page's bars
  whichever came first. [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)
- **On an iPhone and an iPad a toolbar's own views go with it.** Words and fields a bar held stayed in memory after the
  bar had gone.
- **A toolbar written on a list stands on its page's bar.** `ItemsView(…).toolbar { … }` with the list as the page's
  content showed nothing on any platform, at the top or at the foot, and nothing said so.
  [Toolbars](docs/interface/toolbars-and-menus.md#toolbars)
- **A page's bar follows its sidebar.** The user hiding or showing a sidebar with no state bound to it left its bar's
  items where they stood. [Sidebar view](docs/interface/navigation-and-presentation.md#sidebar-view)
- **A list makes room for an item whose own size turns.** `Text(name).height(tall)` as the whole of an item kept the room
  it first took, on every platform, as `tall` changed. On a Mac an item hidden left a gap, and a header or a footer of a
  list or a section kept its first height. A grid on Windows keeps its rows as tall as its items wherever it is scrolled.
- **On an iPhone and an iPad an item opened right after a scroll to it takes its room.** A change of an item's size in the
  line after `scroll(to:alignment:)` was let fall at times, and the item kept its height until it changed again.
- **`.onEndReached` waits until the user sees the end.** On a Mac, an iPhone, an iPad and the Web a list of tall items said its
  end was reached as it appeared, before its items were measured, and a page loading more loaded its second at once; so did a
  list near its end as a sidebar moved beside it, or a grid turned into a list. A list whose last items are hidden ends by the
  last that shows, on every platform.
- **On Linux `.onVisibleItemsChanged` leaves out the items scrolled away.** Rows GTK keeps aside went on counting.
- **On Linux a view dragged by its `.dragText` shows under the pointer.** GTK drew the icon of a document there.
- **On Windows what another application drops arrives.** A file dragged from the Explorer onto a view with `.onDropped(files:)`
  was lost, as were words dragged from another application, and the drag's picture stayed on the screen.
- **On an iPhone and an iPad a dropped file is asked for in time.** `.onDropped(files:)` asked UIKit for it after the drop was over.
- **On an iPhone and an iPad a list just scrolled to its end stays there as a bar or the keyboard rises.** Its last rows
  went under the bar where it rose in the moment after the scroll.
- **On Windows a list scrolled to an item while its room changes stands the item where it was asked.** A scroll to
  the end asked as a banner above the list left, the list taking the page, could rest with the last row under the
  bar: the list was asked a second time before the first scroll had landed, and WinUI lost that.
- **A test clock's advance waits for what it woke.** `clock.advance(by:)` and `window.flush()` return once every debounced
  handler and every `Ticker` tick the clock woke has run. On a busy machine one ran after the advance had returned, and
  the test read the page too early.

### Tooling

- Web release builds optimize for size and keep function names for trap diagnostics.
  See [packaging a Web application](docs/hosts/web.md#packaging).

- `stateui explain` distinguishes text and file drop handlers by signature.
  Ask for `Button.onDropped` to see the choices or `Button.onDropped(_:)`
  to check platform support for the synchronous text handler.

- **A test window places a grid and a wrapping stack.** Given a `TestLayout`, `frame()` answers for a grid's cell and for a
  card on the second line as on a platform. [Test a measured page](docs/interface/testing.md#test-a-measured-page)

- An application's Android head compiles the Java in its own `Java/` folder.

- **The handbook is for whoever writes an application, a person or a coding agent.** Every page opens with *what you
  want* and *what to write*, names the likely mistake and what it looks like, and says a thing once: a control's page has
  all of the control, a chapter how the pieces work together. The capabilities many controls share have pages with
  examples of their own, as do `Label`, `Link`, `PositionDots` and `CarouselView`, and every member shows how it is
  written and the values it takes. What concerns the library itself stands apart. [The handbook](docs/README.md),
  [from a request to a passing test](docs/authoring/README.md)

- `stateui doctor` asks for libsoup, which the GTK host links, and for the
  libadwaita the host needs, 1.7.

- A new application's Android head may reach the network, so its first request
  and its `WebView` work.

- `stateui repo explain record` leaves a valid manifest untouched when the
  source fingerprint and both generated records match, even on a different
  commit or toolchain. `check` verifies the sources and records by content.

- Release Web builds compact relocation targets to reduce the module
  download. They keep function names for trap reports. Debug builds
  preserve code offsets and DWARF for source breakpoints.

- UIKit applications and simulator tests link with the bundle's
  `Frameworks` runpath. Assembly reads Mach-O load commands in process
  before signing. It checks required `@rpath` dylibs and, when they are
  present, the bundle runpath without waiting for an external inspector.

- The Canvas check requires a sample inside the reported drawing area.
  AppKit accounts for the bounds origin when drawing and reading the
  bitmap, so a point outside shifted bounds cannot prove Clear. The
  missing-file check samples an explicit frame to observe an empty picture.

- Package runs separate Swift Testing JSON events at LF, including CRLF.
  Unicode separators inside a message stay in the event, even above 64 KiB.
  An explicit failure takes precedence over severity and known status.
  A whole-test `testCancelled` counts as one skip unless the test fails.
  Individual `testCaseCancelled` events leave the parent verdict intact,
  even when all cases are cancelled.
  The text fallback reads Mac, portable and Windows marks, quoted names,
  backticked parameter labels and multiline skip or cancellation reasons.
  Repeated starts leave later results visible. A known parameterized
  signature requires a case count on passes and failures. A display name
  alone leaves the signature unknown. Plain skips need no count.
  The reader checks the result mark and issue counts. Counts and whole
  seconds fit in `Int` without leading zeros. Text parsing assumes separate
  runner phases, complete and uninterrupted records within the process
  line limit, and no user output that mimics a record or its ending.
  Plain text cannot tell who printed such a line. The fallback can count
  matching user output as a result and miss results in other formats.
  SwiftPM accepts timed XCTest cases with the
  final period on Apple platforms. SwiftPM progress and numbered Android
  parts count only within their totals. Only Android accepts untimed cases.

- Web test discovery requires a method identifier for each configured browser
  class. An empty argument list alone cannot supply one. Unfiltered runs
  preserve Node IDs with ordinary Swift class and method names, including
  superscripts and interior dollar signs. A decoding replacement cannot
  supply a browser method. Unrecognized slash-separated IDs are reported.
  The tool and mobile selectors compare Swift test names by Unicode scalar.
  Android dispatches selected bodies in order, checking each callback
  against the exact title. Missing or unexpected callbacks fail the run.
  Selection and coverage preserve U+200B and split at scalar delimiters. Numbered family parts use ASCII digits.
  Android checks each class’s own literal test list and the runner’s
  registrations. Quotes inside regexes leave declarations visible. Explicit
  getters, modifiers after `static` and owner-qualified methods are accepted.
  Unreadable lists for declared methods stop preflight with a diagnostic.
  Android quotes the filter for the device shell. Reported names contain
  a class and method, optionally followed by a numbered part.
  Selected package runs use the runner that listed each ID. Swift Testing
  overloads keep their listed source locations through filtering and result
  matching. An event location can be omitted from the match only for an
  unambiguous ID listed without one.

- `stateui repo explain` looks for the symbol graph extractor beside the
  selected compiler. On macOS it resolves `/usr/bin/swiftc` through `xcrun`.

- The Gallery index recognizes single-line regex literals ending in an escaped
  space after `return` or `=`. A division operator passed as an argument
  before a closing parenthesis leaves the next call visible to the scanner.

- The tool builds with StateUI 0.9.0 and newer - before 1.0 a tool builds its own release - and the editor offers no
  older release: an application on 0.8.6 moves with `stateui project library`, and the guide a new application gets
  always points at `stateui explain`.
- The tooling API is 2.0: a suite's phase says its `status` - passed, skipped or failed - alone, where API 1.0 said
  `passed`, and a tool and an editor of 0.9 refuse a partner of 1.x at `initialize`, asking for the `stateui` of the
  extension's release. A script reading a result's JSON reads `status`.
- `stateui explain` answers a modifier with its event's verdicts - `TextEditor.onKeyPressed` with `keyPressed`'s,
  which the control dictionary now names it by - and looks for Gallery examples on call chains that start with the
  receiver's name. The scan cannot resolve aliases or infer types.
- `stateui new` writes a marked StateUI section into the application's `AGENTS.md`; a workspace holds one section
  for all its applications, in the `AGENTS.md` beside `stateui-workspace.json`, and an application made in it has
  none of its own. `stateui project library` refreshes the section. An application a workspace lists builds with the
  workspace's library: `stateui project library` refuses it a checkout of its own, and `stateui new --checkout` in a
  workspace refuses one other than the workspace's. A release that cannot become a workspace's library - its guide's
  markers unpaired - leaves the clone it would have replaced, and a folder holding only a test manifest is no library.
- Local SwiftPM suites accept `stateui repo test --suite <id> --configuration release` and
  `--thread-sanitizer`. A package filter can select a whole test module by its exact name.
- `stateui repo test --filter` reads the same on every host: names a comma apart, each a test class, a class and
  one of its tests (`Class/test`) or a conformance family, and a name selects exactly what it names - `Button` no
  test of `ButtonMenu`. Write `--filter AppKitPageTests,AppKitMotionTests` where `'AppKitPageTests|AppKitMotionTests'`
  stood. The tool rejects regular expressions and suggests the corresponding names. Every name must answer a test
  the run reported - on every host, and in each check the manifest names - so a class gone or written wrong beside
  one that runs fails the run, where it passed unseen.
- A `--device` no suite run here takes is refused before anything runs: a guest's name written wrong no longer runs
  the plan on this Mac and answers green, and `stateui test run` of a host's suite, or of a package, says so too.
- A run says what each test did: a Swift Testing test fails by a failure of its own, where an XCTest failing in the
  same process turned it red, and a whole package whose every test was skipped says skipped, as one skipped test
  does. `stateui preview` refuses a scenario whose test its runner answers with several, and splits a mismatch at
  its own `, got `, so words a value holds stay in that value.
- Discovery refuses two suites found under one ID, where a terminal took the first and an editor the last; a
  project's selector takes its whole group whatever its IDs spell; an Android suite's registry is the file the
  manifest names, never one whose name ends the same; and the heads build every application of the workspace though
  the portable plan names none - heads that build no application fail.
- A Web page says which pictures the application holds - the tool writes the names of the files in
  `Resources/Images` into it - so a picture is looked up and fetched once; a drawing asked for by a bitmap's name
  cost a fetch that failed first.
- A command asked to end - `kill`'s SIGTERM, its terminal closed - stops its work as Ctrl+C does: a run ends its
  application and every process it started; it left them running, an Android run's log follower among them.
- A Web conformance run that lists nothing of what it was asked for fails; a listing that failed or ran out of
  time ran no family and passed.
- A run on a guest or a machine paired hands the application the `STATEUI_` variables of the tool that asked
  for it - `STATEUI_TALLY=1 stateui run --host gtk --device "Ubuntu 26"` on a Mac tallies on the guest; it handed
  the guest service's own. `application/run` takes them as `environment`. What is handed arrives whole on every
  platform - a page's parameter encoded, an Android extra quoted - and a debugger's run is handed them too.
- `stateui doctor --host gtk` asks for GTK 4.20 or newer, the least the GTK host is written against.
- An editor's service interrupted ends with status 130, as every command does; it ended with 6, as a client lost.
- A release is a tag named three numbers whole: a tag ending in them - `archive/refs/tags/9.0.0` - is none.
- A Web suite's filter naming nothing fails, as a run of none proves nothing; it ran nothing and passed.
- A launch a simulator refuses is asked once more, once the simulator says it has booted, and the run says so; a
  launch refused again says what launchd lists of the application and the last of what it wrote to each stream.
- A command hears its interrupt before its work starts: `stateui serve` told to end just after its first answer
  could lose the signal and serve on.
- An Android run wakes the device's screen before it starts the application - a key, no setting changed - so a
  dozing device shows it; such a run waited two minutes and ended `adb -s refused`. A step adb refuses is named by
  what it was asked past the device, its shell's by the program the shell ran (`adb shell am`).
- Work on another machine - a guest or a machine paired - goes one command at a time: a second command waits for
  the first, saying for whom, before it copies the checkout there. It copied at once and only then waited, so its
  copy could put back what the first command had just written there - a recording round brought home seven of its
  nine families' marks.
- A run on an iPhone or iPad finds its application's process in the bundle it was installed as; with an older
  install of the same application still on the device - another identifier, a program of the same name - it took
  that one's process, and a stop ended the wrong application.
- `stateui build`, `run` and `package` take `--trait <name>`: a trait of the application's head the build enables
  beside its host's, given again for another - `stateui run --host web --trait WebMap`. The head declares it and
  hands it on to the application; `application/build` takes them as `traits`. A build with traits is published
  apart from the one without, and a name not a trait's is refused before anything runs. The Gallery's Web page
  draws its Map sample's map only with its trait `WebMap`, and says in the map's place what brings it: the page
  it publishes runs no other site's code.
- A test run of a process a test whose runner ends by itself in the middle names it: the status the runner ended
  with, how many tests it had finished and how many never ran. Such a run failed with no line saying why. It has
  no verdict, so the tool runs it again whole, twice at most; a test that fails is never run again for it.
- On Windows a run stopped - interrupted, past its time limit, its connection lost - leaves nothing running. A test
  runner whose SwiftPM run had left at once stayed, and held the files of the next build.
- `stateui doctor --host winui --device <guest>` finds a guest whose Parallels adaptive hypervisor is on wanting, and
  says the command that turns it off. Such a guest stands still while the Mac builds beside it, and a long run in
  it ended with *The guest … stopped responding*.
- The StateUI section of an application's `AGENTS.md` says how its code is written - for a person or another agent
  to join at any line, reviewed or not - and "From a request to a passing test" says what that asks of a view: that
  it reads plainly, keeps to the library's way, lets the library's elements, events and policies do the work, and
  leaves nothing in a conversation, so an agent that reviews it or adds the next feature starts from the files.
  An agent that builds an application does not change StateUI or work around it: a gap or a defect goes into
  `stateui-suggestions.md` in the application's folder, weighed against "Why StateUI is shaped this way".
  A new application begins with its code, its tests and its `AGENTS.md`: the section names no page of the
  project's `docs/`, and sends to "As the project grows" for the day a work plan or a decision record is needed.
  [Keeping project knowledge](docs/authoring/keeping-project-knowledge.md) says how each is written then: a short
  `AGENTS.md`, a work plan with the questions that wait for an answer, architecture, decision records and notes.
  A task whose tests pass and whose check on a requested device nobody could run stays on the plan as `To verify`.
  The form recipe's test saves a name before it refuses an empty one, so a form that loses the kept name fails it.
  The guide explains when to consult the author, that a commit, a push and a deletion follow the project's standing
  rules and the person's explicit instructions or are asked about first, and how to review a change. A new recipe
  shows how to [continue someone else's work](docs/authoring/continuing-someone-elses-work.md) without losing a
  search rule. [The first day with a new application](docs/authoring/first-day.md) follows Notes, the Mac notebook
  in `apps/Notes`, from "I want to take notes" to the first thing its owner wants changed.
- `stateui new` and `stateui workspace create` accept [`--no-authoring`](docs/authoring/choosing-your-own-workflow.md).
  For an existing project, `stateui project authoring --disable` or `--enable` changes the StateUI section of
  `AGENTS.md`. The choice survives a change of library. A section turned off still names `stateui project describe`,
  `stateui explain` and `stateui test`, so a project with its own workflow keeps the way to the library's facts.

## 0.8.6 - 2026-11-16

### Breaking changes

- **A build names its host by a package trait, and each head is a package of its own.** `STATEUI_HOST` is gone: a
  head, `Platforms/<Host>`, has a `Package.swift` of its own that builds the application with its host's trait and
  depends on `lib/StateUI.Head` with the same trait, which brings the host. The application's own package is its
  module and its tests, declares a trait per host and defines each host's condition from it; it declares no head and
  depends on no `StateUIHead`. Nothing is inherited from an environment any more - Xcode, SourceKit-LSP and SwiftPM's
  caches see the host as declared - and a head's files need no condition. An application made before moves each
  head's target into its folder's manifest and writes its own as HelloWorld's:

  ```swift
  // Package.swift
  let hosts = ["AppKit", "UIKit", "Android", "WinUI", "GTK", "Web"]
  let settings: [SwiftSetting] = [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
      + hosts.map { .define($0.uppercased(), .when(traits: [$0])) }
  // traits: Set(hosts.map { Trait(name: $0) }), the module's StateUI dynamic on every platform but WebAssembly

  // Platforms/AppKit/Package.swift
  .package(name: "NotesUI", path: "../..", traits: ["AppKit"]),
  .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["AppKit"]),
  ```

  WebAssembly links no library dynamically, so StateUI and the host layer have a static product beside the dynamic
  one, `StateUIStatic` and `StateUIHostStatic`, which a package built for it takes `.when(platforms: [.wasi])`; an
  application's own library is linked into its head. `stateui build` builds a head by its package, `stateui new` and
  `stateui project library` name the checkout in every manifest of the application, and the VS Code extension indexes
  the application with the chosen host's trait (`swiftPM.traits`, and its condition as a flag, which SourceKit-LSP's
  build system does not yet take from the trait) and the head by its package; it offers releases
  from 0.8.6 on.
- **An application is a folder holding its `stateui.json`.** Beside its `Package.swift`, the file says what the
  application is on every platform - the `identifier` naming it, the `name` shown (its folder's where none is given),
  the `version` shown to its user and its `build` - and neither `stateui` nor the VS Code extension takes a folder
  without one for an application. Every head takes them from there: an Apple bundle's `CFBundleIdentifier`,
  `CFBundleShortVersionString` and `CFBundleVersion` - which were `com.stateui.<name>`, StateUI's release and 1, and
  which an application's own `Info.plist` may no longer say, with `CFBundleDisplayName` and `CFBundleName` from its
  `name` - and an Android head's `applicationId`, `versionName`, `versionCode` and label. `stateui new` writes the
  file: the identifier `--identifier` gives, else `com.example.<name>`, at version 1.0.0, build 1. An application made
  before adds its own file, and its `Platforms/Android/build.gradle.kts` reads it:

  ```json
  { "build": 1, "identifier": "pl.example.notes", "schemaVersion": 1, "version": "1.0.0" }
  ```

  ```kotlin
  applicationId = stated("stateui.identifier")
  versionCode = stated("stateui.versionCode").toInt()
  versionName = stated("stateui.version")
  manifestPlaceholders["stateuiName"] = stated("stateui.name")
  ```

  and its `AndroidManifest.xml` says `android:label="${stateuiName}"`.

- **WinUI, GTK and the Web read what the application is from its `stateui.json`.** The tool lays the file beside a
  WinUI or GTK program and a page's `index.html`, and `app.info` tells its name, identifier, version and build on
  these hosts too. `GTKHost.run(applicationID:)` is `GTKHost.run()` - the desktop knows the application by the file's
  identifier - and `WebHost.run(name:applicationID:)` is `WebHost.run()`; the browser keeps an application's values
  under its identifier, so what a page kept under its name before is not read again.
- **A workspace's file is `stateui-workspace.json`.** `stateui.json` is an application's now: a workspace made before
  renames its file, which keeps what it says.
- **What was chosen stands out of git.** A workspace's application to start leaves `stateui-workspace.json` for its
  `.stateui/workspace-settings.json`, which `stateui settings --startup <application>` writes; a file still saying
  `startup` is refused. Each application keeps its chosen host and each host's device in its `.stateui/settings.json`,
  and `stateui build`, `run` and `package` take them where `--host` or `--device` is left out. `stateui settings` -
  `settings/get` and `settings/set` - shows and changes both. A build's `host` may be left out of `BuildRequest`. The
  VS Code extension chooses through the same files: the window works as the chosen application's host, a device is
  the application's choice by its name, and what `stateui settings` changes shows in the status bar at once.
- **`stateui project library` changes the StateUI a project builds with.** It acts on the project a command reads:
  in an application, the checkout its manifest names - no workspace needed; in a workspace, a checkout or a release
  for every application it lists, as `stateui workspace library` did. `stateui workspace library` and the API's
  `workspace/useLibrary` are gone; `project/useLibrary` takes a `projectUri` and answers a `LibraryChange`.

### Fixed

- The tool: a checkout named by a path that begins as the old one did - `../..` changed to `../../StateUI` - is
  written once in an application's manifest; it was written twice, `../../StateUI/StateUI`.
- The tool: `stateui repo test --plan native --device <device>` gives the device to the suite whose host it is a device
  of - an iPhone to UIKit's, a serial to Android's - and a device of neither is refused; it went to both, so the other
  stood as not run. A suite's own options - `--filter`, `--build-only`, `--architecture`, `--artifact` - are refused
  with `--plan`, which dropped them.
- The tool: a failed operation's last output - the compiler's error - reaches the editor before the operation's end;
  told after it, it was dropped.
- The tool: a launch on a simulator that `simctl` refuses says what `simctl` said and how it ended; it was told as
  one that named no process within a minute, `simctl`'s own words dropped.
- The tool: a build gives SwiftPM five minutes, as any build step, to say where it laid the products, reads the folder
  from SwiftPM's standard output alone, and where SwiftPM names none says what it said and how it ended. Given half a
  minute, a busy machine's answer was lost and a host's suite failed its tests without a word; a warning SwiftPM wrote
  to its errors was taken for the folder.
- VS Code: Run Without Debugging (Ctrl+F5) runs the Debug build with no debugger on every host; it readied one and
  attached it.
- VS Code: no language server's configuration is written while the tool answers no lease of the index; a lease not
  answered was taken for one held.
- VS Code: folders asked for at once share one connection to the tool, and one opens again once it ended; each opened
  its own `stateui serve`, and all but the last were lost. A connection refused at opening ends the process it started.
- The tool: `stateui doctor` asks for no Python 3 for the Web, which nothing uses - the tool serves a page itself; a
  machine without it was told it could not build the Web.
- Web: a debug build's module keeps its DWARF, which the browser's debugger reads. The head's release-only
  `--strip-debug` reached debug builds too - SwiftPM's build system applies a library's linker settings conditioned
  on a configuration in every configuration - so a debugger found no Swift in the page; the tool now links a release
  module without its debugging information itself.
- Web: a bar button whose look follows the pointer and the press takes its click in Safari. The page wrote its words
  and attributes again as the press came and went, its words in a new text node, and WebKit sends no click where the
  node under the pointer was replaced; what already stands is written no more, and new words change the one text node
  in place.
- WinUI: the host and the web view's backend build with Visual Studio 18.12, whose C++ library, MSVC 14.52, refuses
  every Clang below 22 - the Swift toolchain's is 21 - and stopped their relays' first file. Each relay defines
  `_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH`; an application with a relay of its own defines it in that target's
  `cxxSettings` too.
- GTK: a page replaced while the focus stood in it is let go. A link replacing the stack's top page left that page,
  and everything it held, alive for the rest of the run; the focus is taken out of a page before it is replaced away.
- GTK on Wayland: a field that takes the keyboard and goes at once no longer ends the process. GTK 4.22 binds its input
  method as the compositor answers the first field, and kept a field gone before that answer, freed, for the
  compositor's next word to reach; the window now waits for that answer as the first field takes the keyboard.

### Tooling

- A Mac works its GTK and WinUI heads in Parallels guests. `stateui devices --host gtk` (`winui`) lists the Mac's
  Linux (Windows) guests as devices of the kind `guest`, with their state; `stateui guest prepare --device <guest>`
  lays the checkout's stateui in the guest - copied from the folder it shares, built by the guest's Swift - under its
  user's `stateui-guest`; `stateui doctor --host gtk --device <guest>` checks the way to it from the Mac - Parallels'
  `prlctl` (the Pro and Business editions), the guest, Parallels Tools, the project's folders shared, its user's
  desktop session, its stateui - and then what its own stateui finds in it, each finding naming its machine. The tool
  asks the guest's stateui over the protocol an editor speaks, through `prlctl exec`. `stateui build`, `package` and
  `run --host gtk|winui --device <guest>` work there: the guest started or resumed, its stateui laid where it is not
  this release, the project and its checkout copied in - the files git tracks and would track - and
  the request asked of it; a package lands in the Mac's `artifacts`, and Ctrl+C on the Mac stops the application in
  the guest. `application/run` starts a GTK or WinUI head of its own machine too, followed until it ends. The VS Code
  extension offers GTK and WinUI on a Mac, the guest chosen in the status bar (**StateUI: Select Guest**): a launch
  and **StateUI: Package** work there - a Debug launch with no debugger, said - and **StateUI: Check Toolchain**
  checks the guest chosen too. In a checkout, `stateui repo test --suite host:gtk|winui --device <guest>` runs the
  host's own suite in the guest, and **StateUI: Run Tests** there too; a test run (`tests/run`) takes a `filter`.
- The tool decides, and every client shows: `server/info` - and `stateui version` - names the hosts this machine
  builds and where each one's heads run (`hosts`: the machine itself, a device, a browser or a guest); `devices/list`
  names this machine (`machine`) for a host whose heads run on it, and each destination says whether a debugger
  reaches it (`debugger`) and the architectures it runs emulated (`emulated`, x86_64 on an ARM64 Windows); `stateui
  doctor --host <host> --device <guest>` checks this machine and then the guest, in one report. The VS Code extension
  reads all of it from the tool - the hosts it offers, a browser's or a guest's debugger, WinUI's package
  architectures - and keeps no table of its own.
- The tool says how a debugger reaches every application it readies (`DebugDescriptor`): `application/prepare`
  builds and readies a head of this machine - AppKit, WinUI, GTK, a GTK head installed and a copy running stopped -
  for LLDB to start its program; `application/run` with `debugger` hands the way to a simulator's, a device's or an
  Android head's process in its `started` event (`debugger`, in place of `debuggerSocket`), and readies a page for a
  browser a debugger follows, which it then opens in none. `stateui run --debugger` prints the LLDB commands. The VS
  Code extension maps the way to lldb-dap or its JavaScript debugger and builds none itself.
- The VS Code extension offers the WebAssembly DWARF Debugging extension as a Debug launch in one of Chromium's browsers
  is readied, where it is missing, and **StateUI: Check Toolchain** says whether it is installed wherever the machine
  offers the Web: through it a breakpoint on a line of Swift holds in the page, the call stack naming Swift's
  functions; the variables are WebAssembly's, as the browser's debugger reads no Swift types.
- A page is debugged in Safari 27 with LLDB: a Debug run in Safari opens the page there and names LLDB's way to it
  through Safari's WebAssembly debugger (`platform select webinspector-wasm`, the page's process attached), which VS
  Code's lldb-dap takes - Swift's lines and call stack, the variables' Swift types without their values yet. Safari's
  feature flag *Experimental WebAssembly Debugger* turns it on, and the run says so where no page appears; `stateui
  doctor` requires Safari 27 for Debug in Safari, and `stateui run --debugger` prints LLDB's commands for a page too.
- `stateui service --listen <address:port>` serves the tool's protocol over TCP - the one an editor speaks over
  `serve --stdio` - to many clients at once, on any address it is given; its sockets are the tool's own on macOS,
  Linux and Windows. It admits a paired client alone: it shows a pairing code, `stateui remote add <name>
  <address:port> --code <code>` pairs a project with another machine (`stateui remote list`, `remove`, `--project`),
  kept in the project's `.stateui/remotes.json` out of git, and every connection proves its token by the HMAC-SHA256
  of a challenge, the token never sent.
- A project's manifest declares the machines everyone works it on: `remotes` of `stateui-workspace.json`, else of
  `stateui.json` - a name, an address and the identity the machine's service answers for, no secret. `stateui remote
  declare <name>` writes a machine paired there, `stateui remote add <name> --code <code>` pairs a declared one by its
  name, refused where another identity answers, and a declared machine is reached at the address declared.
- A machine paired with a project is a destination of the hosts whose heads run there as its own programs:
  `server/info` tells them at the place `remote` and says the folder another machine's projects are copied into
  (`workFolder`), and `devices/list` lists the machine (`remote`).
- `stateui build`, `run`, `package` and `repo test --suite host:<host>` with a machine paired as the device are that
  machine's work, through its service: the project and its checkout copied there, the request asked of its own
  `stateui` - which is to be this release - a package fetched home, a run's output told as it comes; each machine's
  copies and packages stand in a folder of its own there, `stateui-guest/<identity>`, named by the identity the tool
  makes once in its state folder (`identity.json`), which a service answers for in its challenge, its pairing and
  `stateui service status`, and which every connection checks before it proves its token; a guest paired is
  reached through its service too, else through `prlctl exec`. `stateui doctor --device <machine>` says whether its
  service answers and admits this machine, its release, and what it has of what the host needs. The VS Code
  extension's **StateUI: Select Machine** offers a host's guests and machines paired, and a launch on one runs there.
- `stateui repo conformance run --host <host> --device <machine>` runs a host this machine works on another - GTK and
  WinUI on a Mac - on that machine, the checkout copied there; `--record` fetches the host's
  `lib/StateUI/exports/marks/<host>` home and renders the documents here. The VS Code extension's conformance commands
  run there for such a host.
- A machine paired offers its devices and browsers - a Mac's simulators and iPhones, Android devices: `devices/list`
  asks it through its service, each destination named by its `machine`, and `--machine <name> --device <its device>`
  (`BuildRequest.machine`) builds, packages and runs a head there.
- `stateui repo test --plan portable|native --device <machine>` runs the plan on a guest or a machine paired, the
  checkout copied there - `repository/plan`, the plan's operation, which any client asks.
- `stateui run --host gtk --gdb` (`RunRequest.gdb`) runs the head under gdb through `application/run`, so on another
  machine too - `--device <guest>` - each GTK critical's stack and a crash's told here, the command ending as gdb does.
  `--debugger` means LLDB on every host: a GTK or WinUI head is held by the toolchain's `lldb-dap`, listening on a port
  of the loopback (`DebugDescriptor.adapterPort`), which the editor's debugger connects to. On another machine the
  debugger is relayed through its service - `service/relay`, granted to a paired client for a port a run holds - to a
  port of this machine's loopback, the relay turning the adapter's paths between the two machines; no debugger port
  listens on the network. The VS Code extension's Debug launch on a machine
  paired - a paired guest too - holds the head there and attaches lldb-dap that way. `stateui run` of a GTK or WinUI head takes the protocol's road.
- A folder travels to another machine's tool, and back, through the connection itself - `folder/survey`,
  `files/write`, `file/read`, `files/remove`, in pieces of at most 4 MiB, a file's time kept - over a guest's
  `prlctl exec` as over the service: a guest reads the project and hands a package back through no shared folder;
  only its own stateui is laid from the shared checkout.
- `stateui service install --listen <address:port>` lays the service to start with its user's desktop session - a
  launch agent on macOS, a user unit of the graphical session on Linux, the user's `Run` value with no window on
  Windows - and starts it; `uninstall` takes it away, `status` says where it listens and the code it shows. On Windows
  it opens the service's port in the firewall to the local subnet alone, asking UAC once. `stateui guest pair --device
  <guest>` lays a guest's service and pairs the Mac with it by its address, a Windows guest's firewall opened by the
  Mac with no prompt; `stateui service restart` starts the service again on its program laid anew. A guest's stateui laid by the Mac is
  the `stateui` of the guest's terminals, and its service is started again on it. `stateui remote list` says whether each machine's service answers and admits this one, with its system
  and hosts; `stateui remote probe <address:port>` whether a stateui service answers at a place and is paired here.
- `stateui new --platforms appkit,web,winui` makes an application with those hosts' heads alone; an application's
  hosts are its heads, so one is taken away by removing its `Platforms/<Host>`.
- The operation journal in `.stateui/operations` keeps the newest 50 operations, never one still running; an
  application `stateui new` makes outside a workspace has a `.gitignore` keeping `.stateui/` out of git.
- `stateui run` hands an application it starts on a simulator, a device, Android or a page every `STATEUI_` variable
  of its own environment, `STATEUI_TALLY=1` among them, as a head on the Mac, Linux or Windows has always had.
- A GTK head run with `--gdb` ends as its program does: its exit status, or a crash's signal with every thread's
  stack.

## 0.8.5 - 2026-11-13

### Breaking changes

- **AppKit builds through `stateui`.** `.scripts/AppKit/run-app.sh`, `build-gallery-appkit.sh` and `deploy.sh` are
  gone: `stateui run`, `stateui build` and `stateui package --host appkit` take their place, and every application,
  not only the Gallery, runs as a bundle.
- **UIKit builds through `stateui`.** `.scripts/UIKit/run-app.sh`, `build-app.sh` and `deploy.sh` are gone:
  `stateui run`, `stateui build` and `stateui package --host uikit --device <name or id>` take their place, a
  simulator's build and a device's keeping scratch folders of their own; `.build/uikit/debugger.json` goes, a run
  saying its process instead.
- **Android builds through `stateui`.** `.scripts/Android/run-app.sh`, `deploy.sh` and `devices.sh` are gone:
  `stateui run`, `stateui build`, `stateui package --host android --device <serial or name>` and `stateui devices --host
  android` take their place, an ABI's build keeping a scratch folder of its own and the symbols beside the APK in its
  artifact; `.build/android/debugger.json` goes, a run saying its process and the debugger's socket instead.
- **GTK builds through `stateui`.** `.scripts/GTK/run-app.sh` and `deploy.sh` are gone: `stateui run`, `build`,
  `install` and `package --host gtk` take their place; a build no longer writes the user's desktop entry - `install`
  does, and `run` installs - and `run --debugger` runs the head under gdb with every GTK critical's stack said.
- **WinUI builds through `stateui`.** `.scripts/WinUI/run-app.ps1` and `deploy.ps1` are gone: `stateui run`, `stateui
  build` and `stateui package --host winui [--architecture x86_64]` take their place, a head published in
  `.build/stateui/artifacts` - no longer `.build/winui/<configuration>` and its `.program` file.
- **Web builds through `stateui`.** `.scripts/Web/run-app.sh`, `deploy.sh`, `page.sh`, `serve.py`, `browsers.sh` and
  `size-budgets.sh` are gone: `stateui run`, `stateui build`, `stateui package --host web`, `stateui devices --host
  web` and `stateui repo web-size check` take their place. A page is laid in the build's artifact, no longer
  in `.build/web/site`, and `.build/web/server.json` goes, a run saying the page's address instead; the page is served
  to this machine alone unless `--listen lan` shares it.
- **`resvg` draws every picture.** The AppKit, UIKit and Android heads' pictures and icons are drawn by `resvg` of the
  pinned release, 0.50.0, on every machine - the same pixels wherever a head is built - no longer by AppKit: install it
  (`brew install resvg`, `cargo install resvg --version 0.50.0`, or its release archive), or name it with
  `STATEUI_RESVG`; `stateui doctor` checks it. The asset catalog and `.icns` stay Apple's tools' to write.
  `.scripts/rasterize-images.swift` is gone.
- **The hosts' marks, declarations and API records are recorded by `stateui`.** `test-appkit.sh`, `test-uikit.sh`,
  `test-android.sh`, `test-gtk.sh`, `test-web.sh` and `test-winui.ps1`, their `tools.sh`, `tools.ps1`, `build-swift.sh`
  and `swift-sdk.sh`, `.scripts/API/record.sh` and `record.ps1`, and `.scripts/Marks/revision.sh` are gone:
  `stateui repo conformance run --host <host> --all | --changed | --family <name> --record` writes a host's verdicts
  - with `--all` what it declares too - and renders the documents, `stateui repo api record [--host <host>]` writes
  the API records, and `stateui repo conformance status` says where each family's verdicts stand.
- **`.scripts` is gone.** `.scripts/test-native.sh` is `stateui repo test --plan portable` and `--plan native` - on a
  Mac the native plan tests the Gallery and HelloWorld as AppKit builds too (`apps:appkit`) - and `new-app.sh` and
  `new-app.ps1` are `stateui new <Name> --directory apps`. The VS Code extension knows a checkout by its
  `Package.swift`, `lib/StateUI.Head` and `apps/HelloWorld`, as the tool does.
- **A WinUI backend declares what it lays beside an application.** `lib/Backends/<Element>.WinUI/SelfContained.ps1`
  is gone: a backend lists the files its engine needs in `Packaging/runtime.txt` - a line a file, the NuGet package,
  its path there (`{architecture}` for `arm64` or `x64`) and its path beside the application - and only an application
  that depends on the backend gets them. The web view's backend declares WebView2's component and loader.
- **A project group is a workspace.** The VS Code extension finds applications through `stateui`: in a folder that
  is an application, that one; else the ones the nearest `stateui.json` up lists - and no longer every folder of an
  `apps/`. **StateUI: New Project Group** makes a workspace: `stateui.json`, the StateUI it builds with, and its first
  application beside it (`MyApps/Notes`, naming `../StateUI`), and **StateUI: Deploy** lays it in the workspace's
  `artifacts/`. A group made before lists its applications in a `stateui.json` at its root:

  ```json
  { "schemaVersion": 1, "library": { "path": "StateUI" }, "projects": ["apps/Notes"] }
  ```

  `library.path` is the StateUI its applications build with, from the group's folder - `StateUI` for a release
  cloned into it.

### New

- **`stateui`, StateUI's developer tool, begins.** `tools/StateUI.CLI` builds the `stateui` program on macOS, Linux
  and Windows. `stateui version` says its release, the API it speaks and the machine it runs on - in words, or for a
  program with `--format json` or `--format jsonl`. `stateui doctor` says what each host needs of this machine and
  what to install. `stateui new` makes an application - HelloWorld renamed - wherever it is asked to;
  `stateui project describe` reads the applications of a folder. A workspace is a `stateui.json`, found upward from
  where the tool runs, naming its applications and the StateUI they build with: `stateui workspace create` makes one
  from a checkout or a release, `stateui workspace library` points every application at another, and
  `stateui releases list` lists the releases. `stateui serve --stdio` answers an editor's JSON-RPC over standard input
  and output - the same answers, and the making as operations with events and a cancel. It builds, runs and tests no
  application yet: until it does, `.scripts` build and run each host as before.
- **`stateui build`, `run` and `package` make AppKit applications.** Every application is a bundle - its name,
  identifier `com.stateui.<name>` and icon - with its own `Platforms/AppKit/Info.plist` keys laid over the host's;
  a failed build never runs or packages an older one; one application builds at a time on a machine. The Gallery's
  name, links and location purpose stand in its own `Info.plist`.
- **`stateui build` and `package` make UIKit applications** for the simulator or device `--device` names - the
  booted simulator, else an iPhone, where none is named. A simulator's bundle is signed ad hoc; a device's with the
  development profile that provisions it, found before the build. A simulator's build and a device's keep scratch
  folders of their own.
- **`stateui build` and `package` make Android applications** for the ABI asked for, else the device's named, else
  `arm64-v8a` - the APK with its native libraries and their symbols beside it in the artifact, its pictures and its
  launcher icon drawn for it; an ABI's build keeps a scratch folder of its own.
- **`stateui build`, `install` and `run` make GTK applications** on Linux: the program, its libraries and its
  pictures published as the build's artifact; `stateui install --artifact` writes the desktop entry and icon for the
  user - no longer a build's side effect - and `run` builds, installs, stops a copy still running and runs it.
- **`stateui build` and `package --host web`** build a Web head's module with the Swift SDK for WebAssembly of the
  compiler's release and lay its page beside it - the same page the scripts laid.
- **`stateui run --host web`** serves a Web head's page from its build on this machine alone - `--listen lan` shares it
  with the network - on port 8460, else a free one where another program holds it, and opens it in the system's
  browser, every `STATEUI_` switch a parameter of its address; the page's server is the tool's own, on SwiftNIO.
- **`stateui build`, `run` and `package --host winui`** make WinUI heads on Windows, for the machine's own
  architecture or, with `--architecture`, the other - on ARM64 x86_64 too, run by Windows' emulation: the pinned
  NuGet packages fetched and checked against nuget.org's catalog, the C++/WinRT projection made where a pin changed,
  the Windows App SDK laid beside the head with a manifest registering its classes and `resources.pri`, another
  architecture's Swift runtime unpacked from the Swift installer's merge module; a package also carries the Swift and
  C++ runtimes, so it runs where nothing is installed. A running copy is stopped before its build.
- **`stateui run --host uikit`** installs and starts a UIKit head on its simulator or device and follows its output;
  `--debugger` starts it held until a debugger attaches, saying its process. `--host android` does so on a device or
  emulator - a virtual device named but not running is booted - every `STATEUI_` switch handed to the application,
  its log followed; `--debugger` readies the NDK's `lldb-server` in its sandbox and says its socket. Ctrl+C, or an editor's cancel of
  `application/run`, ends the application and every process the launch started.
- **`stateui devices --host uikit`** lists the iPhones and iPads paired with the Mac, then the simulators, the newest
  iOS first - each with what names it, its system, and whether it is booted or how it is reached; `--host android`
  the attached devices and running emulators with their Android version and ABI, then the virtual devices not running;
  `--host web` the browsers installed, the system's own marked, each with its program - on Linux the desktop entries
  shown on the desktop running.
- **The VS Code extension works through `stateui`.** It finds the applications, checks the toolchain, makes a
  project group and a new application - **StateUI: New Application**, beside a workspace's applications - and checks
  their names as they are typed, all by the tool; the `stateui.cliPath` setting names it where it is not on the
  search path. The making shows in a notification that cancels it. Every host's Debug, Release, Deploy - WinUI's for
  either architecture - and own suite in Run Tests go through the tool, as do the UIKit and Android device lists and
  the browsers; a UIKit or Android head's output and a page's server are in **StateUI Run**, its notification stops
  it, the end of a debug session ends it, and a second launch in its place replaces it. **Conformance - Rebuild all**
  and **Rebuild changed** have the tool record the chosen host's families - the Web's and Android's stale ones too.

### Tooling

- The release's version stands in the library's `ApplicationInfo.libraryVersion`; the editor extension's
  `package.json`, the tool's release, the Android heads and the bundles are its copies, which `ReleaseTests` holds.
- Swift 6.4.2 is the release StateUI builds with: the workflows' images and installers, the Swift SDKs for Android
  and WebAssembly and the handbook name it, and `ToolchainTests` holds one patch release everywhere.
- `stateui index describe [--host <host>]` (`index/describe`) says what a language server indexes a host's code with -
  its scratch folder, and the triple and SDK where its heads run elsewhere, or why it falls back to this machine - and
  `stateui index clean` (`index/clean`) takes every index's scratch folder away; the VS Code extension takes both from
  the tool instead of reading the Swift SDKs and Xcode itself.
- `stateui repo conformance status [--host <host>]` says, family by family, whether each host's recorded verdicts
  stand at the revision `revisions.txt` gives - read by the library's own reader through the conformance package's
  helper `stateui-conformance-metadata`.
- `stateui repo conformance run --host <host> (--changed | --family <name> | --all) [--record]` runs a host's
  families whole through its suite - a run of no test fails - holding the verdicts and the control dictionary to the
  marks, or with `--record` writing the verdicts and rendering the dictionary and the platform contract, each a phase
  of its own; on Android the stale families and each file's revision come from the conformance package's helper.
- `stateui repo api check | record [--host <host>]` holds the public API to `lib/StateUI/exports/api` or writes it:
  the library's surfaces, or with `--host` the host's facade, backends and testing module after its suite.
- `stateui repo docs check | update` holds the control dictionary and the platform contract to the marks or renders
  them; `stateui repo samples check | update` holds the Gallery's and the handbook's listings to their code, the
  review standing, or writes them once the notes were read.
- `stateui repo test --plan portable | native [--suite <id>]` runs the owner packages' suites in order, each apart -
  portable: the library, the host layer, the conformance runner, application testing, the Gallery, HelloWorld and the
  tool; native: this machine's host suites, one with no device listed as not run - a failure never stopping the rest.
- `stateui repo test --suite host:winui` runs the WinUI host's suite on Windows - the foundation's Windows tests, the
  host's tests each in a process of its own with the test runner made self-contained, both API records - and the
  conformance families only where `--filter` names them (`WinUIConformanceTests`, or one of its tests).
- `stateui repo test --suite host:web` runs the Web host's suite - the facade's API record, the host's tests in Node, the
  conformance families and the host's browser tests headless in Chrome or Chromium - and `stateui repo web-size check` holds each
  release module within its budget; `web.yml` runs both. `--suite host:gtk` runs the GTK host's - the foundation's Linux
  tests, the host's, every verdict held, both API records - and `gtk.yml` runs it.
- `stateui repo test --suite host:android --device <device>` runs the Android host's suite - every test listed, the test
  APK on the device with its screen kept on, `android.txt`, every family's verdicts and the facade's API record held;
  `--build-only --architecture x86_64` builds the test APK alone with its identity and `--artifact <folder>` runs it
  elsewhere, refusing one of another ABI or commit - `android.yml` builds on macOS and runs on Linux so.
- `stateui repo test --suite host:uikit --device <simulator>` runs the UIKit host's suite - its test application on the
  simulator, its accessibility on, every verdict held, then the facade's and `StateUITesting`'s API records for the
  simulator - and `uikit.yml` runs it; the test application's identifier stands in its own `Platforms/UIKit/Info.plist`.
- `stateui repo test --suite host:appkit` runs the AppKit host's suite - its tests, every conformance verdict held, then
  its API records, each a phase of the result - and the AppKit workflow runs it.
- `stateui test list [--host <host>]` (`tests/discover`) lists a folder's suites for a host, in the order they are
  best run, and `stateui test run --suite <suite> [--host <host>] [--device <device>]` (`tests/run`) runs one - a
  package's through SwiftPM, a host's as `stateui repo test` does. The VS Code extension's suites stand in the Testing
  view, found and run by the tool, and **StateUI: Run Tests** runs the ones picked there too, their output in Test
  Results.
- `stateui repo integration package --editor vscode` (`repository/integrationPackage`) packages the checkout's VS Code
  extension into `artifacts/stateui-<version>.vsix`, and `install` (`repository/integrationInstall`) has VS Code's
  `code` install it and finds it listed at that version; **StateUI: Reinstall VS Code Extension** goes through both,
  and **Conformance - Rebuild all** and **Rebuild changed** through `repository/conformance`, their phases named at
  the end. **StateUI: Deploy** is titled **StateUI: Package**, as `stateui package` does the work; its command,
  `stateui.deploy`, stays. A suite that runs zero tests fails, even with a filter.
- One package is indexed as one host at a time: `index/acquire` holds a window's packages as its host for the
  connection's life, and answers the package and host where another window holds one as another host. The VS Code
  extension takes the lease before it writes a package's `.sourcekit-lsp/config.json` - a host another window holds is
  refused, the one before kept, and a window opening on such a package works as that host; `index/clean` leaves a
  package another window holds, saying its host. `STATEUI_STATE` names the tool's state folder - its build permit and
  index leases - which the extension's suite gives its own. The extension declares no `stateui` task type any more: it
  made its own tasks with it, and no task of a `tasks.json` ever ran by it. The extension runs the tool from the user's
  home, so on Windows a folder it holds a connection for can be removed or renamed.
- `stateui repo distribution package [--output <folder>]` builds the tool for release - the Swift runtime linked in on
  Linux and Windows - and archives it for this system and architecture with its license, NOTICE and the notices of the
  packages built into it, its SHA-256 beside it; then reads the archive back: what it holds, the libraries its program
  loads, and the program run with no Swift on the search path. The tool's workflow keeps one per system from every run.
- The `stateui` tool has a workflow of its own (`cli.yml`): its suites on macOS, Linux and Windows, then the editor
  extension's client of it against a real `stateui serve --stdio`.
- `stateui package` lays a package only in a folder that stands empty or that a package was laid in before - its
  `.stateui-package` says so - and never in one holding the application, its project or its checkout; the folder is
  checked before the build.

## 0.8.4 - 2026-11-10

### Breaking changes

- **A split view stands at a window's or a sheet's root.** A `SplitView` is the root of a window or of a sheet; on a
  stack's page, in a tab or in another split view's detail it is left out, and said so as a complaint. It has no
  title or icon of its own: `.pageTitle(_:)` and `.pageIcon(_:)` written on a split view, or on a view whose body is
  one, are said and left out, where a stack takes them and its pages keep their own. Host authors:
  `PageElementContract.linkOpened` is `OpenedLinkElementContract.linkOpened`, which a page and a split view wear.

### Fixed

- State: a report through a conversion asks its sources, as every road a value comes in by does - a value a source
  refuses, such as a window's value another window holds, lands nowhere and the control goes back to it; a report
  into two sources refusing together lands whole or not at all; a refusal two links up a chain lands on no link; and
  a report that does not land leaves every journey whole and publishes nothing it took back. Two views named alike
  under two parents keep a conversion each, and an environment value stands where it is placed. A host event passes
  the gate, and an engine runs at the priority, the last render wrote; a reading booked for its window's end goes
  with its element.

- Numbers: a number past what a toolkit counts no longer ends the process - a tab chosen past `Int`'s reach on GTK,
  iOS and Windows, a window asked a size or a place past what the Mac and Windows count, and on GTK a canvas's words
  or a text editor wider than the toolkit measures; on Windows such a window no longer falls to its least size.
  A spring of any response and damping - in a motion or a layout's body - stays a number and lands by the longest
  a spring animates, however far it goes and however fast it sets out; an arc of any radii draws numbers, the long
  way round a far-radii arc its ellipse; a row of dots holds any position, a held card stands over any rank, and a
  run let go far past its axis approaches its target in numbers. A cadence held back past twenty-four days holds on
  a 32-bit `Int`, and on the Web a wait that long is asked for in parts; on the Web a day of the first century
  reads its own time zone's offset. A path ending on a bare command is refused whole.
- Pages and menus: a popover larger than the screen stands within it on the Mac; a context menu open as its view goes
  closes with it on Android and the Web. A split view's sidebar out of sight reaches no shortcut. On the Web a menu
  open under a bar goes with what it stands for - its item, its page, a page joining only the Edit menu. On the Mac a
  disabled split button opens no menu, and a menu on the bar at the page's foot opens - a held one keeping its
  click - as on the window's bar; on iOS a disabled split button's arrow opens no menu and is heard dimmed, and what
  comes after a share sheet stands. On Android a sheet follows its window across 600 points; on Windows a choice of
  actions lets go of its dialog. A window's act asks over the window its page stands in.
- Input: on Windows a press whose view went mid-press no longer keeps the mouse from every other view, and a view
  whose drag is offered again hears each drop once; on the Web a view let go of while pressed leaves nothing
  listening on the page, and a view that stops hearing a drag gives the page its touch and its selection back.
  A view fading out answers no press on every host, and a disabled view offers no pull to refresh; on Android a view
  scaled to nothing takes no touch. On Android, GTK and Windows a pan says where it is in the view's own points. On
  the Mac a drag lets go of a target that leaves and finds one that came under it; on iOS a pinch or a rotation the
  system takes away ends cancelled. A selection reads back in characters, and a prompt's bound counts whole
  characters on the Mac and GTK. On the Web a late paste lands in no other field, and a field that left is held by
  no Edit menu.
- Text: on the Web a text's words are selected only where the application says so; on Windows a text editor that
  does not grow stands a whole line tall at every scale, with no scroll bar over its one line. A run given no space
  between its letters or no lines stands so in a label that gives them; on the Web a text's lines reach its runs on
  every frame, and a run takes no line it does not say. Kept words and a window's values read back whole whatever
  follows an escape - a combining mark, a joiner. A POSIX suffix alone is no language tag.
- Controls: on the Web a button given the ordinary role (`.normal`) no longer ends the application; a disabled picker
  offered as segments or radio buttons keeps the values it offers later disabled, and a picture changed to one the
  application does not have takes no room. On Android a read-only password keeps its weight, a bar given no
  foreground takes the theme's again, and radio buttons and segments keep the look they are given; on GTK a stepper
  follows a state's journey; on Windows an icon keeps its words for assistive technology as it changes.
- Layout: on the Web a list turned into a row keeps each item scrolled away at the width it took, a view freed of
  its area in a layered stack fills the room again, and a list that becomes the page's scroller as a view beside it
  goes keeps its last items clear of the bar at the foot. The bars over and under a page no longer listen again to a
  scroller each time it is the page's again. On Windows at a scale of 125% a list scrolled to an item as it is made
  stands it there, and a list at its end stays there as a bar beside it grows: a cell no longer changes its size as
  its entry comes, on Windows, GTK and Android alike, and a Windows list is no longer measured before it stands
  anywhere. On Windows at 125% a layout no longer runs for ever and ends the application - wrapped words given
  their own width back keep their line - and a layout WinUI gives up on is said as a complaint while the
  application goes on. A child stating no width is measured at the width it is placed at, and a list showing no
  item reaches no end. On iOS a page stands clear of the keyboard, and on the Web a phone's keyboard stands in the
  safe area; on the Web a view in a layered stack stands in its area as in any slot, and a child filling its slot
  stops at its most.
- Drawing: a gradient's stops stand at their own offsets whatever order they are written in, on every platform; on
  Windows a path's curve after a close begins a figure of its own. A pushed page's gradient is drawn across the whole
  page on the Mac and iOS; on the Web a blur goes with the look that said it.
- Accessibility: on iOS, under VoiceOver, a color picker and a switch say what the application says of them - name,
  kind, value, whether VoiceOver meets them - where UIKit's own words stood; on the Web words made at run time and
  told to the screen reader are said as asked, a list the user chooses in names its items options, and a shortcut on
  the plus key is named as assistive technology reads it. On Windows assistive technology choosing a segment or a tab
  of a row that has left no longer stops the application answering.
- Hosts: on GTK a popover waiting for its hidden anchor, the frame clock and a press hold what they use; Windows keeps
  no record of what an application told the screen reader or launched, and a password field swapped in lets the
  control before it go.
- Testing: a test window acts only as its user can - a slider's thumb stops at its ends, a value that is no number
  slides nothing, and a switch's or a field's act is no label's.
- Pictures: on the Mac and iOS a picture larger than the whole budget of pictures kept no longer pushes every other
  one out, and what is kept follows that budget alone until the system says memory runs short.
- Gallery: on the Web the Map sample makes Google's map once and hands it on, as Google asks maps to be reused, so
  shown again it leaves no map behind.

### Tooling

- The examples in the libraries' documentation comments are held to the library as it stands
  (`DocCommentExamplesTests`).
- A host's driver opens a view's context menu as the user asks for it and reads the menu shown (`UserAct.openMenu`,
  `HostDriver.shownMenu(over:)`), and the UIKit suite runs as VoiceOver does, UIKit's accessibility answering.
- Every host's suite writes every case of every closed vocabulary to every element wearing it and holds the host to
  taking each (`ClosedVocabularies`); Android walks it in parts a phone takes.

## 0.8.3 - 2026-11-09

### Breaking changes

- **A page's title is `.pageTitle(_:)`.** `.title(_:)` written on the view a page shows is `.pageTitle(_:)`, as
  `.pageIcon(_:)` and `.pageBackground(_:)` are: `SettingsPage().pageTitle("Settings")`. A map marker keeps its
  `.title(_:)`.
- **A page says no subtitle.** The line under a page's title is no longer offered: `View.subtitle(_:)` and
  `PageContract.subtitle` are gone, and a page says what it needs in its title or in its content. A map marker keeps
  its `subtitle`.
- **A sheet stands over the window's overlays.** Overlays declared on a window's page stand over every page it shows
  and under its sheets, on every platform; overlays declared on a sheet's page stand over that sheet, which on iOS,
  GTK and the Web they did not. An overlay meant to cover a sheet is declared on the sheet's page.

### New

- **A branch is written in its localization's language.** A `Localization` given with `.environment(_:)` says the
  language it speaks on its branch: a screen reader reads the words there in it and the platform sets them by its
  rules - every view on iOS, Windows and the Web, a text's words on the Mac, Android and GTK. The Web page says the
  browser's language until the application says its own. A host reads it as `LanguageElementContract.language`.
- What a host writes for the user itself - a split button's arrow, a map pin's details button, a save named nothing -
  speaks the user's language.

### Fixed

- Numbers: a number that is none - NaN or infinite - is no value to a view, and a number past what a toolkit counts
  no longer ends the process: a range's ends, a line limit, a prompt's bound, a grid's tracks, a day outside the
  years 1 to 9999, a font weight, a wheel, a hand, a map region off the globe, a stepped number on the Web, and sizes
  and spacing on GTK and WinUI.
- Pages and sheets: a sheet stays as the window is arranged anew; a sheet shown again shows its page on GTK and WinUI;
  the way back is named by the page beneath it; a page saying no title stays named on GTK; each group behind a bar's
  More is a section of its menu; a page's scroller keeps clear of the system bars as its axes change.
- A view whose root may change: a key reaches what it holds, the chrome reads its bars and tabs, a list item offers
  its swipe actions, and a sheet shows the arrangement it holds.
- Input: on Android a view with no hold or menu takes no long press; the keypad's Enter presses Return on Android and
  GTK; on the Web and WinUI a field turns into its case what is typed however the words come - a paste, an input
  method; a button whose role is taken away wears plain words again.
- State and time: a scene value holding a map keyed by a key type comes back as it went; a ticker ticks no further
  than its limit; a state's move arrives even when the last control carrying it leaves before the move begins; a new
  application starts without the theme and accent of the one before; the Apple hosts read the time on the Gregorian
  calendar whatever calendar the user reads; reading the time throws, rather than ending the process, where a host
  answers no number.
- Drawing, web views and maps: an arc's flags written together are read; a web view keeps the user's page as its
  host is told the whole tree again; a script answering NaN or a date no longer ends the application.
- Hosts: a picture keeps its size as Android's display density changes, and a window made again at the new density
  stands alone in its root; GTK paints a journey's style where it lands rather than adding to its style sheet every
  frame.

### Tooling

- CONTRIBUTING says how comments and design notes are written: under a quarter of a file's lines, with a reason, a
  trap or a rule in `docs/design` behind a `Design:` reference.
- The Gallery's window overlay sample opens a sheet with a notice of its own.

## 0.8.2 - 2026-11-08

### Breaking changes

- **Apple's systems from 26.4.** StateUI runs on iOS, iPadOS, Mac Catalyst and macOS 26.4 or newer: an application's
  manifest says `.iOS("26.4")`, `.macCatalyst("26.4")` and `.macOS("26.4")`. The Swift runtime of 26.0 to 26.2 stops
  the process where one isolated deinit runs inside another.
- **A control takes its purpose value once, in its initializer.** A text's words, a toggle's words and state, a
  slider's or a stepper's value, a picker's date or time, a line's ends, a canvas's drawing and a web view's address
  are given where the control is made; the modifiers that set them again, and a style's setters of them, are no
  longer offered.
- **Every kind is named a kind.** `MapType` is `MapKind`, `MarkerType` is `MarkerKind`, `WindowType` is `WindowKind`
  and `WebNavigationType` is `WebNavigationKind`; `Map.type`, `Marker.type` and a web navigation's `type` are `kind`.
- **Dates and times are read by a format.** `DateStyle` is `DateFormat`, and a time picker's `.format(_:)` takes a
  `TimeFormat` - `.short` unless said. A date picker's `minimumDate` and `maximumDate` are `minimum` and `maximum`.
- **A page's icon is `pageIcon`.** `.icon(_:)` on a view that stands as a page is `.pageIcon(_:)`; a button's
  `icon` is its own picture.
- **A drop is heard as it happens.** `.onDragOver`, `.onDragLeave` and `.onDrop` are `.onDragEntered`,
  `.onDragExited` and `.onDropped`.
- **A view's presence to accessibility is one setting.** `.isAccessibilityHidden(_:)` and
  `.hidesChildrenFromAccessibility(_:)` are `.accessibilityPresence(_:)`: `.element`, `.hidden` or
  `.hiddenWithContents`.
- **The debug inspector says so.** `InspectorButton` is `DebugInspectorButton`, `Inspector.Place` is
  `DebugInspector.Place` and `ToolbarButton.inspector` is `.debugInspector`; a window's inspector is
  `window.debugInspector`, the place it shows in or nil, where `openInspector()`, `closeInspector()`,
  `toggleInspector()` and `isInspectorOpen` stood.
- **An event is written one way.** A policy is always `policy:`, after the event's own arguments, and every event is
  heard plainly, with a policy or through a gate. `Picker.onSelectedIndexChanged` is `.onSelectionChanged`. A swipe
  hears a `SwipeDirections` set and reports the one direction it took.
- **Motion says what moves.** A motion layout's `.motion(_:)` for its parameters is `.parameterMotion(_:)`;
  `.followsLayout(response:damping:)` is `.layoutBody(.followsLayout(response:damping:))`. `LayoutInput`'s
  `pointsPerUnit:` is `lengthPerUnit:`. `Motion.custom`, `LayoutInput.Travel` and `MotionLanes` are gone.
- **A clock reads in seconds.** `EngineCycle.now`, `.elapsed` and `.mostElapsed` are `nowSeconds`, `elapsedSeconds`
  and `mostElapsedSeconds`. `Ticker.isRepeating` is gone: a delay is a ticker with `limit: 1`, and `$ticker.interval`
  and `$ticker.limit` are bindings.
- **A fact says what is; a request may be nil.** `application.info.versionString` and `buildString` are `version`
  and `build`, `device.info.versionString` is `platformVersion`. `LocaleChoice` and `ColorScheme.system` are gone: a
  locale choice and `application.colorScheme` are nil to follow the system. `LocaleTag.direction` and
  `LocaleInfo.layoutDirection` are `writingDirection`, a `WritingDirection`.
- **The platform's own choice reads automatic.** `GridLength.auto`, `GridTracks.auto`, `InputPurpose.default`,
  `SubmitLabel.default` and `ToolbarStyle.system` are `.automatic`; `TextCase.default` is `.none`.
- **Drawing speaks a transform's words.** `Draw.saveState()`, `.restoreState()`, `.translateBy` and `.scaleBy` are
  `saveGraphics()`, `restoreGraphics()`, `translate` and `scale`, with `scaleX` and `scaleY`.
- **Aims say where.** `Aim.scrollTo` is `scroll(to:anchor:)` and `Aim.moveToRegion` is `show(_:)`.
- **A color is a background.** Every background takes a color or a brush; `Brush.solidColor` is gone.
- **The application's surface names no host value.** Values only a host reads - a selection's mode, a corner's
  radii, a web view's source, a kept value's kind - leave what an application writes; every view slot is a builder,
  and every carried property takes a state.
- **Host authors.** An element wears tiers - `RangeElement`, `PopupElement`, `PressElement`, `ToggleElement`,
  `SubmitElement` and the others - and a member's key names its contract (`Text.maximumLines`). A state crosses to a
  control by its `StatePassage`. A head imports StateUI by name and starts its host by the host's name; Android's
  `Java.call` is generic over the answer it reads. The host layer fills in a range's unsaid ends, and each host's
  module stands recorded in `lib/StateUI/exports/api/`.

### New

- `.accessibilityPresence(_:)`, `SwipeDirections`, `WritingDirection`, `Menu.joins(_:)` to place a menu in the
  platform's, `ButtonRole.normal`, and the window's and session's own settings as bindings (`window.$title`,
  `$width`, `$height`, `application.$colorScheme`, `localization.$language`).

### Fixed

- Identity: no key holds a NUL, a value stands in one place under one provider, a rebuilt element's key stands once
  on its walk, and a host's tokens stand apart from an author's ids.
- Lists: a list shows the header it was last given, an item's value stands once, the end is told again as items come
  or go, and a collection's handlers run in the order written.
- Handlers: each composed handler has a gate of its own, a handler no longer written ends its runs, a run superseded
  in its first step is cancelled, and an aimed act begins on the control standing then.
- Text and locale: a language tag is read as BCP 47 writes it, every host tells the user's languages in order, a
  year or a number of any size round-trips through its text, and typed words are counted as they stand.
- Input: what began on a view ends as it is disabled, a gesture taken away stays away to its end, and on the Mac
  input meets a view where it is drawn and a flattened view takes none.
- Hosts: the keyboard is found in a sheet over a stack, a hidden element says nothing of its own, a drawing's pixels
  keep no view that left, an arc of any angle is drawn at once, a web view reloads its current source, and on WinUI
  a list's rows and a popover draw no line along their top.

### Tooling

- The test window acts as its user can and waits for the work an act began; a closed test window leaves no work
  behind.
- The VS Code extension, the scripts and the manifests name one floor, which `ToolchainTests` holds.

## 0.8.1 - 2026-11-02

### Breaking changes

- **The clock is the application's.** `ClockTime.now()` is `application.clock.now()`, the day
  `application.clock.today()`, and `TimeZoneInfo.utcOffset(of:on:)` is `application.clock.utcOffset(of:on:)`, its zone
  a `TimeZoneName`. The user's zone is `locale.timeZone`, a `TimeZoneName?`, nil until the host has said;
  `TimeZoneInfo` is gone. Host authors: `ApplicationContract.currentTimeZone` is gone, and `currentTime` answers year,
  month, day, hour, minute, second and millisecond; `ActToolkit.localTime()` answers a `LocalTime`.
- **An application registers itself.** Each head names its application with `NotesApp.register()` - the type is
  public, with a `public init()` the protocol now asks for; `registerApplication()` is gone. An act of the
  application's is `application.call(_:_:)`, awaited, or `application.tell(_:_:)`, not awaited; `stateUICall` and
  `stateUISend` are gone. `stateUIVersion()` is `application.info.libraryVersion`, and `stateUIPlatform()` is
  `device.info.platform` with `device.info.architecture`.
- **Every session stands in one phase.** `SessionPhase` - `.active`, `.inactive`, `.background` - is the
  application's, a scene's and a window's; `ApplicationPhase`, `ScenePhase` and `WindowPhase` are gone. A window's
  `.created`, `.activated`, `.deactivated`, `.stopped`, `.resumed` and `.destroying` read as `.inactive`, `.active`,
  `.inactive` and `.background`: save on `.background`. Host authors: `WindowContract.resumed` is gone.
- **A tap is a tap.** `Map.onMapClicked { }` is `Map.onLocationTapped { location in }`;
  `MotionLayout.onItemTapped { item in }` is `onItemActivated { id in }`, and `onItemDragged` and `onItemDismissed`
  hand the item's identity as a list's and a gallery's events do - `ItemDrag<ID>`'s `id` and `over`, its `speed` now
  `velocity`. Host authors: `MapContract.mapClicked` is `locationTapped`.
- **A gesture tells points.** `PanUpdate`'s `totalX` and `totalY`, `velocityX` and `velocityY` are `total` and
  `velocity`, each a `Point`, and `at` says where the press is now; `PinchUpdate.scaleOrigin` is `pivot`. A canvas
  hears a press as every view does: `Canvas.onPressed`, `.onDragged` and `.onReleased` are gone - `.onPointerPressed`,
  `.onPanUpdated`'s `at` and `.onPointerReleased` tell it, in the canvas's own points. Host authors:
  `CanvasContract.pressed`, `.dragged` and `.released` are gone; `ViewContract.panUpdated` carries where the press
  is, and `HeardInput.drag` takes `from:`, where the press began.
- **A conversion is written with its way back, in the source's type.** `$x.convert { … }.convertBack { … }` is
  `$x.convert { … } back: { … }`, or `convert(_:back:)`; `back` is `(Out) -> Value`, so a way back answering another
  type no longer compiles, and a way back that comes and goes is one call, `back: editing ? { … } : nil`.
  `.multi($a, $b).convert { … }.convertBack { … }` is `.multi($a, $b).convert(_:back:)`.
- **A scroller names its axes as a set.** `.orientation(.horizontal)` is `.axes(.horizontal)`, `.both` is `.all`
  and `.neither` is `[]` (`ScrollAxes`); `LayoutInput.Orientation` is `Orientation`. Host authors:
  `ScrollViewContract.orientation` is `axes`, its value bits.
- **One word names an address.** `WebView(_ address:)`, `.source(_ address:)` and `.source(html:baseAddress:)`, a
  navigation's `address`, `Link(_:address:)`, `share(address:)` and `share(text:address:)`. Host authors:
  `LinkContract.destination` is `address`, `WebViewSource.url` is `.address`, and `ApplicationContract.launchLink` is
  `launchAddress`.
- **A library error names its reason as a case:** `StateUIError` is `.notPerformed(act:reason:)`,
  `.unreadableAnswer(act:answered:declared:)`, `.aimOnNoView`, `.aimOnTwoViews`, `.noItem` or
  `.writesWhileBuilding`, and its `description` says the words; `StateUIError.message` and `StateUIError(message:)`
  are gone.
- **What the host has not said is nil.** `device.battery.chargeLevel` - also where no battery stands - and
  `device.display.width`, `height`, `density` and `refreshRate` are optional: no `-1` or `0` stands for a fact.
- **The user's language is a tag.** `locale.language` is a `LocaleTag?` - `locale.language?.region` is the region,
  `.identifier` the whole tag; `LocaleInfo.region` and `LocaleInfo.name` are gone.
- A list's parts are sections: `ItemsView(groups:)` is `ItemsView(sections:)`, and `scrollTo(_:inGroup:)` is
  `scrollTo(_:inSection:)`.
- `.bottomBar(edge:)` is `.bottomBar(scrollEdge:)`. Host authors: `BottomBarContract.edge` is `scrollEdge`.
- An event's handler takes no label: `accessibilityAction("Clear") { }`, `.onKeyPressed([.escape]) { }` - a list of
  keys - and `.onVisualStateChanged([.pressed]) { }`, a list of states; none hears every state.
- `.eased(length, curve)` is `.eased(length, curve: curve)`; `.followsLayout(.spring(response:damping:))` is
  `.followsLayout(response:damping:)`, on a view and on `LayoutBody`; `clipboard.text()` and `write(text:)` are
  `read()` and `write(_:)`; `Asks` is `Cadence`; `GalleryArrangement.default` is `.wheel`; `confirm`'s `accept:` and
  every question's `message:` may be left out. `State.get()` is gone - read `wrappedValue`.
- A marker's `.label(_:)` is `.title(_:)`, and a map's `.mapType(_:)` is `.type(_:)`, as a marker's is. Host authors:
  `MarkerContract.label` is `title`, and `MapContract.mapType` is `type`.
- A line is drawn between two points, `Line(from: Point(0, 0), to: Point(240, 0))`: `.x1`, `.y1`, `.x2` and `.y2`
  are `.from(_:)` and `.to(_:)`, each a `Point` or its state. Host authors: `LineContract.x1` to `y2` are `from` and
  `to`.
- An area is a rectangle: `.area(.absolute(Rect(16, 16, 120, 40)))`, `.proportional(Rect(0.5, 0, 0.5, 1))`.
- `Color(red:green:blue:alpha:)` is `Color(red:green:blue:opacity:)`, its opacity from 0 to 1 as everywhere else.
- `ProgressBar($done)` and `Spinner($loading)` take a state, as `Slider($v)` does.
- `.draggable(text:canDrag:onDragStarting:)` is `.dragText(_:)`, `.isDraggable(_:)` and `.onDragStarting { }`. Host
  authors: `ViewContract.canDrag` is `isDraggable`.
- An initializer names what its builder builds - `Group(content:)`, `GeometryReader(content:)`,
  `Canvas(drawing:)`, `StyleSheet(styles:)`, `ToolbarGroup(items:)`; a trailing closure reads as before.
- On Android `clipboard.read()` throws where the window is not in focus - the platform hands it nothing - in place
  of answering nil.
- Extension authors: `StyleBag` is `Styling`, and `StyleBase` and `StyleState` are `StyleScope.Whole` and
  `StyleScope.VisualState` - `extension Styling: MyControlProperties where Target == MyControl {}`. `StyleTarget`
  requires `static var nodeType: NodeType` in place of `init()`: an application's own control writes
  `extension RatingBar: StyleTarget { public static var nodeType: NodeType { RatingBarContract.nodeType } }`.
  `PersistentValue.init?(persisted:)` is `init?(persistentValue:)` - a kept value converts as `carried` and
  `init?(carried:)`, `propValue` and `init?(propValue:)` do.

### New

- [Extending StateUI](docs/interface/extending.md) adds an element, a value and the application's own acts and
  events - the second public surface, which the library's own controls are written with; the handbook names every
  public type.
- `ItemsView` and `MotionLayout` are style targets: `Style<ItemsView<String>>()`.
- A question's own buttons and the Mac's menu bar speak the user's language where the application names no words.
- [StateUI for VS Code](docs/editors/VSCode/README.md) is the extension's handbook page, and the extension carries
  it as its readme.

### Fixed

- A chain of conversions follows its first source, a way back no longer written goes, and a conversion nobody read
  lets its source go.
- Two items of an `ItemsView` that describe alike are two items, each keeping its identity as the order changes;
  only the same value twice is said.
- An id stays with the view it is written on, a list's included, whether its lifetime is written before it or
  after.
- A `TextField` or `SearchField` nothing sizes is at least twenty digits wide, its placeholder too, on every host.
- GTK, WinUI and the Web read the time zone again as the application comes back to the front, and WinUI the
  languages.
- A cell no grid has - a row or a column before the first, a span of none, an index past the grid - stands in the
  nearest one there is, said once.
- A task cancelled while it waits for a movement's `arrived()` stops waiting alone; the others hear the end.
- A motion layout hands no host a number that is not finite; a read through a part of an element gone answers the
  element as it last stood.
- A window for a value never stands without one; a link stands at its words' size.
- Pictures cost less memory on Apple's platforms: macOS keeps no bitmap of every size an SVG or a PDF was drawn at
  (the Gallery's footprint after its heaviest samples: 475 MB -> 178 MB), pictures nothing shows are kept within one
  budget of forty million pixels on macOS and iOS, and a picture still shown on iOS is not decoded again after
  memory pressure.
- A WinUI picture opens drawn once, at the size it shows at; a Web page's bar at its foot leaves with its page, and
  the Web relay answers every request once.

### Tooling

- The VS Code extension stands in `editors/VSCode`, `editors/` holding each editor's extension: it is built from a
  checkout by `cd editors/VSCode`, `npm ci` and `npm run package`. An extension installed before this release looks
  for its sources in `lib/StateUI.VSCode`, so it is built and installed once by hand. It restarts the Swift language
  server once more where the Swift extension's restart is refused while the server loads its packages - the first
  activation in a fresh clone failed so.
- The public API stands recorded in two files, `lib/StateUI/exports/api/StateUI.txt` - what an application writes -
  and `StateUI.extending.txt`, what an extension writes.
- A conformance case that pans, pinches or turns two fingers reads the gesture's speed off a still clock, the same on
  every machine; CI runs every Web conformance family.
- CONTRIBUTING says where a feature's pull request is finished: on its own branch where it allows edits by
  maintainers, else on a `feature/<issue>-<short-name>` branch.

## 0.8.0 - 2026-10-31

### Breaking changes

- **A state is lent whole, or its value is handed with an event.** Every member that takes a state takes a
  `Binding<Value>` made from a `@State`: `$name`, or `contact.$name` where a class declares `@State var name`.
  `$state.member` and `$state[i]` are a `StatePart`, which reads, writes and posts but which no member takes, and
  `Binding(get:set:)` is gone. A value that crosses to the host as it is - words, a switch, a number, a date, a
  time, a color - may instead be given as a plain value, the user's change heard in its event:
  `TextField(chore.title).onTextChanged { … }`, `CheckBox(todo.done).onToggled { … }`. A choice the library
  translates - a picker's item, a list's selection, a tab, a stack's pages, a sheet - takes the state alone. Move
  over: make the field a control edits a `@State` of a class, or hand its value and write the change back in the
  event. `@Environment` has no projected value - a provided object's field is `model.$field` - and
  `ApplicationSession.colorScheme` and `.accentColor` are states (`Picker(themes, selection:
  application.$colorScheme)`).
- **A split view shows its sidebar by a modifier.** `SplitView($showsSidebar, sidebar: …, detail: …)` is
  `SplitView(sidebar: …, detail: …).showsSidebar($showsSidebar)`; `flyoutBackground` is
  `sidebarOverlayBackground`.
- **A tab view is typed by its tab** (`TabView<Tab>`), and its `.selection(_:)` takes a state of that type.
- **A window kind names the value it opens for.** `WindowType<Value>` is declared in an extension -
  `extension WindowType where Value == Note { static let note = WindowType("note") }` - and
  `WindowGroup(.note, for: Note.self) { $note in … }` is `WindowGroup(.note) { $note in … }`.
- **A handler's policy stands alone.** `.onClicked(gate: .ignoreWhileRunning) { … }` is
  `.onClicked(.ignoreWhileRunning) { … }`; after an event's own arguments it is `policy:`
  (`.onTapped(count: 2, policy: .waitForPrevious)`); `.none` is `.runConcurrently`; and `gate:` takes only a shared
  `Gate(.ignoreWhileRunning)`, what was `Gatekeeper`.
- **The layout worked out from parameters is `MotionLayout`.** Move over by renaming:

  | Before | Now |
  |---|---|
  | `LayoutEngine` | `MotionLayout` |
  | `LayoutPhase` | `LayoutParameters` |
  | the generic parameter `Phase` | `Parameters` |
  | `LayoutPlaces`, `LayoutPlaces.limits` | `AxisValues`, `AxisValues.endpoints` |
  | the axis's `wraps:` | `periodic:` |
  | `LayoutInput.Axis` | `LayoutInput.Orientation` |
  | `ItemDragStart.across`, `.held` | `.perpendicular`, `.longPress` |

  A throw goes on by one law for the whole layout: `.throwMotion(_:)` replaces the `throwing:` argument of every
  `LayoutInput` (`.magnification(throwing:)` is gone), and a `CarouselView`'s `.throwing(_:)` is `.throwMotion(_:)`.
  A gallery's `onItemTapped { item in }` is `onItemActivated { id in }`, handed the card's identity.
- **A motion is compared, never read apart.** `Motion.law`, `.curve`, `.factor`, `.isInherited`, `.isCustom`,
  `.length` and `Motion.Law` are gone (`motion == .none`). A law given to `move(to:_:)` is that move's alone: a plain
  assignment after it travels on the value's own law. `Sync`, the `sync:` of `engine(following:)` and
  `engine(tracking:)`, and `EngineCycle.sync` are gone - an engine runs on the display's frame.
- **Several sources convert through `multi` alone.** `$a.convert(with: $b) { … }` is `.multi($a, $b).convert { … }`,
  and journeys alike.
- **Controls named for what they show.** `Spacer` is `Space` - it alone grows along a stack - and `Fill` takes the
  room it is offered; `ActivityIndicator` is `Spinner`; `PositionIndicator` is `PositionDots`, with `.dotColor`,
  `.currentDotColor`, `.dotSize`, `.dotShape` and `DotShape`; `Divider` is `Separator`. `RadioButton` and
  `groupName` are gone: a choice among few is `Picker(...).kind(.radio)`, and `CheckBox` and `Switch` say
  their words with `.text(_:)`.
- **A side follows the direction.** `Insets`, `.margin` and `.padding` take `start:` and `end:` where they took
  `left:` and `right:`; `IconPosition.leading` and `.trailing` are `.start` and `.end`.
- **A layout names the edges it runs under.** `.avoidsSafeArea(...)` and `SafeArea` are gone:
  `.ignoresSafeArea(.top)` (`SafeAreaEdges`) runs a layout under the bars and the system's edges it names, and
  keeps it clear of the rest.
- **A toolbar's items are typed.** `ToolbarItem` is what every bar item is: `ToolbarButton`, `ToolbarToggle`,
  `ToolbarLabel` and `ToolbarGroup`. `.toolbar(.trailing, order: 1) { ToolbarItem("Save") }` is
  `.toolbar { ToolbarButton("Save") }`; an item says where it stands with `.placement(.sidebar, at: .end, order: 1)`,
  and `ToolbarSide` and `ToolbarItemPlacement` are gone. A page's `barTitle`, `barSubtitle` and `barIcon` are gone -
  a page names itself with `.title(_:)` and `.subtitle(_:)` - and `barBackgroundColor` is `barBackground`, a color
  or a material.
- **A checked menu entry is a `MenuToggle`**: `MenuItem("Wrap").isOn($wraps)` is `MenuToggle("Wrap", isOn: $wraps)`.
  `.isDestructive(true)` on a menu item or a toolbar button is `.role(.destructive)`. `Button(icon:)` is
  `Button().icon(_:)`, and a button's menu names its kind, `.menu(.split) { … }`. A toolbar button holds a menu as
  a button does, `.showsMenuArrow(_:)` included.
- **A sheet is presented by a view.** `ModalStack` is gone: `.sheet(isPresented: $shown) { … }` and
  `.sheet(item: $item) { item in … }` present a page the state asks for, and the user's dismissal writes `false` or
  `nil`.
- **The window asks; the application acts.** `Dialogs.alert`, `.confirm`, `.chooseAction`, `.prompt`, `.openFile`,
  `.openFiles` and `.saveFile`, `OnScreenKeyboard.hide()` and `Inspector.open/close/toggle/isOpen(in:)` are the
  window's (`@Environment(\.window)`: `window.confirm(...)`, `window.hideOnScreenKeyboard()`,
  `window.openInspector()`) and stand over that window. `Links.launch` and `ScreenReader.announce` are
  `application.launch` and `application.announce`. A choice of actions answers the value chosen:
  `window.chooseAction("Share via", among: Share.allCases, caption: …, destructive: .delete) -> Share?`, `nil` for its
  cancel; `confirm`'s `cancel:` may be left out, and `alert`'s button is `accept:`.
- **A kept key is typed by its value.** `PersistentKey("name", of: T.self)` is `PersistentKey<T>("name")`, declared as
  a static of `extension PersistentKey where Value == T`, and a state of another type does not compile; `SceneKey`
  alike, its value any `Codable`, kept as JSON text - a value an earlier version kept reads as none once.
  `application.persistentKeys` is gone.
- **Names say what a thing is.** `AppInfo` is `ApplicationInfo`; `device.info.deviceType` is
  `device.info.isVirtual: Bool?`; `device.honours(_:)` is `device.honors(_:)`; a catalog's languages are an
  `enum AppLanguage: LocaleTag, CaseIterable`, its associated type `CatalogLanguage`;
  `.automationExcludedWithChildren(_:)` is `.hidesChildrenFromAccessibility(_:)`.
- **Values are typed.** `Color("#512BD4")` is `Color(hex: 0x512BD4)`, `Color("#80FF0000")` is
  `Color(hex: 0xFF0000, opacity: 0.5)`, and a color from data is `Color(parsing:)`, `nil` for what is no color.
  `Rectangle(.red)` is `Rectangle().fill(.red)`, `Ellipse` and `Capsule` alike; `Image(light:dark:)` is
  `Image(ImageSource(light:dark:))`. `Map(latitude:longitude:radiusMeters:)` is
  `Map(region: MapRegion(center: Location(...), radiusMeters:))`, `Marker("Name").location(latitude:longitude:)` is
  `Marker(at: Location(...)).label("Name")`, and an aim moves a map with `moveToRegion(_:)`.
  `DatePicker.format("D")` is `.format(.long)` (`DateStyle`).
- **One road for each thing.** A scroller's offset is read with `.scrollOffset($offset)`; its `scrollXChanged` and
  `scrollYChanged` events are gone. An array of views is no longer a container's content: write the statements, or a
  `ForEach`. `onKeyPressed`'s handler takes a `KeyPress` (`press.key`, `press.modifiers`). `currentThreadNumber()`
  is gone - ask `MainActor.preconditionIsolated`.
- **A head starts the application in Swift.** `@_cdecl("stateui_app_register") public func stateui_app_register()`
  is `public func registerApplication()`, and `exit(StateUIGTK.run(...))` and `exit(StateUIWinUI.run())` are
  `StateUIGTK.run(...)` and `StateUIWinUI.run()`, which never return.
- **For host and backend authors (`@_spi(Host)`):** `Renderer` is the host's alone - an application tells every
  change by writing a state. `Prop("…")`, `Event("…")` and `Act("…")` are the host's; a member is reached through
  its contract. The motion layout is `MotionLayoutContract`, node type `"MotionLayout"`, its members `parameters`,
  `translationOrientation`, `translationUpdated`, `wheelStepped`, `itemDragUpdated` and `pinchRotationUpdated`;
  `ViewContract.layoutBody` is new. `ButtonContract.showsMenuArrow` is `ButtonMenuElementContract.showsMenuArrow`,
  which a toolbar button wears too. A registered control's `applies([a, b])` is `applies(a, b)`,
  `children(_:members:)` is `children(_:properties:events:)`, and an element reads a state handed to it when it is
  described. `CoreLink.readsKept { name, kind in … }` replaces `persistentKeys` and `restorePersistent`. The tier
  `TextStyleElement` is `TextColorElement`; `HostDeviceInfo` takes `isVirtual:`. A host's motion laws take and give
  speeds per second.

### New

- A two-way control - a field, a switch, a check box, a slider, a stepper, a date or time picker, a color picker -
  takes its value with an event of the user's change: `onTextChanged`, `onToggled`, `onValueChanged`,
  `onDateChanged`, `onTimeChanged`, `onColorChanged`. A picker tells the index chosen (`onSelectedIndexChanged`), a list its selection
  (`onSelectionChanged`).
- `.popover(isPresented:)` and `.popover(item:)` show the platform's popover by a view, a sheet on a phone. A sheet
  stands as a card on a wide screen, as large as its page asks, and its stack offers a close button
  (`.showsCloseButton(_:)`).
- A page stands a bar at its foot (`.bottomBar { … }`) and a toolbar there (`.toolbar(.bottom) { … }`); a page runs
  under its bars where it says so (`.ignoresSafeArea`). A bar says how rows show at its edge (`.barScrollEdge`), how
  its buttons stand (`.toolbarStyle`, `.toolbarSpacing`) and the color of their words (`.barForegroundColor`); its
  background may be a material. A split view's bar stands in two parts, and `.showsSidebarToggle(false)` hides its
  toggle.
- `Link` opens its address; `.onLinkOpened` hears the links of a view's window, a link of the application's own
  scheme included. `.onHeld` hears a press held on any view. `ColorPicker` opens the platform's own picker.
  `ToolbarToggle` is a setting on the bar, a toolbar button holds a menu (`.menu(_:_:)`), and a button's words may
  stand out of sight and still name it (`.showsText(false)`).
- `application.clipboard` writes and reads text; `window.share(text:link:)` offers the platform's share sheet;
  `application.send(HTTPRequest(...))` sends an HTTP request on every host.
- A scroller or a list is pulled to refresh: `.isRefreshing($refreshing)`, `.onRefreshRequested`,
  `.isRefreshEnabled`. A list item's `.contextMenu` is also its swipe actions on UIKit.
- `.accessibilityRole` and `.accessibilityValue` say what a view made of parts is and holds;
  `.accessibilityAction(_:perform:)` and `.onAccessibilityAdjusted` take a screen reader's actions and steps;
  `device.accessibility` reads less motion, more contrast, a running screen reader and the scale of words.
- `InputPurpose.username`, `.newPassword` and `.oneTimeCode` let the platform fill a sign-in in. Tab, Space, Home,
  End, Page Up and Page Down are keys. On Windows, GNOME and the Web an Edit menu (`.id(StandardMenu.edit)`) holds
  the platform's undo, clipboard and selection entries, as on the Mac and the iPad.
- `StateUITesting` drives an application's own pages in its tests as a user does, on every host's toolkit; the
  starter's test clicks its button.
- `DispatchQueue.main.async` runs on the UI thread on Android, Windows and Linux too.
- `Space`, `Fill`, and a figure filled with a material (`.fill(_:)` takes a `Material`). `Group` and `AnyView` hold a view with no
  element of their own.
- Words of other sizes rest on one baseline (`Alignment.firstBaseline`), a row can wrap onto further lines
  (`HStack { … }.wraps(true)`, `.rowSpacing`, `.lineAlignment`), a row short of room takes it from its words, and
  `.monospacedDigits` draws every digit at one width.
- An application gives its own accent (`application.accentColor`).
- A motion layout may mirror right to left (`.mirrorsRightToLeft(true)`); its views move as bodies
  (`.dynamics(_:)`, `.layoutBody(_:)`, `.followsLayout(_:)`), it tells once it rests (`.onSettled`), and an axis of
  keyframes alone needs no input. A gallery's cards may follow their places (`.itemBody(_:)`).
- `Motion.glide(longest:)` is a public motion law, setting out at its value's speed; `journey.reach(_:)` says where a
  motion would bring a value. Every gesture tells how fast it goes (`PanUpdate.velocityX`, `.velocityY`,
  `PinchUpdate.velocity`, `.onRotationUpdated`), and a dragged item knows what it is over.
- `.onHostEvent(event) { … }` hears a host event while its view stands, and a field takes an outline of its own
  (`.stroke`, `.shape`, `.lineWidth`).
- An application's own control raises the events of the tiers it wears (`reports.raise`).

### Fixed

- A tapped view presses as a button on every host, and a single tap is pressed as a button is; a press that traveled
  is no tap, a touch catching a moving or springing list presses no row, and a held finger's menu stays as it lifts.
- A placed opacity no longer wakes UIKit's focus system: with a hardware keyboard, a motion layout and the Home
  screen no longer jump once a second on the iPad.
- A drawn picture under a moving transform stands as pixels of the size it is shown at on AppKit, so a thrown or
  zoomed picture no longer stutters, and a box that did not change draws nothing anew.
- A tabbed view's tabs come back after a tab that is a stack, stand in the middle of their bar, and its bar moves at
  once on GTK.
- A traveling layout lays out at its destination, a button's words stand where it travels to, and a field keeps the
  keyboard as its row moves.
- A closed window's views are let go on every host; a UIKit bar button no longer outlives its element.
- On Android pages no longer slide through each other on a push, a list cuts its cells at its edges and reports where
  it stands, a view is never a pixel short, the window draws edge to edge, and a theme holds before Android 12.
- A grid draws its children in their order, a grid child spanning tracks asks its room of them, and a child's new
  words arrange its layout again.
- A UIKit list chooses many with taps; a GTK sheet fits its window; a WinUI bar's buttons stand as a toolbar's.

### Faster

- A ticker's tick rebuilds only the views that read its values, and sheets taken together go in one render.
- A motion layout moving alone arranges no child.

### Tooling

- The public API stands recorded in `lib/StateUI/exports/api/StateUI.txt`, held by the suite; every interface
  example in the handbook compiles, and a Gallery sample's listed code is the code that runs.
- An element a host keeps after it left is counted, and a closed window's views are proven let go.

## 0.7.1 - 2026-10-20

### Breaking changes

- **An identity is compared as the value it is.** `.id(_:)` and `ForEach`'s `id:` match an element by its value,
  not by its description: two values that describe themselves alike - two instances of one class - are two
  elements, and a route or a tab need not describe itself apart from the others. `Node.id` can no longer be set;
  a view takes its identity with `.id(_:)`.
- **For host and backend authors (`@_spi(Host)`):** AppKit and UIKit share one web view, one map and the
  system's facts from `StateUIApple` (`lib/StateUI/StateUI.Apple`). What two hosts decided alike is the host
  layer's, and each host asks it: a scroller's echo, a navigation path change, a run of taps, a hand over a
  layout, a slider's and a stepper's step, a list's estimate and its scroll to an item, a window's dialogs, the
  focus, a frame reader's following (`FrameFollowers.follow(_:of:reads:)`). A collection that learns its cells'
  nearness once a frame tells the cells together (`ItemsCells.hold(_:endingShowing:)`).

### New

- A registered control takes properties together: `applies([...]) { view, values in ... }` hands a view every
  property it names whenever one of them changes, each as its contract's type and whether it changed
  (`ControlValues`) - a web view its agent before its page.
- A member the running host does not realize is said once in Debug, with the reason its register gives:
  "Switch.tint is never realized on this host: AppKit draws it in the accent color the user chooses".
- A host writes its lines, and every complaint the application routes nowhere, where its platform's developers
  read: Apple's system log, WinUI's debugger output, GLib's log, logcat, the browser's console.

### Fixed

- Words held to some lines end with an ellipsis on every host.
- A navigation path change moves alike on every host: a push brings its last page in however many came, a pop
  moves back once, a replacement and reduced motion move nothing. On UIKit two pages no longer slide in at once.
- A page hears it goes when the tree closes its window, and when the user pops it, on every host.
- A question or a file dialog over a window the tree closes is answered as dismissed, and the next one asks.
- A text field's bound counts characters on every host, a question's field included; WinUI, Android and the Web
  counted UTF-16 units.
- A slider's keyboard step and a stepper's step follow one arithmetic on every host, and a fractional step lands
  on its decimals: 0.2 and a step of 0.1 make 0.3. AppKit's arrow keys moved a twentieth and Page Up to the end;
  Android's slider stepped a twentieth; UIKit's progress view took a value that is not a number.
- A label's and a field's start follows the layout's direction on AppKit and UIKit, not the script of their words.
- A vector picture stretched to its room is drawn at the room's own pixels on GTK and WinUI - on GTK it was
  covered and squeezed.
- Android and WinUI count a run of taps with the platform's own interval and distance.
- A scroll to an item glides there unless the user asks for less motion, on every host.
- On Android and WinUI a layout the toolkit narrows is placed before it is drawn, not a frame behind its width.
- A chosen item's band is the accent at a fifth on every host, and a map's search result is purple on the Web
  too.

### Faster

- A body is built only for what it read: a page whose body ends on a view with its own state is no longer built
  for that state. In the host layer's benchmark, scrolling 1000 rows builds some 1200 bodies, against 5500.
- A render that makes no element spells no identity as text.
- On the Web a change inside a child arranges none of its ancestors, and a list takes the cells the browser saw
  coming and going in one frame together, with one render. A fling of 20 000 points a second in Chrome keeps every
  frame on time, where the rows in view stood empty until the list stopped; a list's page opens in some 1.9 s in
  WebKit with no JIT, against 3.8 s, and with the JIT in some 160 ms, against 530. Measured on an M1 Max MacBook
  Pro.

### Tooling

- The host layer's benchmarks gate four gestures' work by counts in every run; a walk opens every Gallery sample
  and checks nothing it made stays alive; the Web modules hold their size budgets.

## 0.7.0 - 2026-10-19

### Breaking changes

- **Motion lengths are durations.** `.eased(400, .cubicOut)` is `.eased(.milliseconds(400), .cubicOut)`, and
  `.spring(response: 320)` is `.spring(response: .milliseconds(320))`.
- **A gate stands only where a handler awaits.** A handler with no `await` takes no `gate:` -
  `.onClicked { count += 1 }`; one that awaits names what a second event does while it runs -
  `.onClicked(gate: .ignoreWhileRunning) { try await save() }`.
- **A layout engine's axis is one declaration.** `.input(_:)`, `.snapTargets(_:)` and `.wraps` are gone:
  `.axis(input: .scroll(.horizontal), range: 0...2, snaps: .every(1))`, with `keyframes:` and `wraps:`
  where the axis has them.
- **`move(to:_:)` takes a law, never an optional one.** `$x.journey.move(to: 0)` moves under the value's own law
  and `$x.journey.move(to: 0, .none)` under no motion - which an optional law read as "none given", and animated.
- **`convertBack` hears the user's changes alone.** A value the application writes goes forward as written:
  `volume = 0.123` through a slider converting by hundredths stays 0.123 instead of coming back as 0.12.
- **A layout engine with no motion of its own moves under the application's** (`application.motion`), as every
  value a host carries does, rather than under `.standard`.
- **A GTK or a WinUI head exits with the status its host's run returns**: `exit(StateUIGTK.run(...))`, as the
  templates write it.
- **For host and backend authors (`@_spi(Host)`):** a host's register is written with the contracts' members -
  `.complete(SwitchContract.isOn)`, `.notPlanned(VisualElementContract.background, on: SliderContract.self,
  reason: ...)` - and names elements by their contracts (`byApplication: [MapContract.self]`), as does
  `HostRuntime.start(unrealized:)`; a misspelled name no longer compiles.

### New

- The layout engine: keyframes on an axis; a pan in every direction; two fingers move an axis by spreading and
  turning; a press dragged with ⌥ or Alt is two mirrored fingers; a wheel turned with Control is a pinch; the hand
  carries the view in front; a view can be taken by the hand. `CarouselView` stands its cards as a deck too.
- Every value modifier has its binding twin beside it.
- A split view tells whether its sidebar lies over the page.
- `StateUIFoundation`: the platform's C library behind one import (`exp`, `sin`), the same on every platform.
- `STATEUI_PROBE=1` times a runtime's stages, once a second; on the Web also what the page spends.

### Fixed

- Some 140 defects a module-by-module audit found, each with the test that would have caught it, in the core,
  the host layer, every host, the conformance runner and the tools. Among them: a carried view keeps its body's
  handlers; a state with no number no longer holds the frame clock awake; a replaced element keeps its engines;
  Android's acts outlive the activity they began in; GTK lets go of a page the stack takes away; the Web never
  runs a `javascript:` address; on UIKit a sheet and a question in one turn no longer lock the window.
- On an iPad a page beside a sliding sidebar narrows with it frame by frame, its layout placed in the frame that
  measured it; what a layout pass reports moves no animation on, on every host.
- On UIKit a scroller tied to `.scrollOffset($)` stretches past its edge as the user pulls it.
- On an iPhone a page turned to landscape and back hears its new room with the display already turned.
- A list scrolled to an item stands it where the anchor says once the rows around it are measured, on UIKit,
  AppKit, GTK and the Web - on an iPad it stood a point short; the user moving the list lets it go.
- A change that moves a list's rows - an item put first, one taken out - builds the items it brings into view in
  the same render, so the platform's collection measures them as it animates the change: on an iPhone the rows no
  longer jump above where they stood, and on AppKit they no longer settle a few points off once the animation
  ends. AppKit's list keeps its own header and footer through the animation.
- Rendering on the Web is several times cheaper. Measured in WebKit on an M1 Max MacBook Pro: with no JIT, as
  Safari runs WebAssembly on an iPad, a home screen's render at a new icon's place takes some 47 ms, against some
  213 ms, and a list of 1000 rows scrolls at some 41 frames a second, against 27. With the JIT both already kept 60
  frames a second; the same render takes some 4-5 ms, against 8-9, and the list's longest frame some 19 ms, against
  30-37.

### Conformance

- A wait that runs out fails its case, a case proves its own family's contract alone, and a case whose driver
  cannot read what it needs says so: some marks fell, to tell the truth.
- A wait - a session's, a driver's, a host test's - stops as what it waits for holds, rather than asking again to
  its bound.
