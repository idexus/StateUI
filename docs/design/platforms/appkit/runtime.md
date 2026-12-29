# The AppKit runtime

What the AppKit runtime holds, and what it reads of the Mac it runs on and
tells the core, beside what [the host layer](../../host/runtime.md) shares with
every runtime.

## The AppKit runtime

`AppKitRuntime` holds the host layer's runtime (`HostRuntime`) and adds what
is AppKit's: the windows, native window restoration, the page menus in the
application's menu bar, the pictures, the turn after every pass of the main run loop. It presents what a turn rendered as the runtime's
`RuntimeToolkit`: the windows kept in step with the tree, a window element
new to it taking the window the system restored for it where one waits - and
it performs the acts the application calls. A window's or a scene's phase,
and what the user settled on a native control after the phases it moved, wait
in the host layer's queue of handlers - a phase through
`HandlerDispatch.enqueuePhase` - and are rendered in their turn.

## The window

Each window element the tree holds is shown in an `NSWindow` of its own, kept
by a window controller in the tree's order (`WindowRoster`); a window the
tree no longer holds closes, the last first, telling nothing. What a window
shows comes from the host layer (`ShownWindow`): its arrangement of
pages is the window's content under one unified toolbar ([the window's
chrome](../../host/pages.md#the-windows-chrome)), the pages its views
present are sheets, and the page the user sees and the window made are told
before the window first comes to the front. The content view runs under the
toolbar (a full-size content view), so the toolbar is the top of the page's
safe area ([the safe area](../../host/layout.md#the-safe-area)): the page's
content stands clear of it, or under its glass where it says so, and a
scroller let under keeps the toolbar's depth as its content inset, its offset
counted from its first row clear. A sheet's window lays its page alike. A new window with no place asked
stands centered, each after the first a step down and to the right.

The window's title is the visible page's, else the window's own - an empty
title saying none ([the window's chrome](../../host/pages.md#the-windows-chrome)) -
else the application's name. A Mac window names no application
of itself: what a sidebar view's sidebar page says - its title and its picture
([a page's title area](../../host/pages.md#a-pages-title-area)), and nothing
where it says none - stands as text at the trailing edge of the title bar, a
title bar accessory rather than a toolbar control's glass.

## A window's frame

A window stands where the host layer says its element asks ([a window's
frame](../../host/tree.md#a-windows-frame)), each request alone. A size is the
content area the title bar and toolbar leave, the window keeping its top
edge; a place is counted from the top left of the screen's work area. A size
or a place that would stand an edge outside 32-bit whole points is not asked
for: AppKit raises over such a frame, which ends the application, and the
window stands as it was (`GeometryArithmetic.pixels`). The
bounds are the content area's too, the chrome's height added, as AppKit
bounds the whole content view, and are applied again on every presentation,
since the chrome grows with a row of tabs; what the tree leaves unsaid is the
window's own. The traits ([a window's traits](../../host/tree.md#a-windows-traits))
are the zoom and minimize buttons, a window the desktop shows through, and
the floating level (`.floating`), which keeps the window above the
application's other windows. The host layer gives it while the application
is in front: another application brought forward - by a click on its window
too - leaves the window at the normal level beneath that one. Every window
stands in the Windows menu.

A window with a maximum takes no full screen: AppKit would stand it at its
maximum in the middle of the screen, the toolbar alone across the top in the
system's color. Its zoom button grows it to the maximum instead, the way a
bounded window maximizes on every desktop; with the maximum cleared, the
window's own full-screen behavior is back.

## The application's phase

What AppKit tells a window's delegate - the keyboard coming and going,
minimizing and coming back - and the application's being hidden settle into
the phases of the application, its scenes and its windows by the host
layer's rule ([the application's
phase](../../host/runtime.md#the-applications-phase)): each tells whether the
window stands minimized and whether it is the main window - the one the user
works in. A sheet, an alert or a file panel over it takes the keyboard and
never the main window, so it deactivates nothing; another application in front
takes the main window from every window, which is all AppKit tells of it. A window its scene hides is ordered out, and ordered in
again without the keyboard. A window the user closes is heard by it and its
scene; the application ending tells every window. *File ▸ New Window*, and the
Dock with no window open, open one more window of the group with no name.

## A window asked before it closes

`windowShouldClose(_:)` is AppKit's question before a window its user closes
goes - the close button, ⌘W, *File ▸ Close*. The controller hands it to the
host layer's rule ([a window asked before it closes](../../host/runtime.md#a-window-asked-before-it-closes)):
the window closes where nothing in it is asked, and stays where a page of it
is asked first. The tree's own close (`closeFromTree`) calls `close()`, which
AppKit does not ask about, and the hook lets a window the tree is closing go
in any case. Quitting the application asks no window.

## Restored windows

The system restores a Mac's windows itself: each window encodes its record's
text (`KeptWindow`) as its restorable state, and the system hands it back
to the restoration class before the application finishes launching, which
gives it to the runtime (`AppKitRestorationBroker`). What happens to it then
is the host layer's, the same on every host whose platform restores windows
([restored windows](../../host/runtime.md#restored-windows)); AppKit makes
the window it comes in, and hands the system none for a window refused, which
then restores nothing. Where the system restored none by the time the
application finished launching, the host connects a new one: the window launch
opens.
The system keeps a restored window's frame too, so
a window keeps nothing in the application's preferences: a frame autosave
name, one a window, would leave a key there for every window ever opened,
and every move would write the growing file again.

## The menu bar

Every application stands with the menu bar a Mac application has: its own
menu with Quit, File with a new window, Edit and Window. Edit holds the text
commands - undo, redo, cut, copy, paste, delete, select all - each sent down
the responder chain, where the field holding the keyboard answers it: AppKit
routes ⌘C, ⌘V and ⌘Z through the menu bar's key equivalents, so a field in an
application with no Edit menu copies and pastes nothing. File, Edit and
Window carry their `StandardMenu` identity as their item's identifier. Their
titles and entries are the library's own words in the system's language
(`CoreLink.menuWords`, Edit's `editWords`), as AppKit translates no title
set in code: the host tells the core the user's locale before it builds the
bar, and a page's menus join by identity, never by title.

The menus the key window's visible page composes (`chromeMenus`) join the bar
as it shows and leave it as it goes: one whose identity is a standard menu
the bar holds joins it as a section after its entries, parted by a line; a
standard one the bar holds none of stands where the platform puts it - View
after Edit, Help last - and any other before Window. Each entry is a copy of
the page's item in a menu that enables its items by asking, so the element
it tells answers whether it can be chosen (`validateMenuItem`), as the tree
says. A copy carries all its item does: a picker's row - an item of its own
for each option, its `state` on where selected - carries the option it shows
(`representedObject`), which its choosing hands the picker.

## The bars' band

The bars' material paints the band the title bar and the toolbar cover - a
color or a gradient over the window's whole width, a blur as its color, under
the toolbar's own glass - and the toolbar's items keep the system's look; the
band stands hidden where the bars say nothing. Over a sidebar view the detail's
pane paints its part of the same band, its gradient laid across the window's
width, so the band under a floating sidebar's glass and the detail's run on
into one another.

## Full screen

In full screen AppKit moves the toolbar into a window of its own across the
screen's top, which the system draws on its full-screen ground. The bars'
band, the window's material and tint, and an opaque window background stay in
the window below it, so a bar painted in a window stands in the system's gray
there (measured on macOS 26: 30,30,30 in the dark theme). No public AppKit API
colors that bar while it stands: a `.top` title-bar accessory paints it but
covers the toolbar's items, a `.bottom` one adds a row below it, and
`.autoHideToolbar` hides the bar - so the host keeps the system's full-screen
bar, items and all.

## The toolbar

A window's toolbar holds the chrome its arrangement composes - over a split
view the system's sidebar button where the sidebar view offers it, the
sidebar's part's groups - its start's, then past a flexible space its end's
and their own More - then the sidebar's tracking separator either way, so the
detail's items start past the sidebar. AppKit hides what the sidebar's part
has no room for and offers no overflow there, so the part fits itself by the
host layer's rule (`BarFit`): the first groups in reading order stay, the
others stand behind its More, and it fits again as the sidebar takes another
width - a setting's item prominent while on, its state held by the menu item
AppKit shows for it as words alone or in the overflow
(`menuFormRepresentation`) - each group of
actions a run of items with a space between it and the next, and the
overflow's button apart after the last, so each keeps a background of its
own, the leading groups before the flexible space and the trailing ones
after it. macOS shares a background only among items with a picture: an
item of words alone stands in one of its own. An item showing its words alone
(`showsActionPicture`) takes no image on the bar - its title stands in its
bordered button - and keeps its picture as an entry of the overflow's menu;
words beside a picture are the whole toolbar's display mode, the user's.
AppKit presents `ToolbarSearchField` in `NSSearchToolbarItem.searchField` at
the end of the toolbar. This keeps the field visible as actions overflow.
Adopting the field enables it, so the host restores the element's enabled
state after adoption. The search item folds as the toolbar narrows and by no
word of its application, so a search that always collapses is a magnifier among
the bar's actions, which the search item replaces as it is pressed
(`AppKitWindowToolbar.searchFold`) until its field lets the keyboard go empty.

Each bar has a name of its own (`NSToolbar.identifier`). AppKit takes toolbars
of one name for one toolbar shown in several windows and repeats an item put
in or taken out of one on all the others. A sheet made again for the same page,
as one beneath it closes, would share the name of the bar leaving with the old
sheet, and AppKit raises an exception over an item that bar no longer has.

## A search on a strip

On the strip at a page's foot and in a toolbar in content the search has a part
in its run (`AppKitBarSearch`): the room its field stands in, flexible as the
strip's room is, or the magnifier it folds into
([a search with no room](../../host/pages.md#a-search-with-no-room)). The
field itself is the strip's own subview, laid over its part - or across the
strip while opened - so it stays one view in one place of the tree whichever
way it stands: moved between superviews it would lose the keyboard. A
regular search field takes at least 28 points, with six points clear above
and below. Its translucent capsule lets the bar's background show through.

An expanded magnifier keeps one Close button visible even with an empty
query. The button clears the search and gives up focus, restoring the
magnifier and actions. Deleting the last letter keeps the editor open:
AppKit sends the field's action as the last letter goes, before the field
hears the change, and an action sent inside the editor's change is typing.
The field's own cancel button and Escape send it outside one and close the
search.
The inline field retains its native clear button when it fits.

A toolbar's button holding a menu is AppKit's menu item: a `Menu`'s click
opens the menu, an indicator saying so as the tree says; a button with its
action AppKit splits, its indicator opening the menu; held, with no
indicator, the menu opens as it is held. Each item keeps one menu, and an
entry is taken out of the menu it stood in before it is added - AppKit refuses
an item standing in two menus.

## The bar at the foot

A page's actions for the bar at its foot (`.toolbar(.bottom)`) stand in a
strip of AppKit's accessory bar controls, 28 points tall or tall enough
for its search field and margins, at the foot of the
page's room - a window, a sheet, a sidebar view's pane (`AppKitFootBar`): over
the page in its safe area, on the page while nothing passes under it and on its
edge while rows do. A sidebar footer with only status labels stands 36
points tall and leaves 16 points at each end, clear of the pane's rounded
corners. When both panes have bars, both take the taller
bar's preferred height. An empty pane reserves no bar space.
The strip's leading groups stand at its start and the
rest at its end, each group's controls close together and the groups apart.
Every control there is an `NSButton` of the accessory bar's bezel, small and
bare at rest - its ground drawn only under the pointer
(`showsBorderOnlyWhileMouseInside`), a setting's while it is on - as a
desktop's thin bar stands its buttons: a setting a push-on push-off button; a
button whose click opens its menu one popping it under itself
(`AppKitBarMenuButton`) - by the keyboard's press too - a chevron after its
words where it says so (a picture standing alone takes none); a split
one a button whose click is its own and beside it a chevron button opening
the menu (`AppKitBarSplit`), since AppKit's combo button has no form bare at
rest and a pull-down's arrow shows only under the pointer; and one whose menu
opens on a long press a button with no arrow, its click its own and its menu
opened by a press longer than half a second, the same long press a button
among views follows (`AppKitMenuPress`) - each menu opened too by assistive
technology asking for it; behind the overflow a More button pops a menu of
the rest, an action holding a menu a submenu of the entries it shows there,
as on the window's toolbar (`AppKitToolbarMenu.overflowSubmenu`). An item of
the toolbar's overflow holds its action's identifier: a menu open while the
bar changes runs what it shows, or nothing where that action has gone. Words
(`ToolbarLabel`) are a small label in the secondary color of words, its
picture before it as a glyph - the same view a word item on the window's
toolbar holds, its picture no element of its own to assistive technology.
The strip lays its two ends out itself, so the leading groups take only the
room the trailing leave: words longer than it end short in an ellipsis, the
last words first, their whole words still said, while the actions keep their
size (`AppKitBarLabelTests`). The strip is made again only where an action
draws otherwise, and follows the page's actions whenever the window's chrome
is composed.

## An arrangement's insets

A Mac window holds the bars of every arrangement it shows in its one toolbar,
so an arrangement's own insets stand under it, in the room showing the pages
(`AppKitArrangementInsets`): the window's content, a sheet's, a sidebar view's
pane. The outermost arrangement's stand outermost, and a sidebar view's own
around both its panes, in the window. They are views of the room and not of any
page's, so a page pushed or a tab chosen takes none of them out of the window,
and a field in one keeps the keyboard. A room is asked to lay out again as one
of them asks another size, as for its bar at the foot.

## A toolbar standing in content

A `Toolbar` is the strip a page's foot stands (`AppKitBottomToolbar`), as a
view its layout measures: it asks the width it is offered by the strip's own
height, its controls' width where none is offered (`fittingContentSize`,
`ToolbarRoom`). It shows its groups as its children are arranged
(`AppKitElement.arrangeChildren`), each control made by what makes the
foot's; holding nothing it is hidden by the host layer's rule.

The strip paints a color or gradient behind its tools (`wear(ground:)`).
For blur or glass on the strip itself it uses the material's fallback color.
`barItemLook` controls the background of each group, including More.
Automatic and plain keep the accessory buttons bare. Glass uses one
`NSGlassEffectView` per group and rounded uses a filled `NSBox`.
The backgrounds follow the stacks' actual positions, leaving controls,
focus and menu targets intact. Spacers and open search fields stay clear.
The controls keep their native colors and spacing. `barForegroundColor` is
not realized on it, since it holds no title and its controls keep the
system's color. A reader meets its controls, each stepping as its kind
does; the strip takes no steps of its own.

## A popover

A view's popover is AppKit's `NSPopover` by its anchor's view, as large as
its page fits - within the screen the anchor stands on: AppKit raises over a
popover window past its 32-bit points, which ends the application, and a
popover larger than the screen shows no more of itself.

## Sheets

A page a view presents is a sheet on the window - over the top of its sheets
- in an `NSWindow` of its own, which shows no bar of its own. A stack in it
brings its bar as the window's toolbar shows a stack's, on the band its bar's
look paints - the sheet's content runs under its toolbar, and the size a
page asks is the room under it: the sheet's toolbar
holds the way back, the page's actions and, unless the page says not, the
button closing the sheet at the trailing edge, AppKit's `xmark` symbol saying
the library's word for close; it writes false onto the sheet's state, as the
user's Escape does ([sheets](../../host/pages.md#sheets)). The close button
stands last: AppKit's own overflow chevron would stand after it, so a sheet's
bar fits itself as the Web's does ([a bar with no
room](../../host/pages.md#a-bar-with-no-room)) - its groups in reading order
while every item stays in sight, the rest behind its More - tried on every
composition and as the sheet resizes. The way back and the close button stand
at the toolbar's high visibility priority, the last to go where even no group
fits. A sheet whose arrangement brings no bar has no toolbar at all. A sheet's content
shows its arrangement by the window's own road (`AppKitWindowContentView.show`):
a sidebar view spans it, each pane standing its own column's insets and foot bar. A sheet stands as large as
its page asks ([a sheet's size](../../host/pages.md#a-sheets-size)): at least
320 x 180, 560 x 480 for a page asking none, at most the window it hangs from
less 24 points a side; the user resizing it keeps that size until the page
asks another. A sheet stands on its window's background ([a page's
ground](../../host/pages.md#a-pages-ground)): a blur as the window's own
material view in its tint, a color laid over the window background AppKit
gives a sheet, so a clear window still leaves the sheet opaque; AppKit's own
where the window says none. The window grounds its sheets again as its
background changes.

## Acts

The acts every host performs (`HostActs`) are AppKit's own calls: the time
of day and the zone from the system's calendar, a zone's distance from UTC
on the day asked - a zone the system does not know fails the act - a word to
the screen reader as an announcement over whatever it was saying, and the
focus through the window's first responder. An act of the application's own
is its registered performer's (`RegisteredActs`), handed the view an act on a control
names; a performer may await.

## A link opened

The application's delegate hears the links the system asks it to open
(`application(_:open:)`), at a start and while it runs. With no window open
once it has started - every window closed, the application kept - the main
window opens first, as the Dock's reopen opens it, and the link reaches it.

## The clipboard

The clipboard is the general pasteboard: words are written in place of what
it held and read back as its string, at once. A conformance run writes to a
pasteboard of the driver's own name, so it never writes over the user's.

## Sharing

What the user shares is offered in AppKit's sharing picker, shown from the
middle of the window's content: the words and the address as the picker's items.
The service confirms completion. No choice or a user cancellation gives
`.cancelled`. Other service errors fail the act.

## Questions for the user

A question is AppKit's own alert, a sheet on the window that asked - over the
top of its sheets - or the window the user is looking at where the act names
none, one at a time (`QuestionQueue`): a confirmation's and a prompt's accepting
button first, a choice's actions, its dangerous one marked, then its cancel.
A choice answers the place of the action pressed, nothing for its cancel; a
prompt its field's words, which hold no more than their bound as the user
types - in characters as the user sees them, by the host layer's rule
(`InputWordsArithmetic.held`), as a text field's do. A host that shows no window holds the
alert unshown, answered as a press answers it. AppKit tells an alert's answer
while its sheet still stands on the window, and takes it off after: the host
takes it off first, as a file dialog's panel, so the next question - shown in
answer to this one - hangs on the window and not on a sheet about to go.

## Files

A file dialog is AppKit's own panel, a sheet on the window that asked, waiting
its turn among the questions
([files](../../host/runtime.md#files)). An open panel enables the files of
every kind's extensions and chooses several only where asked; a save panel
offers each kind once, by its first extension, under its caption in the
panel's menu of kinds where there are two or more, and suggests the act's
name - an empty name leaves the panel's name field empty. A save's contents
are written beside the UI thread where the user said, in place, as a sandbox
lets an application write the file the user chose and not a neighbor swapped
in; the file is answered once they stand written, or the act fails with the
system's reason. A chosen file's address is its path; the sandbox keeps it
the application's while it runs. A file is read beside the UI thread too.

A file or an address is launched through `NSWorkspace`, which answers
whether an application took it; an address with no scheme is taken by none.
A host that shows no window holds the panel unshown, answered as the user's
choice answers it, and a test holds launches back, recording them.

## The environment

The device, the main display, the application and the system's appearance are
told as the runtime starts. The user's locale, the battery and the network are
told as the application starts and again whenever one changes, for as long as
it runs, each change through the runtime's one step for it: the system's
appearance when it turns, the locale when the user or the time zone changes it, the battery when
macOS reports its power source or Low Power Mode turns, the network when its
path moves. The locale's language decides the root's layout direction. It is
the locale macOS resolves for the application - its bundle's localization
nearest the user's languages - so an application localized in no language
written right to left lays out left to right, as AppKit's own controls do. A Mac
with no battery reports none - full, on mains - and Low Power Mode as the
battery saver. The network is reachable when its path is satisfied, local when
interfaces stand but no route leads out; each interface available to the path -
Wi-Fi, wired, cellular - is a connection profile.
The accessibility settings are the workspace's - Reduce Motion, Increase
Contrast and VoiceOver - told again as the display's options or VoiceOver
change; a Mac keeps no scale of the system's words, so its scale is 1.
