# Pages and windows

An application declares its structure as types and builders. An
`Application`'s body is its scene, a `Scene`'s body its windows - a
`WindowGroup` and the windows beside it - and each window shows a view, which
stands on a page. Each declares only what it is made of; what the application,
a scene and a window are while they run lives in their sessions, and what a
page is, its view says.

## Application scene window page

```text
  Application ──body──▶ Scene ──body──▶ WindowGroup ──▶ view ──▶ page ──▶ view tree
                                   ├──▶ Window(.kind), WindowGroup(.kind) ──▶ view
                                   └──▶ WindowGroup(.kind) { $value in } ──▶ view per value

  ApplicationSession    SceneSession        WindowSession             said by its view
  styles, motion law,   closes, with        title, frame,             title, background,
  kept values, opens    its windows         lifecycle                 bar requests, phases
  windows
```

`Application` and `Scene` are protocols with one composition getter each,
`body`, built by `ApplicationBuilder` and `SceneBuilder`. A window shows a
view: an arrangement stands there as the page itself, any other view on a page
element around it. The sessions are objects in the environment of everything
under them, written like any state, and a page is what its view says of it by
modifier, so the tree is steered by `@State` and `@Environment` alone.

## Scenes

A scene is a set of windows and the state they share. An application declares
its scenes, each standing at most once: it opens with its first window -
launch opens the window of the `WindowGroup` with no name, *File ▸ New
Window* one more, `openWindow` one of a kind - and ends with its last
([scenes.md](../core/scenes.md#a-scene-stands-once)).

```text
  struct NotesApp: Application {
      @State private var library = Library()                  every scene's
      var body: some Scene {
          NotesScene().environment(library)
          Window(.about) { AboutPage() }                      a scene of its own
      }
  }

  struct NotesScene: Scene {
      @State private var theme = Theme()                      the scene's
      var body: some Scene {
          WindowGroup { MainPage() }.environment(theme)       launch, New Window: one more
          Window(.fonts) { FontsPanel() }.environment(theme)  one
          WindowGroup(.document) { $id in DocumentPage(id: id) }
      }
  }
```

- A scene's state is its type's own `@State`, and every window of it reads
  it, offered with `.environment` or handed in as a binding. What belongs to
  one window is the `@State` of the view it shows.
- A scene's body takes windows in any number and order (`SceneBuilder`), and
  refuses a view or another scene; an application's body takes scenes
  (`ApplicationBuilder`), a window written there being a scene of its own,
  and refuses a view. A refused expression meets an unavailable
  `buildExpression` of its own, one no available generic overload also
  matches: beside such an overload it would lose, as the type checker
  penalizes what is unavailable.
- An object is offered to a window by `.environment(_:)` on its `WindowGroup`
  or `Window`, and to every window of a scene by `.environment(_:)` on the
  scene where the application names it.
- A window of a kind opens through the application's session,
  `application.openWindow(.fonts)`, in the scene declaring the kind. It may
  hide while another scene is in front, and closes with its scene.
- What the system restores is what was open: each window comes back as its
  kind for its value, and its scene with the values its `@State(sceneKey:)`
  held. A group's value is `Codable` for that reason, and a `WindowKind` name
  is written down with every window, so it should not change between
  versions.

Which scenes stand is the library's to hold (`OpenScenes.swift`), never the
author's. A host maps windows onto the window or scene identities its
platform provides; a platform that shows one window refuses another with
`WindowError.unsupported`.

## A window is a placeholder

A window's node is a placeholder like a composed view's (`Node.window`), so it
is built again on its own when what it reads moves; the view it shows holds the
state. Its `WindowSession` is handed to it by its scene, which keeps it.

The session and the place its scene's inspector docks in, where it docks in
this window, are asked for inside the window's build, so the window is what
builds again when either moves. The session is also offered on the
placeholder itself, so the window's own `@Environment` resolves it as well as
everything under it.

## The children of a window

A window node's children are its page, then the library's own overlay.
The host finds them by type, so the order is this side's to settle, and one
order makes the window's children the same list in every run.

```text
  Window
   ├── SidebarView     the window's page, here a sidebar view
   │    ├── Page         its sidebar and its detail
   │    └── Sheet        what a view in it presents, holding its page
   └── Overlay       the library's: a docked inspector's panel
        └── ZStack       lets a click beside it through
```

What a page lays over the window is declared on it (`.overlays { }`): an
overlay node after the declaring element's own children, holding one ZStack
of the views, so a view coming or going leaves the others the elements they
were. The host lays the overlays of the path it shows - the outer under the
inner - and the library's own over them all
([the overlays of a window](../host/pages.md#the-overlays-of-a-window)). The
inspector docks by a value of its scene (`dockedInspector`), whose panel the
window it docks in lays as it builds.

## Lifecycle reports one by one

A window and a page hear where they stand in their life - created, activated,
appearing, navigated to - through one handler written per report. The
handlers are written out one by one rather than iterated over a collection:
the patch is deterministic, and a dictionary or a set iterated into a message
can differ between two instances within one run. A window's report moves its
session's phase ([a session's phase](../types/sessions.md#a-sessions-phase)).

## A page around a view

A view shown as a screen gets a page element around it (`Node.page`). The page
is kept while the same view stands there - the same kind under the same
explicit id, from the same branch - and made afresh for another: the page says
that as its branch, which the differ compares with its type
([another kind of view](../core/identity-and-diffing.md#another-kind-of-view)). A page position takes its view through `ViewBuilder`,
so an `if`/`else` or a `switch` there keys each branch (`Either`), and two
branches of the same view are two pages, as two branches in a container are
two elements.
The view stays the element it is, one level down, with its state, its inputs
and whatever was written on it.

The view is the page's one child. What it declares for the page's chrome - a
toolbar, menus, overlays - are slot children after the view's
own (modifiers.md, slot children), so gaining one moves nothing. The view is
held as a node - interface, not an input anything compares - so the page is
built with its parent and the view is compared on its own.

## What a view says of its page

What a screen is - its title and icon, its background, whether the navigation
bar and the way back show, the back button's words, the phases it hears - is
said by modifiers on the view a page shows: `.pageTitle`, `.pageIcon`,
`.pageBackground`, `.showsNavigationBar`, `.showsTitle`, `.showsBackButton`,
`.backButtonTitle`, `.onAppearing`, `.onDisappearing`, `.onNavigatedTo`,
`.onNavigatedFrom`. A phase modifier takes a handler and
the others a value; a value taken from a state, `$x`, is a channel the host
follows without a view being built again.

They are held apart from the view's own values (`PageValues`, `pageSays`): the
page's background never meets the view's `.background`, and the page has no
padding of its own - the view's `.padding` is the space inside it. Written on a
composed view, they stand over what its `body` says, as any modifier written on
a view stands over its body (`Node.Composed.expand(over:)`).

The differ describes a page's view before the page itself and the page takes
what the view said: its values, its channels and its handlers. The page reads
none of what the view read. A write to a state the values read builds the view
again, and as the walk returns along the content path - through an anchor, a
wrapper - each element works out again what it forwards from its content and
what it says itself, which it keeps apart (`RenderedNode.ownPageValues`,
`Differ.forwardedPageValues`); a page whose view now says something else is
described again from what the walk left, its members compared and its content
walked once (`continuedPage`). A write only an inset's layer or a parked view
reads says nothing of the page. A page carries only the phases its view hears;
a host raises a phase for which the page carries a handler.

The place decides, not the type, since any view may stand on a page. An
arrangement standing where a page stands is the page. A `NavigationStack`, a
`TabView` or a `SidebarView` takes the title and the icon itself, for where it is
shown as an item of something else, such as a tab, and the background, the
ground of its pages that say none; anything else said of a page there is said
once (`complain`) and left out.
Written on a view no page shows - inside a layout, deeper in a body - what a
view says of its page says nothing, and is said once.

A content wrapper - the `ZStack` of `identityScope(keeping:)`, the `SafeAreaInset`
of `safeAreaInset` - stands where the page's view stood, and its node says that
its first child is the content it wraps (`Node.wrapsPageContent`). Standing
there, it hands the place to that child alone, as an anchor does: the content
says what it says of the page, and the wrapper says that with what is written
on the wrapper over it (`PageValues.merged(under:)`), so a value written after
the modifier wins and a handler written there runs after the content's. Its
other children - the inset's bar, the scope's kept views - stand in a layout
and say nothing. The page reads what the content's build read as well as the
wrapper's, so a write the content's page values follow describes the page
again. A walk that describes the wrapper alone - a scope is described again on
every walk that reaches it - enters it as standing where the page's view
stands (`RenderedNode.atPageRoot`), so what it says stays the page's.


A link the application is asked to open is said of the page too: its window is
given the link, and the page hears it - written on any view the page shows,
or on the arrangement where a page stands, which takes it as it takes a
title. A link is what moves a window's navigation, which a page and an
arrangement own; a view that is no page's says nothing of it.
## A toolbar standing in content

A page says its actions with `.toolbar { }`: a declaration its page's bars
are composed from, with those of the arrangements around it. A `Toolbar { }`
is a view - the same bar, standing where it is written, as wide as its room -
and holds what a page's bar holds, built by the same builder
(`ToolbarBuilder`, `ToolbarContent.groups(standingAt:)`), so
an item is one value in either place.

Its node holds its groups as children, standing as the groups of a bar at a
page's foot do (`BarStanding`): an item wears the styles a foot's item
wears, and a style written for the foot's items dresses both. Its own look is a
bar's (`BarElement`: `.barBackground`, `.barForegroundColor`,
`.barItemLook`, `.barGroupSpacing`), on it or in a `Style<Toolbar>`; it
wears a view's tiers besides, and shows no scroll edge - that is a page's
bar's, which follows a page's scroller.

Given both a `.background` and a `.barBackground`, the bar's ground stands,
and the view's background shows where the bar is given none. Holding
nothing, a toolbar stands not shown, as a view hidden does: no room, and no
spacing of its own in the layout holding it.

A search field in a `Toolbar` is the toolbar's own search, among its parts
([a bar's search](../host/pages.md#a-bars-search)). A `Toolbar`
written inside a control's content is left out as any control is there.

## An arrangement is a view

`NavigationStack`, `TabView` and `SidebarView` are views
(`ElementView`), so a view's `body` may be one. An arrangement stands where a
page stands - a window's view, a page of another arrangement - as the page
itself, with no page element around it. Whether a view builds one is told by
its type (`Node.isArrangement`): an arrangement, or a composed view whose
`body`, followed down, ends on one; the placeholder records the view's type,
and a modifier written on a composed view or a branch names the view it was
written on (`ModifiedContent<Content>`), so a modifier keeps the answer
wherever it stands. A `body` whose `if` chooses between an arrangement and
another view, or that is an `AnyView`, cannot be told by its type, and stands
as a view. A view whose `if/else` chooses between two arrangements, with what
outlives a branch written on it, stands on an anchor holding the arrangement:
the anchor stands where the page stands, and so does what it holds.

Anywhere else an arrangement is left out of what is described and said once
(`complain`): inside a layout, and inside a page, where a view's branch chose
one. A sidebar view stands only as the root of a window or of a sheet - the
element standing it where a page stands, through any anchor between
(`pagePlacer`), is one of the two - so on a stack's page, in a tab or in
another sidebar view's detail it is left out and said once: UIKit refuses to
push a sidebar view controller, and a sidebar reaching under a window's title
bar belongs to the window on every desktop. No type refuses an arrangement in a `VStack`, since a composed view may
hide one in its `body`; the hosts show one only where a page stands. An
arrangement fills where it stands, so it keeps what its contract declares - its
bar, its title and icon where it declares them, its own state - and leaves
out, said once, what a view's modifier writes on it: a width, a margin, a
gesture.

`identityScope(keeping:)` would put the arrangement inside a ZStack.
`wrappingContent` checks the same
root classification as `Node.page` before building the wrapper. An arrangement
keeps its node and reports the ignored modifier. `safeAreaInset(edge:spacing:_:)`
takes the same classification the other way: around an arrangement its inset is
the arrangement's own ([what an arrangement declares](#what-an-arrangement-declares)). A wrapper around ordinary content has a stable
root, even when the child changes branches. When no wrapper is built, the
result preserves the original view's branch behavior. Use the instance when
available. Two values of `AnyView` can hold a fixed tab view and a choice
between a tab view and a stack. Only the choice needs an anchor for its lifetime.

What a screen is - its title, its buttons - its view says of its page. An
arrangement's bar belongs to the arrangement (`BarElement`) and looks the same
whichever page it shows. Its pages have two bars: a word with no edge is
written for both, `at:` writes one (`BottomBarElement`), and the later of two
stands. Which bars an element has is its contract's to say, asked as the word
is written, so an extension on any `BarElement` says the same of a stack as the
stack does; a `Toolbar` is one bar, and `at:` is not among its words. An arrangement standing
where a page stands takes what of a page its contract wears from the same
modifiers (`Node.takeAsArrangement`): a stack and tabs their own title and icon,
for where they are shown as an item of something else, such as a tab. A split
view stands only at a window's or a sheet's root, where nothing presents it as
an item, so it wears no title or icon (`PageElement`) - only the ground of its
pages and the links its window is given (`OpenedLinkElement`); `pageTitle` and
`pageIcon` written on one, or on a view whose body is one, are said once and
left out. They are modifiers of every view - what a view says of its page - so
no type refuses them on a sidebar view alone: an overload of its own marked
unavailable loses to the one every view has, and the call compiles.

## The stack is the state

What is on the native navigation stack is an array the author holds, of the
author's own type. Push is `path.append(_:)`, pop is `path.removeLast()`, back
to the root is `path = []`. There is no navigate call, no route string and no
registry: the stack is the state, so every question about where the
application is has an answer that can be read, tested and serialized on this
side. The host reconciles its native navigation to the described stack.

The destination closure is a `switch` over the author's own type, so the
compiler checks that every route has a page; a misspelled route string would
be a fault the user finds. The root page usually takes the binding: a page that
pushes has to be able to write the path, and `HomePage()` handed nothing
compiles and then cannot navigate.

A model may hold the path - `router.$path` is the path's own state - and be
offered to every page with `.environment(_:)`, naming the moves itself. The
library ships no router: its names would be the library's, and the array is
the whole mechanism.

## An arrangement keys its pages

A page in an arrangement is keyed by the arrangement, never by the author. The
key is what pairs a report with the page it is about, so it belongs to the
mechanism; an `.id()` written on the view stays on the view the page shows.

```text
  NavigationStack   the root              "root"
                    a pushed page         "<depth>/<route>"
  TabView           a tab's page          "<tab>"
  SidebarView         the two pages         "sidebar", "detail"
```

On a stack neither half of the key is enough. Depth alone would hand the page
at index 1, and the `@State` in it, to whatever route replaced it after a pop
and a push. The route alone cannot tell two `.level(2)` pages apart, which a
stack may hold. A route always carries its depth, so no route's key can equal
the root's.

Tabs are keyed by value alone. A tab bar holding one tab twice is a mistake,
and keying by value lets the tabs be reordered without their pages being
rebuilt.

Routes, sheets and tabs are compared as the values they are, the way
`ForEach` keys are (builders.md, ForEach keys are values): a page above the
root is its depth and its value together (`StackedPage`), so any `Hashable`
qualifies.

## What an arrangement declares

An arrangement of pages - a stack, tabs, a sidebar view - holds its pages and,
after them and apart from them, what is declared around it: its slots - a
bar's groups, a menu, a sheet - a word on its scroll edges, and the insets
standing around it (`NodeType.arrangementSlotTypes`), in the order written.
An inset written on an arrangement does not wrap it, as an arrangement stands
where a page stands: it is the arrangement's own and stays as the pages
change. The library's arrangements wear `Arrangement`, whose inset returns
the arrangement itself, so its own modifiers follow in any order; code over
any view reaches the same through the arrangement's type, told at run time. A
type of the application's wearing `Arrangement` arranges no pages: an inset
written on it is left out, and said. On any other view an inset holds the view as its first child and its
layer after (`standingInset`), the view's page values passing through it.
What is declared keeps its identity as pages come and go and as other
declarations appear before it: each stands by a path of its own, its kind and
how many of its kind came before it on the owner it lands on at last - after
a composed view's body and its caller wrote theirs, after an anchor handed
its writing on - numbered as its owner's children are matched
(`Node.numberingDeclarations`), and an inset's
layer by its own path beside the view it holds, so a bar's action appearing
or the view taking an identity moves none of them
([keys](../core/identity-and-diffing.md#keys)). The layer is StateUI's own and
wears no style of the application's (`.style(.platform)`): a style every
ZStack wears changes no inset.

## A pop report only shortens

The platform's own way back - the arrow, the swipe, the system back gesture -
reports only once it has committed: an interactive swipe let go halfway pops
nothing and says nothing. The payload is how deep the stack now is, above the
root, and the path is truncated to match; the next render finds the native
stack already in the described state and does nothing. A modal that goes
without this side saying so - an interactive dismissal, a native back action,
the platform closing one because the page under it went - reports how many
remain, the same way.

The guard only ever shortens. A report as deep as the path already is, or
deeper, has been overtaken by another pop and would otherwise put pages back.
A report overtaken by a push is not recognized and truncates the path: a narrow
race - the user's back press has to land between a handler queuing a push and
that push being described - which resolves the way the user's finger said.
Recognizing it would take numbered reports, a moving part the stack does not
carry.

## Tabs report an index

Which tabs there are is a collection the author holds, of the author's own
type; which one shows is a state of that same type, given beside the tabs:
`TabView(Tab.allCases) { … }.selection($tab)`. A collection rather than a
builder of pages is what makes the keys work: a tab is a value, so the page
for it can be keyed by it. `TabView` is generic over the tab, so a selection
of another type does not compile.

The selection crosses as the index of the current page among the children -
the list the initializer described, so the two cannot mean different things. A
binding that names no tab says nothing, which is not an error: the platform
shows something, reports which, and the binding is written to match. That is
also how removing the selected tab resolves itself, with no rule of its own.

The user's selection arrives as an index into that list and is written only when
it moved: a binding written with the value it already holds would be a render
nobody asked for. The host guards the same from its side, and the pair keeps a
tab switch to exactly one render. A binding of a type the tabs are not names
nothing rather than trapping.

## Sidebar view

A sidebar view is two pages: a sidebar beside the page the user is looking at.
Whether the sidebar shows is a `Bool` the author holds, borrowed two-way.

The sidebar is an ordinary page. Its rows are whatever views the author writes,
a row is a button whose handler assigns state, and no item type, template or
selection of its own is the library's business. The platform's ways in and
out - its sidebar button, an edge swipe, a tap on the dimmed page - report only
once the gesture has finished, whatever it settled on, and are written only
when the value moved.

Where the sidebar stands - over the page or beside it - is the platform's
answer to the room, so it reaches the author as a state the host writes
(`sidebarOverlays`), never one the author writes to the host: whether a
choice closes the sidebar is the author's, and the place is what decides it.
A guess by device - a desktop never closes, a tablet always does - is wrong
in a narrow window and on a tablet turned across.

## A sheet is a state

What is presented over a window is a state of the view presenting it:
`.sheet(isPresented: $editing) { … }` while a flag holds true, `.sheet(item:
$note) { note in … }` while a value holds one. Presenting is writing the
state, closing is writing it back; there is no present call and no completion
to await. The sheet is a slot of the view (`Sheet`), one a view - written
again it stands in - holding its page only while it shows, so its content is
built as it shows and a value's page is keyed by the value: another value is
another page in its place.

A sheet closes three ways, each written onto its state: the user's dismissal
(`isPresentedChanged`), the application's own write, and the view presenting
it leaving the tree (`onDestroying`), which takes the sheet with it. A sheet
declared in a sheet's content stands over it; one presented from beneath
stands over the top one - the host layer orders a window's sheets as they
showed. A sheet has no bar of its own: a `NavigationStack` in it brings one,
in the look of the bar over the view presenting the sheet and with nothing
else from around it, the sheet standing where a page stands; the
bar offers the sheet's close button unless the page it shows says not
(`showsCloseButton`), as it says whether it offers its way back.

## What an arrangement does not offer

- No current page value: the bound path, selection or flag already says where
  the application is, before the host draws anything.
- No push, pop, present or select act: assigning the state is navigation.
- No separate push and pop notifications: the state is the one channel, and
  `.onChanged(path)` observes every committed arrival and departure.
- No page look on a stack: a `NavigationStack` draws its bar and the page on
  top; that page carries its own background and safe-area inset, and its view
  its own padding.
- No builder of tab pages: a builder hands back an anonymous list whose only
  identity is position.
- A toolbar on a stack or tabs stands over every page they show, as a split
  view's stands over the pages of the part it names ([a sidebar view's
  bar](#a-sidebar-views-bar)): each page of a stack or of tabs its own beside it,
  a pushed page none of the page under it.
- No sidebar item type, template, header or footer: the sidebar is a page, and
  a header is a view at its top. No way to keep a sidebar view with its sidebar
  turned off for good: an application with nothing for a sidebar does not use
  one. No shared overlay or split policy: that belongs to a platform's own
  container, and the host adapts its presentation.

## A sidebar view's bar

A sidebar view stands under one bar in two parts - over its sidebar and over its
detail. A page's actions stand in its own column's part, and a sidebar view's own
over every page of the part each names. Where an action stands, it says
itself: `.placement(part, at:, order:)`, each only where said - the part
unsaid being its declarer's (a sidebar page's the sidebar's, a detail page's
and the sidebar view's the detail's), the position the bar's end. A
`Placed` item keeps what it says of where it stands beside its element
and stands in a group of its own built from it (`BarItem.alone`); in a `ToolbarGroup` the group
says it, and an item's own is left out and said once. So a host meets the
placement on groups alone (`ToolbarGroupContract`), never on an item.

## The application is named once

`NotesApp.register()` is the one line an application writes outside its
interface. Each platform's head calls it at startup: its `main.swift`, or on
Android `JNI_OnLoad`, which Android calls by name as it loads the
application's library. The application exports no C function to be named:
its heads are Swift and call it as Swift calls a function. It is a static of
`Application`, which is why the protocol asks for `init()`: the library makes
the application itself, at its first need, so the type is all a head names.

The application is made at its first need - the first render, or the host
reading the keys it keeps - after anything an earlier one wrote into the
application's session has been forgotten, so its `init` starts from nothing.
It is kept for the life of the process, so `@State` declared on it is the
state that outlives every window. Its `init` is where the kept state's keys
are written: the host reads them before the first view is built.
