# Pages on the Web

The Web host shows an application's pages as a web page shows its own: one
window, its bar across the top, and the arrangement of pages in the room
beneath it. What the bar shows is the host layer's `WindowChrome`
([pages](../../host/pages.md)); only its look is the page's.

## The window's bar

The window shows a `<header>` with the role of a toolbar above a stack
or sidebar. A standalone page gets the header for
a visible title, a top action, a search or a menu behind More. An explicit `showsNavigationBar`
overrides that choice. Without the header only the device's safe area
remains above the page. The bar leads with the sidebar view's toggle where the window shows a sidebar view that
offers it (`showsSidebarToggle`), the
way back where the visible stack offers it, and the leading actions the
visible page's path declares. The title stands in the middle, with the
trailing actions and the overflow at its end, each group of actions together,
apart from the next, on a glass of its own where the bar's look is glass. Each action is a button with
its picture, its words beside it where it shows them, its name for assistive
technology and its tooltip; a setting is a two-state button
(`aria-pressed`), tinted in the accent while on, and a
`menuitemcheckbox` behind the overflow. The bar's own buttons - the toggle, the way
back, a sheet's close, the overflow - are named in the library's words, in
the user's language (`ChromeWords`). The bar's material and colors are the
arrangement's, written as CSS variables the stylesheet paints it with - a blur
its backdrop filter under its color, glass drawn as its blur; without them the
bar is the
page's surface, translucent, blurred and deepened over what lies behind it,
the room running under it ([the safe area](#the-safe-area)). A clear bar
paints nothing: a page resting below it shows as it is, the same color as
the page under it, and while the page's rows pass under it, it shows the
automatic edge ([a bar at the top](../../host/layout.md#a-bar-at-the-top)):
a blur in the page's hue (`data-clear`, `data-under`). Beside a sidebar each
part follows its own page - the part over the sidebar stands on the sidebar
under it and shows its edge while the sidebar's rows pass under it
(`data-side-under`); a bar of its own material paints that part with the
sidebar's ground. A line stands under a clear bar alone, over a hard edge. The same title
names the browser's tab, beside the site's name ([The tab](#the-tab)).

Beside a sidebar shown, the bar stands in two parts as wide as the split
view's columns: over the sidebar the title area its page names the
application with - its picture as its mark, 32 high and as wide as its
shape is at that height (no size of its own held), then its title, else
the application's name - at its start, in line with the icons of the rows under it (20
from the edge), the sidebar's
part's actions - its start's at its leading edge, its end's and their own
More before the toggle - and the toggle at the sidebar's edge; the name gives
way before them, cut short with an ellipsis, and the part fits itself before
the detail's does (`BarFit`), the groups it has no room for behind its More. Over the
detail the rest, its title centered over the detail. An item moving between the parts keeps its button and slides there from
where it stood, on the sidebar's slide - at once where the user asks for less
motion. Over a drawer the part is as wide as what it
holds. An open drawer's top is that part, as a sidebar beside the detail has:
the bar stands over the drawer and its shade, the part as wide as the drawer
on the drawer's ground - the bar carries the sidebar view's grounds - with the
name and the toggle that closes the drawer, while what the bar holds for the
page, its back, title and actions, stands hidden under the shade with the
page. With the sidebar hidden the name stands in the sidebar alone, and the
title is centered over the whole bar; a page's title the same as the name is
not said twice. Its toggle hidden too, the part holds nothing and keeps no
place: the way back stands at the bar's start, where the toggle stood. Without a sidebar view the bar names the page alone. The parts follow
from the sidebar view's `data-sidebar`, which the bar repeats, and the page's
width, so no measuring moves them.

The bar shows the application's mark where its title area has one - the
sidebar's page's picture, before its name - and names the page and the
application in words; the browser's tab shows the site's own icon.

The page is one window: an application's second window has no place of its
own in it.

## A bar's items in the application's look

What the application says of a bar's item - its `background`, its outline's
`shape`, `stroke` and `lineWidth`, the room inside it (`padding`), its words'
color and font - stands on the item's own element as inline style over the
stylesheet's look for the bar's items (`barItemLook`): a button's box and
words (`showBarLook`, the same box a control draws, `WebBox`, and the words a
text draws, `WebCSS.font`), a group's box on its group's element
(`WebBarGroup`), with the room between its buttons its `gap`. A group keeps its
element as others come and go, on either edge: a button moved to another would let
the keyboard go. What goes is let go of before what stays is stood
(`WebBarGroup.release`): moved past it, a button would let go of a press begun on
it too. The room
between the bar's groups and its own buttons is the bar's
`--stateui-bar-spacing` (`barGroupSpacing`), else the stylesheet's. What it leaves unsaid
stays as the stylesheet has it, so an outline alone keeps the stylesheet's
fill and its light under the pointer; a background said replaces both, and
the item's own `.hovered` state says how it lights. A button saying the
room inside it is as large as its picture and words and that room, as a
control is: the stylesheet's least size for a bar's button (42) stands only
where it says none.

The states are StateUI's: the button and the group tell the item's element the
pointer coming and going and a press beginning and ending - a finger hovering
over nothing ([the host layer's rule](../../host/runtime.md#a-finger-hovers-over-nothing))
- where it declares a state that follows them, and the differ describes the
item again in that state's values.

A lone item's own group is a group like any other, and wears the groups' look.
The bar's own buttons - the toggle, the way back, More, a sheet's close, and
More at the page's foot - stand as a lone item does, in the box of the
groups' look under the look of the bar's actions at their bar's edge, asked of
StateUI in the state the user puts each in (`BarOwnButtons`); one
`WebOwnButtons` follows each bar's (`WebLookTests`). The words of the bar's
buttons stand at a size in `rem`, so the user's own text size scales them as
it does every word the page shows.

## A bar with no room

The bar measures itself ([a bar with no room](../../host/pages.md#a-bar-with-no-room)):
each standing `BarFit` tries is laid out on it, and the relay says whether its
buttons, title and search field stand over one another or beyond its edges (`crowded`). A
title between the actions takes the bar's middle column, the columns around it
as wide as what they hold (`data-crowded`), its words in the middle of it; one
left less than a few letters' room - 72 pixels - stands hidden
(`data-squeezed`), as an ellipsis alone says nothing. The bar stands its groups
again as the window's width changes, and as the part before the title moves
with a sidebar view's sidebar. A title the page stands at the bar's start
(`data-title-position`) is never centered: it takes the room the actions
leave, its words at that room's start.

A standing tried is measured as it stands at once, so nothing it changes
moves: a bar whose columns moved to a standing would be measured on its way
there, find another, and stand the two in turn, frame after frame. Only the
widths of its first and last columns move, with the sidebar.

## The bar's search

The search slot contains its own Close button when expanded. Its width
includes that button, so the crowding check measures the slot once.
The field reserves space at the inline end. An outside pointer press
releases focus even on a button that usually keeps a text editor active.

A page's search on its bar (`ToolbarSearchField`) is the search field a
`SearchField` is in content, at the bar's end before More, with the
magnifier button it folds into: the bar stands it by the host layer's rule
([a search with no room](../../host/pages.md#a-search-with-no-room)), the
field while it fits beside every group, else the magnifier, which opens the
field across the bar beside the way back (`data-search="opened"`) until it
lets the keyboard go holding no words; a sheet's button closing it stays beside
the field (`data-closes`). A search field matches the buttons on
the bar. A glass bar gives it a capsule as tall as they are, flat among rounded
ones, on a plain button's ground among plain ones, its magnifier at its
start. The window's bar stands outside the room; the bar at a page's foot and a
toolbar in content stand in it, so the bar's field is told by the part holding
it, over the look of the room's fields. They hold the same
(`WebBarSearch`) among their parts, the field there taking the strip's free
room, no narrower than 160 pixels; opened, it takes the strip whole, and asks
for no least width of its own, as a field in a page's room does.

## The bar at the foot

A page's actions for the bar at its foot (`.toolbar(.bottom)`) stand in a
`toolbar` of their own over the page's foot (`WebFootBar`): the page stands
clear of its height, and it stands on the page while nothing passes under it
and on the bar's blur while rows do. Its groups and buttons are the window bar's -
each item keeping its button across renders - standing as the page's path
says of the bar at its foot, its groups as far apart
(`bottomBarItemLook`, `bottomBarGroupSpacing`, `WebLookTests`) - said before the
groups are fitted, whose room the fitting judges - and where
nothing is said bare on a desktop, in
the Web's own look for a bar's buttons (plain: no fill at rest, one under the
pointer and behind a setting that is on), and on their glass on a touch screen, as the host tells the two
apart for `formFactor` (`WebFootBarTests`, `WebTouchFootBarTests`); its leading
groups at its start and the rest at its end, as many as fit by the window
bar's rule (`BarFit`), the rest behind a More at its end. It stands as wide as
its room - a grid's item would grow to its words - and its words take the room
its actions leave, ending short in an ellipsis (`WebFootBarTests`). Words on a bar
(`ToolbarLabel`), on either bar, are a `<span>` standing on the bar itself,
smaller and quieter than its actions, a group of words alone drawing no
glass, wearing the look its words say - a style, a background, a box, the
words' color and font - as a button does, and none where they say none; behind
a More they are an entry nobody can choose.

The bar's room - a `Spacer` written on it - stands among its groups at the
foot as an element of its own (`WebBarRoom`): flexible room takes the free room
of its edge, an edge holding it taking the bar's - both alike where each holds
some - and fixed room stands as wide as it says. Room never leaves for More,
and room after the last group standing stands nowhere (`BarPart.fitting`). The
window's bar keeps no room between its parts, its title centered between them,
and says once that a room written there was left out, as a bar keeping none
does on every host.

## A toolbar standing in content

A `Toolbar` is the bar a page's foot stands (`WebBottomToolbar`, made
`standsInContent`), with a class of its own (`stateui-toolbar`) whose rule
paints the ground, the blur and the color it is given through the bars' own
variables (`--stateui-bar-background`, `--stateui-bar-filter`,
`--stateui-bar-foreground`), and none of its own where it is given none.
It wears its own `barItemLook` and `barGroupSpacing` as the foot wears its,
`.automatic` from the moment it is made. It shows its
groups as its children are arranged, and the browser lays it out as wide as
its room. An unbounded measurement of an in-content toolbar, including one inside another
layout, measures its full inline groups. More takes space in that measurement only when
the author placed commands in the overflow. The fitted bar resumes its previous visibility
when the read finishes.

A page's foot holding nothing hides itself (`hidden`). A toolbar standing
in content writes nothing of its showing: `hidden` is what the host layer's
one rule writes, for a toolbar its owner hid and for one holding nothing,
and a bar writing it from what it holds would show a toolbar its owner hid.

Its view's own `background` is written to a variable of its own
(`--stateui-view-background`), which its rule paints only where the bar is
given no ground: an inline background would cover the bar's.

## The safe area

The page is drawn under a phone's status bar, notch and home indicator
(`viewport-fit=cover`), and the stylesheet passes what stands over each edge
down as `--stateui-over-top`, `-left`, `-bottom` and `-right`, from
`env(safe-area-inset-*)` ([the safe area](../../host/layout.md#the-safe-area)).
The window's bar is a material over the top of its room, as the platforms'
glass bars are: it reaches under the top of the window, its words clear of it
and of the sides, at a height of its own, and the room runs under it, the
bar's depth the top of the room's safe area. A row of tabs stands below it,
its pages clear of nothing at their top; a card sheet stands clear of all of
it in the middle, a phone's sheet from the bottom keeps the bottom and the
sides. A page stands its content clear of what is left by its own padding -
what stands in it then has nothing over that edge (`data-pads`) - but on an
edge where the content lets itself under (`SafeAreaArithmetic.under`), where
the content's scroller takes that padding instead, its rows scrolling under
the bar's material, the first and the last clear of it. The scroller writes
what stands around its document itself (`WebScrollerPadding`): the author's
padding, and what it keeps clear of the page's bars and of a header over it, on
its logical sides, each side one sum, so neither overwrites the other
([its own size](layout.md#a-scrollers-own-size)). What it keeps clear comes in
numbers, as on every host ([below](#a-chain-at-a-pages-content)), never as the
page's CSS depths: a variable turns the document's reach before anything says
so, and a list at its end would be read as standing short of the end it was at -
a conversation's last message left behind the keyboard. The page's own padding and
what its scroller keeps clear trade as an edge turns, in one step that keeps
where the scroller stands (`WebScrollerPadding.keepingTheEnd`): between the two it
reaches less far, and one a little short of its end would be read as standing at
it - there, and again as its size is told, so its room is told it stands so
already (`ScrollerRoom.stands`). The page stands so
again as it changes, and as a view it seeks its scroller through changes - its
content, or a view a layout on the way holds alone (`roomSeekingScroller`):
another view may be its scroller then. The overlays stand clear of all of
it. A view's frame is told from the corner below the bar
(`WebRuntime.contentBox`), where the room's safe area starts.

## A chain at a page's content

A page says its layout space as the
browser lays it out ([a room's chain](../../host/layout.md#a-rooms-chain)):
its whole box, and what of it stands clear of what is over it, read off the
sizes of two boxes of its own (`.stateui-safe-area`) as large as the depths
the page pads by - the same `--stateui-over-*` sums, its bar's height
at the foot: one at its top left corner as wide as the left's depth and as
tall as the top's, one at the other corner the right's and the foot's. Their
sizes, read as CSS lays them out, are what is over each edge exactly - a
fractional depth stays on its own side - and nothing sees or hits them; the
`data-pads` cascade leaves them their depths. The chain's first inset asks it
each time it stands, so the chain takes the page's space as it stands then,
and a box says it again as its size turns - a keyboard come up, a bar shown
or gone, two depths traded with the page's size the same - with nothing of
the application's changing. The page pads itself again wherever its content
runs under other physical sides than it last padded by (`paddedSides`) - its
first space said, an edge a binding turned, a chain at its content or none -
and as its direction turns: the
start its content ignores may stand on the other side then. With each space it
says, it keeps its scroller clear by the numbers the host layer works out
(`keepsScrollerClear(measure:)`) - the room's own part, or a chain's - and as its
own size turns with no depth turned.

## An arrangement's insets

An arrangement holding insets of its own stands in a frame
(`WebArrangementFrame`), a CSS grid: a track for each inset along its side, the
arrangement in the middle. The outermost inset spans the whole of its side, each
further in what those outside it left, so the browser allocates the bands as
their views size, and none is measured by the host. The host layer says each side
as the physical one and a grid counts its columns from where it reads, so the frame
reads left to right (`dir`) in whatever arrangement holds it. The frame pads by what
stands over the room on each side an inset shows on (`data-pads`), and nothing
inside keeps clear of it again; on a side with none the insets stand clear of it
by a margin and the arrangement keeps the depth for its pages. The window's bar
stands beyond the frame, so past a top inset it shows no edge.

## The keyboard

A phone's browser lays its keyboard over the page and leaves the page's own
viewport as it was, showing less of it: the visible part
(`visualViewport`) ends where the keyboard begins. The relay tells the host
each time the visible part moves or changes its size, and the host reads the
keyboard from it (`WebKeyboardPlace`): how far the page's viewport reaches
past the foot of its visible part, at its own scale - nought while the page is
zoomed in, which shows less of it with no keyboard, and nought where the
browser makes the page itself shorter for the keyboard. The host writes it as
`--stateui-keyboard`, and the foot of the safe area is the higher of the
system's own and the keyboard (`--stateui-over-bottom`, the rule of
`SafeAreaArithmetic.bottom`): a page stands clear of the keyboard, its bottom
bar on it, and content that ignores the foot of the safe area runs under it,
as on every host. A phone's sheet from the bottom keeps clear of it too.

## Under the browser's bar

Safari on a phone lays its address bar over the foot of the page, and leaves
the page a viewport that ends where the bar begins. What stands in the page is
painted on under the bar, down to the screen's foot; what is fixed to the page is
cut at the viewport, whatever its height. So the relay marks the page in such a
browser (`data-covered`, WebKit with a touch's callout), and there the window,
a phone's sheet and the shades stand in the page - `position: absolute` - as
much taller as the bar covers:

```text
  100dvh                the viewport, which ends at the bar
  --stateui-covered     from there to the screen's foot: 100lvh + 60px - 100dvh
                        nought where the browser has no such bar: lvh = svh, a page on
                        the home screen, an iPad
  --stateui-foot        the same, and the home indicator or the keyboard over it
```

The 60 points are what the bar still covers shrunk, 58 on a phone with a home
indicator; what reaches past the screen nobody sees. The depth is the foot of the
safe area (`--stateui-over-bottom`) as a home indicator's is: content that
ignores it runs under the bar, its last row clear of it, and everything else -
a bar at the foot, an overlay, a page - stands on the bar.

The page is then taller than its viewport, so the browser could scroll it: the
page takes no scroll of the user's (`overflow: hidden`), and what the browser
scrolls by itself - showing a dialog, focusing a button - the relay takes back
before it is painted. Two things are left alone: a page zoomed in, which is the
user's to move, and a field being typed in, which Safari moves the page to show
over the keyboard - taken back, it would stay under it.

The page goes back once the keyboard has gone: 300 ms after the field lets go,
the page loses the keyboard - a press on Safari's own bar takes it and leaves
the field the active element, so `document.hasFocus()` is asked - or the visual
viewport last changes. iOS 26 refuses `scrollTo` there: the page says it stands
at 0, Safari answers 46, and so on without end, the page's top bar drawn under
the clock. So nothing is told meanwhile, and the body is then cut at the
viewport for 100 ms (`data-cut`, `cutToTheStart`): a page with nowhere to scroll
stands at its start.

The tests mark the page themselves and say the depth, as no other browser lays a
bar there (`WebCoveredFootTests`).

## The document scrolls

Safari shrinks its address bar as the document scrolls under a finger, and for
no scroller inside the page. So where a page is one scroller the document
scrolls in its place. The host knows nothing of it: it goes on asking and
telling the scroller, and the relay answers from the document - its offset, its
size, a view's place in it - and sends the document's scrolls on as the
scroller's.

```text
  html[data-document]          the document scrolls; --stateui-covered is 0, as Safari
                               itself ends the page over its bar
    window                     100svh tall, in the page
      ground                   what holds the scroller, on the color of what holds it
        scroller               as tall as its rows, cut at the sides alone
        pin                    what stands over the rows, fixed to the page
        pin, along the foot    the same, going down as the bar shrinks: 100dvh - 100svh
```

It is the page's shape that lets it, and the application says nothing
(`scrollerForDocument`): one window; one page scroller in sight, scrolling down
alone, as large as the window and longer than it; beside it only what is laid
over it; and nothing from it to the window that would cut the rows, hold what is
fixed, or paint a ground they would run off - a clip, a transform, a filter, a
containment, a gradient, a running animation. A list keeps its own scroller, as
it makes its rows by what its viewport shows, and so does a window with a
sidebar, which has two things to scroll.

Each rule has its trap:

- **A dialog takes the scroller back first.** `showModal()` scrolls the document
  by itself, and a phone's sheet stands in the page. The scroller goes back into
  the window at the same place, before the dialog shows, and to the document
  once it has gone.
- **The page is cut to its start as the document stops scrolling**, as it is
  after the keyboard: grown short under a browser that had it further down, it
  would be held at the end of what is left, 60 points down, and the next page
  begin there.
- **Near the end the scroller is short of that place**, for the window's
  scroller keeps clear of the bar too, which the host says a frame or two later:
  the relay lends it the room until then (`data-document-lent`).
- **Each page of a stack keeps its own place.** The document has one offset, so
  a scroller the document lets go of out of sight keeps its own in `keptPlaces`
  and stands there as it is seen again. The browser's own memory of the offset
  is off (`scrollRestoration`).
- **A scroll under way is not taken over.** A page that comes to fit - a
  page's turn ends, its rows grow - waits for the finger and its throw.
- **The rows are cut at the sides**, `overflow-x: clip`: a `hidden` one would be
  a scroller again, and a view standing out past the side lets the page be
  pulled sideways.
- **A field typed in is the browser's to show**, and nothing is taken back after
  it: the page is a scroller here, not one the keyboard moved.

`WebScrollingDocumentTests` ask for it as the relay does in such a browser
(`data-shrinks`), and hold the places. That Safari's bar shrinks is seen on a
phone alone.

## The color under the window

The page under the window wears the window's color, where the window is one
opaque color (`WebWindowController.pageColor`): `--stateui-page` on the
document, which `body` wears before the page's own surface. Safari on an
iPhone - and a page added to the home screen - paints the strip of its clock
and the ground round its address bar in the color of what stands at the
page's edge: the color of `body` as it changes, but the FIRST color of a
fixed element there - an opaque one, or a translucent one such as the
window's bar, which takes what lies under it as it appears. So the loading
screen stands on `body`'s ground and paints none of its own: an opaque
loading screen held Safari's bars at the page's own surface on a first
visit, under a window of another color. The program writes the window's
color onto the document as it starts, before the window's bar appears, and
the bars wear it from the first visit.

The relay keeps the color in the viewer's browser too (`localStorage`, one
an appearance: `stateui.page-color.light` and `.dark`, as the system's stood
when it was written), and `index.html` wears it before anything is drawn, so
the page loads on the window's color from the second start. A translucent
window, a blur or the platform's own keeps none - the page under it would
show through. A per-viewer convenience: nothing depends on it, and a browser
keeping nothing paints as before.

Under a bar at the page's top Safari keeps the strip of its clock in `body`'s
color, whatever scrolls: the window's, as above. The address bar lies over the
page itself ([under the browser's bar](#under-the-browsers-bar)).

## The tab

The tab names the page the user sees beside the site's name the page's head
gives - its `application-name`, which an application writes in its
`Page/head.html` - as "Home - StateUI": the site's name tells one of the
user's tabs from another, the page's which place of the site it shows. A page
with no title, or an empty one, names the tab by the window's own title; with
neither, or a page named as the site, the tab is the site alone.
Where the head gives no name, the tab is the page's title alone, so a page
the library lays out by itself reads as its window's title. The head's
`<title>` is the page's name before the module runs and what a crawler that
runs no script reads; it is often a sentence, too long to stand beside every
page's title.

## The browser's way back

The browser's own way back - its button, a swipe on a phone - goes back a
step in the window, as the bar's does: while the window offers a way back
(`ShownWindow.backNavigation`) one entry of the page's own stands on the
browser's history, and the browser taking it back takes the window a step
back; where a way back still stands after it, the entry is put back. Where
the window offers none any more - the bar's way back, the program's own -
the page goes back over its entry itself, and does not take that for the
user's - only where the browser stands on that entry, so the page never takes
the user off the site from one it did not put there. One entry, never one a
page: a page the application pushes is the
tree's, and the browser could hand none of them back on its way forward.
A window hears the history move until it closes, and closing lets that
listener go on both sides of the relay. The browser tells a going back
after it is asked, so a window closing before the page's own going back
over its entry is told leaves it to the page: the next window to hear the
history move takes it as the page's, not the user's - a window opened at
once after another's way back went is not taken a step back by it.

A window closing takes its sheets away first, the top one first: each is a
modal dialog of the page's, which would hold every page after it still.

## Overlays

What a window lays over its pages - the overlays its pages declare and the
library's own, in the host layer's order (`ShownWindow`) - stands in
one layer over the window's room, each overlay the room whole, the first
lowest. A touch beside what they hold goes on to the pages: the layer, each
overlay and the layout in it take no touch of their own
(`pointer-events: none`), what they hold does - a layout letting touches
through gives that back to its children only where a child does not let
them through itself.

## A popover

A view's popover is the document's own (`popover="auto"`): the popover
element's layout itself, at the start of the body, placed under its anchor and
kept in the window by the relay's `show_popover`. A menu or a popover opened
from one stands in it: the browser takes an open popover down for another
beside it, and keeps the one the other stands in. A context menu held open in
one goes with it, which the browser does for its own alone. One shown with a
page that slides in, or a sheet that rises, is placed again where that one
comes to rest. A click beside it or Escape takes it down - the browser's light
dismissal - which the host hears from `toggle` and tells as the user's while it
wants the popover shown. The browser tells it a task later than the click that
closed it, so by then the click has acted: a popover wanted and closed in the
page (`isClosedPopover`) is on its way out and is not shown again by what the
click turned in it - but by another value the click asked for, whose content is
named by it - one a flag shows has the same content whatever branch it stands
on. `beforetoggle`, which comes before the click, is no way out of it: the
state is false by then, and the popover's own button, writing true, would open
it again. The layout's grid is written on the element itself, so its look hides
it while it is closed with `display: none !important`.

## Pressed again

A popover's own button, pressed while the popover stands, closes it, and so does
a menu's - as on every platform. The browser's light dismissal has taken it down
by the time the click comes, and the click asks for it anew: a menu's button
opens another menu, and a popover's writes true onto a state the page has
already heard false for - Safari tells the closing before the click a finger
makes, a browser under a mouse after it. So the relay keeps, from the press
going down till its click has done all it does, the popovers and menus that
stood open beside it, each with the element it stands by: what such a press took
down does not show again for it (`WebRelay.pressClosed`). A popover asked for so
tells its state false again; one of another item is another popover, and shows.
A submenu stays as the user presses the item it stands beside.

## Menus

A menu is the host layer's walk of its entries (`MenuEntry`) as a popover over
everything (`popover="auto"`): an item a button, a separator a line, a submenu
a button opening its own popover beside it, inside the one it stands in so that
both stay open. A click beside it or Escape takes it down - the browser's own
light dismissal - and so does choosing an item, which then hears it chosen. A
menu goes as any element an entry of it stands for leaves the page - an item's
or a submenu's: a view's context menu as its menu does, a bar item's as the
item does, the bar's More as the page whose items and menus it lists does, the
system's Edit menu a page joins among them, whose entries no element stands for
- so no entry acts for an element gone. An open menu holds the keyboard: a
field's own keys - a field taking the arrows, Enter or Escape - pass it by, so
its arrows go through its items whatever the field takes, and as it goes the
browser gives the keyboard back to what held it. A popover is kept in the
window whole, under what opened it, above where there is no room under, at the
pointer for a context menu. Its entries stand in a grid of rows each as tall as
it is: WebKit spreads a grid held to a maximum height over its rows, and a menu
of three stood the window's height in Safari. Of views in one another each with
a context menu, the asking is the nearest's that has entries to show, and no
other's. A sheet coming over an open one takes it down, as the browser takes
down its own, and one whose page is out of sight goes with it (`hideCovered`),
so it holds no key of the page that came. A menu of a bar goes with the page
its bar, or its part over a sidebar, stands over, and none opens on a page
already out of sight. It goes by the page and not by its view: a button shown
while the editor has the focus, or while the pointer is over its row, hides as
its menu takes them. A finger held asks by the time it is held and, on some
browsers, by a `contextmenu` of its own: one press opens one menu, asked again
after the lift too, and neither its lift nor the click some browsers send after
it presses anything. The finger is followed in the page itself till it lifts
(`followPress`), as a long press is: a cell takes the pointer of a row pressed
for its own, and a view in it hears no more of that press - a tap would open
the row, and its menu half a second later. A context menu a press still down
opens is the page's to close - a held finger, or a right click, which a Mac's
browser asks for as the button goes down: that press went down before the menu
stood, so its release comes beside the menu, and the browser's light dismissal
- a press and a release beside it - closed it the moment it lifted (Safari on a
phone, and Safari on a Mac for a right click). Opened so, the menu stands as
`popover="manual"` while it is open and closes on a press beside it or Escape,
the relay's own - which keeps that Escape from the sheet under the menu, as the
browser does for its own, and leaves it to a submenu open in the menu first;
the view it belongs to chooses none of its words by the long press and shows no
callout of the browser's (`data-holds-menu`).

A bar's action that is a menu opens its entries under it. The actions
standing behind the bar - its overflow - and the menus the page's path
declares stand in one menu at the bar's end, the overflow first. A view
whose element declares a context menu opens it as the user asks: a right
click, or a finger held still the host layer's hold (`HandReading.longPress`) -
still meaning no farther from where it pressed than a finger goes before
its press is a drag (`WebPress.finger`), so steps each too short to count
still add up; its entries are read as they stand then.

A picker's group stands in a menu as a `role=group` holding a `menuitemradio`
for each row, `aria-checked` on the selected one; the group takes no box of
its own (`display: contents`), so the menu's grid and its keyboard walk go
through the rows as through its items. A row's mark and a setting's check are
drawn, never said (`content: "•" / ""`): the checked state says it.

## The Edit menu

A page keeps no Edit menu of its own, so a menu joining `StandardMenu.edit`
behind the bar's More holds the host layer's entries (`ChromeMenus.editing`).
The page keeps the field the user last typed into (`focusin` on an input, a
text area or editable words), since the menu takes the focus - until it leaves,
or what holds it does, as nothing keeps a field that left - and each entry
hands it back and does its act there (`stateui_web_edit`): undo, redo, cut,
copy and delete through the document's own commands - a cut and a copy want
the user's click, which choosing the entry is - select all through the
field's own, and paste through the clipboard's API, which the browser opens
only where the user allowed it. Its answer comes later: it lands in the field
it was asked for, which takes the focus back, or nowhere once that field left
the page - never in the field the focus went to meanwhile.

## Sheets

A page a view presents stands on a sheet: the browser's own modal
`<dialog>`, which takes the focus and every input until it closes and shades
the page under it - a card in the middle, from the bottom where the page is
narrow, rising there from below the screen as a phone's own sheet does. A
sheet closing moves out before its dialog closes - back below the screen on
a phone's page, fading elsewhere, its shade with it, taking no input on its
way (`data-closing`) - while the tree keeps its page; the window tells the
tree once its animations ran (`after_motion`), and closes the dialog then
([a sheet closing](../../host/tree.md#a-sheet-closing)). On a phone's page a
finger pulls the sheet down where nothing under it scrolls up and down and no
menu or popover stands open in the sheet, whose the finger is then
(`scrolls_under`), the sheet standing under it, and its lift closes it or
lets it back ([a sheet pulled down](../../host/pages.md#a-sheet-pulled-down));
the sheet takes the page's pan (`touch-action: none`) - a scroller in it
keeps its own, a touch-action counting up to the nearest scroller alone -
or the browser would pan the page under the dialog and cancel the finger.
Safari on iOS pans that page by the touch's own moves all the same: a finger
that may pull keeps its `touchmove` from the first, and a scroller in the
sheet chains none of its pan out (`overscroll-behavior: contain`). The dialog stands on its window's background ([a page's
ground](../../host/pages.md#a-pages-ground)): an opaque color as its own, any
other laid over the browser's dialog background as an image layer; the
browser's own where the window says none. A sheet has no bar of its own: a stack in it brings one
(`bringsABar`), the chrome of the sheet's page (`WindowChrome`), its way back
the window's (`ShownWindow.backNavigation`), ending with a button closing the
sheet unless the page says it offers none. The bar stands over the top of
the sheet's room as the window's stands over its room, the room running
under it, the bar's depth the top of the room's safe area. Escape is the user's dismissal as that button is: the browser does not
close the dialog itself, false is written onto the top sheet's state, and a
sheet closes as the tree lets its page go. A modal dialog leaves everything
outside it inert, in the top layer too, so a menu or a popover opened from a sheet
is moved into the sheet's dialog as it shows (`show_popover`), and a popover its
sheet comes with waits for the dialog. The bar's sidebar button shows and hides the
sheet's own columns. The last sheet's
title names the browser's tab.

A sheet over a sheet shades nothing more: the shade is the first sheet's
alone. The newer stands a little lower - twelve points, on a phone's sheet
from the bottom by a shorter height - and the one under it draws back,
smaller and six points up, its top showing above the newer one. A newer
sheet stands before the older in the page, so the stylesheet tells them by
their order; one closing counts for none, so the one under it comes forward
in the same moment the newer moves out. The sheet given the focus back as the one over it closes draws
no ring round itself: the browser's ring round a dialog outlined the whole
sheet, which is no control; what it holds keeps its own ring.

## Questions for the user

An alert, a confirmation, a choice of actions and a prompt are the
browser's modal `<dialog>` too: the title, the message, a prompt's field -
its keys and help the host layer's traits (`InputTraits`) - and a button
for each answer, a choice's actions one under another and its dangerous one
marked. A choice's cancel button answers its caption, as a choice of its
own; Escape answers nothing chosen, as cancelling does where the question
can be cancelled, and dismisses an alert. The dialog is held by the acts' part of
the page until it is answered: its buttons hold it no more than weakly, and
a question nobody held would never answer.

## A sidebar view

A sidebar view stands its sidebar in an `<aside>` beside the detail, apart from
it by a divider down its edge - from the bar's top, whose part over the
sidebar carries the same line, to the window's foot - and over it: the detail
holds its children's z-index to itself (`isolation`), so what a page draws
past its column - a run of cards fanned outward - passes under the sidebar.
Where the
page is narrower than 900 pixels the sidebar stands over the detail as a
drawer, with a shade over the rest that takes it away when tapped; the
toggle in the bar shows and hides it either way. Shown or hidden is the
tree's, else the user's, and the user's choice is heard by the host layer
(`sidebarShown`), which tells the page and the state. The first room the split
view is given decides once (`SidebarAdaptation`): at least the breakpoint
wide, the sidebar shows, as the user's.

The sidebar stands on the sidebar view's material for each place ([a sidebar's
material](../../host/pages.md#a-sidebars-material)): the sidebar view sets a
variable for each - `--stateui-sidebar-ground` and `-filter` beside the
detail, `--stateui-sidebar-overlay-ground` and `-filter` over it - which the style
sheet reads in that place, so a page turning narrow moves the sidebar to the
other with no word from the host. A blur is a backdrop filter under its
color. Over the detail a color is laid over the page's raised surface
(`--stateui-sidebar-overlay-layer`), so a clear window still leaves the sidebar
opaque. None is the page's own: beside the detail the window shows through,
a breath darker - lighter in the light theme - as a desktop sidebar lets it
through; over the detail the page's raised surface. The
window's bar, over a sidebar shown beside the page, stands its part over the
sidebar on the same ground - the window hands the bar the sidebar view's
variables as it writes its chrome - so the sidebar and the bar over it read
as one column, the bar's title part over the detail on the window's.

Beside the detail the sidebar moves in and out: its column opens or closes
while the sidebar slides with the column's edge, both on one timing, and the
bar's parts travel with them - the toggle to the bar's edge, the title to its
middle, the name fading - the widths of its first and last columns stated in
pixels in both states and registered as lengths, so the browser moves them
between the two, the columns between following. The first room's decision, and
the tree's first word, stand at once, the bar's parts with them: what the user
first sees is the page itself (`data-moves`, the sidebar view's and the bar's).
Where the user asks for less motion nothing moves.

## A sidebar sliding beside words

The style sheet slides the sidebar beside the detail; the host follows it on
the runtime's frames ([a sidebar sliding](../../host/motion.md#a-sidebar-sliding)):
a `SidebarSlide` keeping the style sheet's 320 milliseconds holds the frames
and rests the slide, and each frame the detail's width says how far it has
come (`roomProgress`). As the slide sets out from rest the detail's texts are
bound: their boxes are read where the browser lays them out now, as their
layout gives them - no transform drawing them at another size
(`laidOutSize`) - the split stands once where it will rest - no transition,
`data-moves` off - for the boxes to be read again, and stands back before
anything draws, the transition then setting out from there. A slide turned
back amid its way reads nothing: its bound boxes turn back from where they
stand (`turnBoundWords`). Each step of the progress tells each bound text to
measure again, and on the Web that writes its box: its width and height the
bound size in its layout's flow (`boundBox`, over every least and most its
layout gives it, and written again wherever a change places it anew), its
words in the frame they rest in - given in that bound box, a button's reach
and a right-to-left text's start measured from it. At rest, the texts let go, the browser lays
them out again. Over the detail, and with less motion, nothing is bound.

## Tabs

A tabbed view is a `<section>`: a strip of its tabs over one cell its pages
share. The strip scrolls across alone, never down - its line drawn inside it,
so no tab's underline reaches past it for a finger to drag it by. It wears
the color of the bars on its path (`barColors`), and no blur under a clear
one - the window bar's own look where nothing is said - so under the window's
bar it stands as one with it; its words, as the window bar's, are the color
the tree writes, else light on a dark band and dark on a light one
(`BandTextColor`). Each tab is a button with the role of a tab - its page's picture, where
it has one, beside its name - its own wherever the tab comes to stand, the
tabs gone taken out first, so a press begun on it, or the keyboard on it, is never another's;
the keyboard on a tab gone comes to the one shown - the selected one marked selected; the selected page shows and the others stand beside it covered, kept
as they stood, scrolled where the user left them. A covered page is laid out
unseen, everything in it hidden with it whatever its own rule shows - it takes
no touch, no keyboard and no assistive technology - so a
page sized by its own frame knows it before it shows, rather than standing a
frame at no width when it does. A view says where it stands only where the
browser lays it out, so nothing covered says it stands nowhere. Which tab shows is the host
layer's (`TabSelection`): the tree's word, until the user selects another -
and the user's selection is heard by the host layer (`tabSelected`), which tells the
pages and the state, and the bar follows the page the user now sees.

## A stack

A stack holds its pages one over another in one cell, the top one shown:
those beneath stay in the page, hidden, where the user left them - scrolled
as they were - and a page pushed arrives with a short rise, one popped back
to returns with a short fall - on a page as narrow as a phone's, where a
sheet comes from the bottom, the pushed page slides in from the trailing
edge and the one a pop goes back to from a little before the leading edge,
mirrored right to left (`--stateui-side`), while the page popped slides out
at the trailing edge over it, kept by the tree as it leaves
([a page popped](../../host/tree.md#a-page-popped)); on a wider page it goes
at once - as the host layer says the path changed
([a path that changes](../../host/pages.md#a-path-that-changes)). At the
end of a move every view the tree reads says where it stands: the rise moves the page on
the browser's own animation, which no observer of the page tells, so a frame
read during it stood 6 points low until something else moved. A covered page is
hidden over its own inline `display`, the stylesheet's rule being
`!important`: an element's own style wins over a rule otherwise. The way
back is the bar's: the host layer goes back (`HostRuntime.goBack`), and the
stack's path hears how many pages remain.

### A page leaving

Two pages of a stack are never read one through the other
([a page's ground](../../host/pages.md#a-pages-ground)). On a wide page the
one gone back to comes in alone: a page fading out over it as it fades in
draws the words of both together, whatever either stands on. On a phone's the
page sliding out is opaque. At rest a page saying no background paints none:
no page under it is drawn, and a translucent window's color and a sidebar's
material show through it. It wears the opaque ground of what it stands on
(`--stateui-ground`) from the moment it leaves (`data-leaving`): the window's
or the sheet's color over their surface, a sidebar's color over the detail -
the raised surface where that is a blur. A background of its own, or its
arrangement's, is painted on the page itself and wins over that rule.
