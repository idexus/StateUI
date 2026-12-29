# Pages on GTK

How the GTK host presents a window's pages as GNOME's own applications do:
each page under a header bar of its own, which slides with it.

## A bar with no room

A header bar asks for every group it holds, and a sidebar view's breakpoint
lets the window stand narrower than that: libadwaita gives the bar what it
asks and the window cuts it off, its own buttons first. So the bar stands its
groups by the host layer's rule ([a bar with no room](../../host/pages.md#a-bar-with-no-room)):
after the window's surface is laid out, and as the page's groups change, the
frame tries each standing `BarFit` offers on the bar itself - a title in the
middle needs the bar's natural width, a title between its least - and keeps
the first that fits its room. The room is the bar's width, but no further
than any widget around it reaches. The groups that leave stand behind the
bar's More, each apart, ahead of what is placed there anyway; the part over
a sidebar fits its own pane. A header bar stands a pixel past its toolbar on
each side by its own style, which is no crowding.

## A page and its header bar

A page GTK shows stands in a frame: an `AdwToolbarView` whose top bar is the
page's own `AdwHeaderBar`, over the page's view. A tabbed view stands in one
too. A page shown by itself is the window's content in such a frame, its
header bar the window's title bar; a page of a stack is one in its navigation
page; a sidebar view's pane is one where it is a page. A stack and a sidebar view
stand in none. Their pages carry their own. A popped page keeps its frame
and header bar until the slide finishes. GTK then releases the whole frame.

## The chrome

The chrome is composed by one function from what the window shows, after a
render whose patches changed what the chrome is made of - or a window's
standing changed - and written on the header bar of each page shown; a render
that touched no chrome only tells the display's facts, once the first window
is realized:

- whether its page goes back, on its bar and by the gesture (`can-pop`): the
  page on top as everything it shows lets it, and not while a stack in it has
  pages of its own to pop - libadwaita's back button of a stack at its root
  finds the stack around it;
- the page's title, at the start of its bar - after the way back and the
  sidebar's toggle, before the leading groups - in libadwaita's window title,
  leaving the middle empty. A header
  bar names its page - a sidebar's page that says no title, the
  application - and shows no application's mark;
- the groups of actions its page declares, composed by the host layer
  ([a page's actions](../../host/pages.md#a-pages-actions)): the
  leading groups at the bar's start, after the sidebar's toggle, the
  trailing ones at its end, each group a box of its own, apart from the
  next by twice the room between two buttons - a group its author declares
  joined, its buttons libadwaita's linked ones on one rounded ground, each
  lit alone under the pointer, and a lone item's own bare
  ([a bar's capsules](../../host/pages.md#a-bars-capsules)); a split button
  in a joined group libadwaita's `raised` one, as its linked box gives a
  button and a menu button their ground and corners and has no rule for a
  split button - whose corners the host's own class squares where it meets
  a neighbor, the half standing there, in each direction; a setting a
  `GtkToggleButton` pressed in while on - and the actions placed in overflow behind
  the bar's menu at its end, before the main menu, its tooltip - and its
  name to assistive technology - More, as the main menu's is its own. An action with a picture stands on the
  bar as an icon, the way a header bar's buttons stand, its title its
  tooltip and its name to assistive technology; one that shows its words
  stands with its picture before them, as libadwaita's button content
  does; one whose picture the application does not hold shows its title,
  and the overflow's menu shows titles. So the bar's own buttons never read
  as one more choice of a tabbed view's switcher beside them. An action
  that destroys something is libadwaita's `destructive-action` button on
  the bar; in the overflow's flat menu that class writes its words in the
  white meant for its red fill, so its words there take the theme's
  `@destructive_color`, as libadwaita writes a destructive answer of an
  alert;
- the way back, the bar's own back button, which libadwaita shows while the
  page has one below it and the page does not refuse it;
- no bar at all, for a page that hides its navigation bar;
- a sidebar view's sidebar toggle, at the start of the bar of the page the user
  sees in its detail, pressed in while the sidebar shows - where the sidebar view
  offers it (`offersSidebarToggle`);
- for a tabbed view, its switcher beneath the bar, under the selected tab's
  page's chrome;
- the bar's look ([the bar's look](#the-bars-look)).

The page the user sees names the window, for the desktop's switcher and dock;
a page with no title, or an empty one, leaves the window's own.

A bar's button holding a menu is the button a button's menu makes - GTK's
menu button, libadwaita's split button, or held - and behind the overflow a
flat menu button opening what it offers there.

What is chosen behind the overflow closes it first, on the header bar and at
the foot: a button by its click, an entry of the menu such a button opens as
the entry is activated. The menu closed with nothing chosen leaves the
overflow open.

## The bar's search

A page's search on its bar (`ToolbarSearchField`) stands as GNOME's
applications stand one: a toggle with the magnifier after the bar's trailing
actions, named Search, reveals a `GtkSearchBar` beneath the header bar holding
the search field - the same `GtkSearchEntry` a `SearchField` is in content,
connected to the bar so its keys reach it. The toggle is pressed in while the
search bar shows (`active` and `search-mode-enabled` bound both ways), and
takes input while the field does (`sensitive` bound from the field), so the
element's word is written once, on the field. The return key's word is left
out: GTK gives an entry none. A search that always collapses stands as every
one does here. The entry and its Close button share a centered horizontal box
with six points between them. The search bar connects directly to the entry
so its keys work with the box as the bar's child. Restoring words reveals the bar and leaves focus with its
previous owner. A capture gesture on the window observes outside presses
while the entry has focus. It ignores the entry and the header toggle,
which controls search mode itself.

## A search on an action bar

At a page's foot and in a toolbar in content a search lays the action bar out as
one row, its middle widget (`GTKBarSearch`): the groups at the start, the free
room, the groups written before the search, its magnifier, its entry, the groups
after it and More. The free room and the magnifier show while the search stands
folded, the entry and its Close button while it is opened across the bar, so nothing changes
its parent as the search folds
([a search with no room](../../host/pages.md#a-search-with-no-room)). The room the
others leave is measured beside the part it shows: GTK moves the keyboard on from a
widget hidden, to whatever Tab reaches next, on the frame after - though the widget
was shown again at once. Escape
ends an opened search as it ends GNOME's search bar: its words go. With no
search the bar keeps its two boxes at either end.

## The bar at the foot

A page's actions for the bar at its foot (`.toolbar(.bottom)`) stand on
GNOME's action bar (`GtkActionBar`), a bottom bar of the page's toolbar view,
made with the first actions and shown only while it holds any.
Status labels in a sidebar's bottom bar use libadwaita's `caption` text size.
The leading and trailing groups each keep eight extra points at the outer edge.
The labels and the bar's More button share a vertical `GtkSizeGroup`.
This keeps a status bar as tall as an adjacent action bar even while
More is off the bar, using the current theme's button height.
At normal contrast the scroller's top and bottom undershoots draw a
single device pixel of the foreground color at 10% opacity. A raised
border uses the same width and color. The toolbar view updates the width
when the scale changes and leaves high contrast to the system.
Its leading groups stand at its start and the rest at its end, as the header
bar's buttons but bare - no group linked on a ground there (`CapsulePlace` at
the foot), each button flat as the action bar stands it, lit under the
pointer - and a More menu button of those placed behind it ends it; the
bars' edges are the ones the page's rows make (`GTKPageBars.show`). Words on a bar
(`ToolbarLabel`), on either bar, are a label GNOME dims as a secondary one
(`dim-label`), its picture before it, ending short in an ellipsis where the
bar has less room than they ask - a label asks its natural width as its least
otherwise, which would widen the whole page past its window
(`GTKBarLabelTests`); behind a More they are a flat button
nobody can choose.

## A toolbar standing in content

A `Toolbar` is a view (`GTKToolbarView`) holding the bar a page's foot
stands - GNOME's action bar (`GTKBottomToolbar`) - in a box of its own: the
box takes the view's own background, and the action bar its ground over it.
It asks the width it is offered by the action bar's own height, what its
items ask where none is offered (`measure`, `ToolbarRoom`); holding nothing
it is hidden by the host layer's rule.

An action bar paints its band itself - the header bar's color, its words'
color and a line along its top (`actionbar > revealer > box`) - and
libadwaita clears all three for an action bar inside a toolbar view, where
a page's foot stands. A toolbar in content stands in no toolbar view, so
its class writes that same rule (`GTKStyleSheet.toolbar`): it stands on the
content's ground, and its items inherit the color around them.

Its look is the bars' class (`GTKStyleSheet.bar`) on the action bar: a
color or a gradient - a blur or glass by the paint standing in for it, as a
header bar takes it - and its items in the color written, else light on a
dark ground and dark on a light one. A gradient is painted over the place
the layout gave the view, again as that place changes size.

## The bar's look

A page's header bar is painted in the colors its path declares, the nearest
arrangement's (`barColors`) - a blur as its color, as GNOME blurs nothing
inside a window, a gradient as CSS draws one ([drawn by
CSS](../../types/brushes.md#drawn-by-css)) - and what stands on it - the
title, the way back, the toggles and the switcher's captions - in its
foreground, else light on a dark band and dark on a light one ([words on a
painted band](../../host/layout.md#words-on-a-painted-band)), as a class of
the host's style sheet ([a widget's own box](drawing.md#a-widgets-own-box)); a
bar no arrangement colors keeps the platform's. A gradient's class is written
for the header bar's size as it stands - again once it has one, where it was
painted before it was laid out - and not as the user resizes the window: each
new class loads the whole sheet again. A gradient across or down the bar is
the same at every size; one across a corner, or out from a point, keeps the
proportions the bar was painted at, which the register records (☑️).

## A navigation stack

A navigation stack is libadwaita's `AdwNavigationView`, each page in a
navigation page holding its frame. The path changes as the host layer says
([a path that changes](../../host/pages.md#a-path-that-changes)): pages
joining on top are pushed - those under the last at once, with libadwaita's
transitions off, the last arriving - pages taken from the top are popped to
where the path now ends, and any other change replaces the stack, each as
the program's move, whose `popped` is its echo. The user's back - the back button, the swipe, Alt+Left, the
mouse's back button - pops in GTK first, and the stack's `popped` then tells
the path how many pages remain; a path that does not follow is put back by
the next render. The host's own way back is
the window's (`ShownWindow.backNavigation`): a top page that refuses it - no
back button - offers none. A page is pushed named as the
tree names it, or after the application until it does: libadwaita asks every
page for a title. The view holds a reference of each navigation page it made
while the page stands in it, and lets go of one the moment it goes - popped,
replaced or taken back by the user - libadwaita keeping its own while it shows
the page going; held longer, the page and every widget in it live on.

## A page replaced with the focus in it

A page holding the window's focus as `adw_navigation_view_replace` takes it
away is never let go of, with every widget in it, once the focus came to it
from a page replaced away before it (GTK 4.22, libadwaita 1.9, shown in plain
C beside them): the focus stays on a widget no longer in the window until the
next frame moves it. A link that changes a stack's top page replaces it, so
every page a link left stayed. The view therefore takes the window's focus out
of the pages it replaces away before the replace, and once the new stack
stands gives it to the top page, as libadwaita's push and pop bring it there.

## A sidebar view

A sidebar view is libadwaita's `AdwOverlaySplitView`: the sidebar beside the
detail, and over it in a room narrower than 400sp, as GNOME's applications
collapse theirs - a breakpoint of an `AdwBreakpointBin` the split stands in,
which measures the split's own room and goes with it, where a window's would
gather one for every split the window ever showed. The bin takes no hold of
its breakpoint and keeps it past its own end, so the split holds it and takes
it off as it goes. Whether the sidebar shows is StateUI's
binding: the program's write shows or hides it, and GTK's own change - a click
beside a sidebar over the detail, a swipe - and the detail's toggle report
back into it. The split's first room wider than nothing decides, by the host
layer's rule ([a sidebar on the first room](../../host/pages.md#a-sidebar-on-the-first-room)):
wide enough for both panes - 400sp at the desktop's text scale - it opens
with the sidebar shown, said once GTK has laid the frame out.

A closed sidebar is out of reach: libadwaita slides it past the split's edge
and keeps it shown there, where Tab and a screen reader would still find
what it holds. While it is closed the sidebar takes no focus - GTK's
`can-focus` keeps the focus out of a widget and everything in it - and is
hidden from assistive technology; both come back as it shows, so its slide
stays libadwaita's own.

Beside the detail, libadwaita lays the detail out at every width its slide
passes through, and says neither how far it has come nor when it rests. As
`show-sidebar` turns, the texts of the detail's visible page are bound
([a sidebar sliding](../../host/motion.md#a-sidebar-sliding)): the page's
content laid out once in the room the detail rests in - the split's as it
stands, less the sidebar's column as it last stood (`DetailRoom`), else
libadwaita's own share of the room - and a tick on GTK's frames reads the
detail's width as the slide's progress until it stands at that room, when
the words are let go. Over the detail its room stays, and nothing is bound;
with animations off the first frame rests.

The sidebar stands on the sidebar view's material for its place ([a sidebar's
material](../../host/pages.md#a-sidebars-material)) - over the detail where
the split is collapsed, beside it otherwise - as a fill class of the host's
style sheet on the sidebar's widget, moved as the split's `collapsed` turns.
Beside the detail libadwaita's opaque sidebar pane gives way: with no
material it lets the window through shaded a breath (`alpha(@shade_color,
0.6)`, GNOME's own shade), and under a material it
is clear, so the material lies on the window; the class is the split's, over
its `.sidebar-pane` node. Over the detail the pane stays libadwaita's own,
the fill laid over it, so a clear window still leaves the sidebar opaque. GTK
blurs nothing inside a window, so a blur stands as its color.

## Tabs

A tabbed view is a `GtkStack` of its tabs, each named by its page's title,
in the tree's order - the stack adds a page last alone, so from the first tab
out of its place each is taken off and added again in turn - and its
bar of tabs (`GTKTabBarView`), libadwaita's toggle group with each tab's picture
beside its caption, stands in the middle of a bar of its own beneath the header bar of the frame the
tabbed view stands in, painted as the header bar is. The header bar keeps its room
for the title - the host layer's: tabs on a stack name it by their own
title, else by the page beneath - the selected tab's actions and the window's buttons,
and the tabs' bar scrolls them across where the page is narrower than they
are. A toggle with a custom picture and caption provides its own horizontal
margins. The theme sets the margins for a plain label.
The switcher's selection is the user's: the pages hear it, then the selection's
state, and the header bar follows the selected tab whether or not the
application renders again. Tabs in a tab stand their bar under the outer tabs'
one, in the same frame (`GTKPageChrome.tabRows`, the outermost first), and a
page hiding its header bar hides the header alone: the tabs are the way to the
other pages, and its foot is its own. Over a tab that holds a stack the stack's bar is the
one: the tabbed view's frame shows no
header bar - hidden at once with the tab's page, as it comes back at once
for another tab; libadwaita's reveal, which a page hiding its own bar keeps,
slid it and jumped the page by the bar's height - and the switcher - with a
sidebar view's sidebar toggle - stands
beneath the header bar of the stack's page the user sees, moving with it as
pages come and go. A widget stands in one place at a time: shown over
another tab meanwhile, the switcher is taken back by the frame of the
stack's page, which held it before - each frame asks where it stands, not
only whether it was handed the same.

GTK's own `GtkStackSwitcher` draws a page's icon in place of its caption, never
beside it, and libadwaita's switcher takes an icon of the theme alone, no picture
of the application's: the toggle group takes either beside the words. The bar
shows what the stack shows - written as the program's after the user's choice
too, so the two never part.

## Menus

A menu is GTK's model of one: the host layer's walk of its entries
([menus](../../host/pages.md#the-menus-of-a-path)) as a `GMenu` - the
entries between two separators a section, a submenu a link - each item an
action of a group the menu hands the widget it stands on, which GTK runs only
while it is enabled; a submenu out of reach is one whose tracking action is
not. GNOME's menus show words alone: no picture beside them, no entry marked
as destroying something. GTK finds an item's action by its group's name on
the widget, so each place a menu stands names its own - a button's menu, a
context menu, the main menu: two under one name on one widget, a button's
and its context menu, would run each other's items.

GTK finds an action by its name as an item is chosen, in the group standing on the
widget then, which a menu written anew replaces. So each entry's action, a picker's
group's and a submenu's is named by its element (`GTKMenu.name`), never by its place:
an entry come before it must not take a choice made on the menu as it was.

A view's context menu is a `GtkPopoverMenu` on the view's widget, opened where
the user clicks with the secondary button or holds a finger, at that point; a
panel presents it as it lays out. While the view holds the keyboard, Shift+F10
and the Menu key open it over the view's middle - a shortcut controller on the
widget. A view that takes no keyboard (a text) is reached by the pointer alone.
A menu of no entries is none.

A desktop of header bars has no menu bar: the menus a page's path declares
stand in the main menu at the very end of its header bar, after the
overflow's menu whichever changed last - GNOME's
`open-menu-symbolic` button - each a submenu holding its entries, joined by
the host layer's rule. A page that declares none shows no main menu.

A picker's group is one action with a state of the type `s`, each row a
`GMenu` item targeting the version of the options it shows and its place
(`version:index`); GTK draws the row whose target is the action's state as
chosen and leaves the state to the action's handler, so the mark stands where
the tree says.

## The Edit menu

GNOME keeps no Edit menu of its own, so a menu joining `StandardMenu.edit`
holds the host layer's entries (`ChromeMenus.editing`), Redo's keys GNOME's
Ctrl+Shift+Z. Each is the text widget's own action - `text.undo`,
`text.redo`, `clipboard.cut`, `clipboard.copy`, `clipboard.paste`,
`selection.delete`, `selection.select-all` - which a `GtkText` and a
`GtkTextView` both answer (`GTKEditCommands`). The main menu's popover takes the
focus as it opens, so the window keeps the widget the user last typed into
(`notify::focus-widget`, under a weak pointer GTK clears as the widget goes)
and hands the focus back to it before the action runs.

## Sheets

A page a view presents is a sheet: libadwaita's `AdwDialog`
over the window, each over those before it, the last on top - a page or a
tabbed view in a frame with no header bar, as a sheet has none of its own,
holding the bar at the page's foot and the tabs' switcher, or an arrangement whose
pages carry theirs, a stack's header bar holding the dialog's close button,
hidden where its page says it offers none (`show-end-title-buttons`). A sheet asks the dialog for its page's size ([a
sheet's size](../../host/pages.md#a-sheets-size)) - at least 320 by 180, 560
by 480 for a page asking none, at most the window less 24 pixels a side, the
size the window asks for while it is not laid out yet, asked again as the
window is laid out at a size of its own (a window on X11 with no compositor
stands smaller than it asked) - which libadwaita fits to the window, rising
from its bottom where the window is narrow. The sheet
stands on its window's background ([a page's
ground](../../host/pages.md#a-pages-ground)): a class of the host's style
sheet on the dialog lays it over the surface libadwaita paints its `sheet`
node in, a blur as its color; libadwaita's own where the window says none.
The window grounds its sheets and its sidebar views again as its background
changes. The user's close - Escape, the close button - takes the top sheet
away through the host layer's way back, false written onto its state;
a sheet the program takes away closes and tells nothing. A sheet starts a path
of its own ([the visible path](../../host/pages.md#the-visible-path)): it
wears no bar of what stands around it, and names the dialog by its page's
title.

A window asked to close while a dialog stands over it - a sheet, a question -
closes the dialog first, as libadwaita closes it, and stays: the user's close
answers the question "no" or takes the sheet away, and the next closes the
window. A window the tree closes goes at once, its dialogs with it.

## A popover

A view's popover is a `GtkPopover` holding the popover's panel, a child of
the anchor's widget, popped up on it - its arrow and its closing on a click
beside it or Escape GTK's own. The host keeps whether it wants it shown:
`closed` while it does is the user's. As the element leaves, the popover
lets go of the panel and comes off the anchor's widget - the anchor leaves
first, but its widget stands until its view goes.

It pops up on idle, after the frame lays its view out: popped up by a view
mapped but not yet laid out, it would never show. A view that goes lets go
of the popovers standing by it - one whose view a flipped branch made anew -
as GTK keeps no parent it lost; the host layer hears their closing as
nobody's, and the popover comes up again by the new view after the render.
An anchor's widget not mapped - hidden, or in a window not yet shown - is
waited on through its `map` signal, and the popover holds that widget while
it waits: the old view's widget can go before the popover moves to the new
view, and ending the wait disconnects the handler on a widget still alive.

## The window's overlays

What a window lays over its pages - the overlays the pages on its visible
path declare, then the inspector docked in it - are overlays of the
`GtkOverlay` the window's content stands in, the first lowest: over the
whole window, header bars included, which the inspector's own layout leaves
free where it docks at a side. A sheet's `AdwDialog` stands over the
window's content, so its overlays stand under every sheet. What a sheet's
own page declares stands in a `GtkOverlay` of the sheet's, the dialog's
child, over its page. Each holds a layout that lets input through, so a
click beside what it holds goes on to the page under it
([listening](input.md#listening)). The window and the sheet take the
overlays out and lay them again when the list they are told changes; a
sheet closing lets go of its page and its overlays.

## A page's phases

A page hears its phases as the host layer tells them ([a page's
phases](../../host/pages.md#a-pages-phases)); GTK supplies the tab the user
selected and whether the sidebar shows, which the layer reads to know what an
arrangement shows.
