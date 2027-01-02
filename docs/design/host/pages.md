# Pages on every host

How the host layer reads an application's pages the same way on every host:
what an arrangement shows, the phases its pages hear, a tabbed view's selection,
a sidebar's first room, the way back, what stands in a slot, and the one
chrome a window composes. A host turns each into its toolkit's calls and
supplies two facts only it knows: the tab the user selected, and whether a split
view shows its sidebar on screen (`NativeElement.selectedTabIndex`, `showsSidebar`).

## The page path

An arrangement shows one page at a time on its path: a stack its top page, a
tabbed view its selected tab, a sidebar view its detail - and, while it shows,
its sidebar beside it (`MountedElement.shownChildren`). The visible page is
found down that path, and so are the stack and the tabbed view around it.
Whatever asks whether an element stands where the user meets it asks each
arrangement around it whether it shows the branch holding it (`shows`): a
shortcut, the next field, a key and a page's bars alike, so a hidden
sidebar takes no shortcut and a sidebar view gives both its pages their bars, a
stack in its detail its top page's alone. The
tab shown is the one the user selected, else the one the tree says, kept within
the tabs; the sidebar shows as it stands on screen, else as the tree says.

A tabbed view's tabs stand in its window's row where it is the first tabbed
view down the window's stacks and sidebar view details - the page the window
shows under its sheets (`tabsStandInWindow`): one in a
sidebar, in a tab of another, in a sheet or inside content keeps a row of its
own. It is read from where the tabbed view stands, each time, so a view moved
elsewhere keeps no word it once had. A sidebar view's sidebar and a modal
stack's root are their first children as the patch writes them, so the answer
is already right while the tree that holds the tabbed view is still being
made.

## A page's phases

A page tree shown hears it in its turn (`setPagePresented`): a page is
appearing, and navigated to where it came by a move; hidden, it is
disappearing, then navigated from where a move left it. An arrangement hands
it on to what it shows: a stack to its top
page, as a move where its window came; a tabbed view to its tab and a split
view to its detail and its shown sidebar, as appearances. Each phase is
rendered before the next is heard. A page disappearing first takes the pointer
off every view of it the pointer stood over (`pointerIsOver`, `pointerExited`):
a toolkit tells no exit to a view gone from under the pointer, and a state
following the pointer - a row's highlight - would stay as the page comes back.

When what an arrangement shows changes - a push or a pop, another tab, the
sidebar shown or hidden - what stopped showing leaves first, then what started
showing arrives (`reconcilePresentation`); on a stack it is a move. The tree
does this itself after each patch of an arrangement shown, and the host layer
after the user's own changes (`HostRuntime.tabSelected`, `sidebarShown`),
before the state the change carries hears it. Such a change is an entry from
the toolkit: it ends in a turn wherever the phases it queued wait, so a tab view
with no selection bound tells its pages at once, on every host.

A window's page - its top sheet, else its arrangement - hears it is shown as
the window presents it, and the one before it that it is not: a move where a
sheet came or went, the window's coming otherwise (`ShownWindow`).
The window then hears that it was made, before the host shows it.

## A page that leaves the tree

A page shown that leaves the tree - its window closed, by the user or by the
tree, its stack's path cut by the tree - hears that it disappears, then that
it is destroyed, the same on every host: appearing and disappearing go in
pairs. The core does it as the element leaves (`Differ.forget`), since only
it still holds the page's handlers then: by the time a host meets the patch
that takes the page away, nothing of it answers. The core knows a page
stands shown by the phases the host told it (`Differ.heard`); a page that
listens for its disappearing alone hears its appearing too, unseen, so the
host tells it. Each appearing handler names its paired disappearing
handler. The pair belongs to one mounted page even when two stacks use
the same local root identity. Removing a registration forgets its phase.

## Tabs

A tabbed view's selection (`TabSelection`) is none until the tree or the user
makes one. A tab the tree asks for anew is selected, so the application can
move the user; the same tab asked for again changes nothing, so the user's
own selection is not argued with. The user's selection stands where it is
another tab that exists, and says which tab showed before it. The tab shown
among the tabs there are is one answer for the view and its row alike: the
selected one while it is there, else the last there is (`shown(among:)`).

What a tab shows is `ShownChoice` ([one bar of tabs](#one-bar-of-tabs)).

The tree asks among its tabs by their elements, so a tab the user sees stays
shown as the tabs move: before the tree's request is taken, the tab shown -
chosen, or the first while none is - is selected at its new place where its
element still stands (`follow`). The order is the type's: one call takes the
tabs and the request, so no host follows a move after the tree's request has
already moved the selection. Where the tab shown went, the one shown in its
place is selected at once, so a tab come later opens for nobody. Tabs all taken
away and brought back open at the place they were left at. A tab the tree asks for
anew is shown however the tabs moved.

Where the tree's selection names a tab that went - the tree says -1 - while
tabs stand, the host shows one of them by that rule and tells the tree which
(`ask`, `tabShownInstead`), so the selection follows what the user sees: the
same place's other tab, else the last. It tells once, however often the tree
names none again - a selection that cannot take the tab (a converted state
with no way back) keeps its own, and nothing asks again - and anew only after
the tree named a tab. Among no tabs it tells nothing. The tell waits for the
turn that showed the tab to end (`HostRuntime.tabShownInstead`): raised while
a patch is applied it would be the program's write and go unheard. The tree
takes it as the platform's (`WriteOrigin.measurement`), which no observer of
the user's selection hears.

## One bar of tabs

A tabbed view's tab and a picker's option are one thing to show: words, a
picture, and whether the words are in sight. `ShownChoice` is that one answer,
made by the rule a button and a bar's item take
([words beside a picture](#words-beside-a-picture)); `shownTabs` makes it of a
tabbed view's pages and `PickerOptions.offered` of a picker's options. Words out
of sight still name the choice (`words`), and a picture the host finds no file
for gives way to them (`words(beside:)`), so no choice stands blank.

So each host has one bar of tabs, which the tabbed view and the picker of the
kind `.tabBar` both show - UIKit's tab bar item, AppKit's segmented control
dressed as tabs, Android's `StateUITabs`, WinUI's `SelectorBar`, libadwaita's
toggle group, the Web's tab. The tabbed view's stands along its edge; the
picker's stands by itself over what the page holds, so where the platform
draws the bar no ground of its own the host gives it the platform's ground of what
floats.

## A sidebar on the first room

A sidebar view's one adaptation (`SidebarAdaptation`): the first room it is
given wider than nothing decides once whether its sidebar shows - it does,
said as the user's, where the room is at least the platform's own breakpoint
and it was hidden. After that the user and the application decide - and a
host measures the room for it no more (`decided`), so a render reads no
layout for it. The breakpoint is each platform's, a host's parameter.

## A sidebar's title

A sidebar's page names the sidebar's own bar, where a host gives the sidebar
one; a sidebar's page that says no title shows the application's name there,
as a sidebar stands under it (`barTitle(applicationName:)`) - the same for a
page at the root of a stack in the sidebar. Any other page that says no title
shows none.

## A sidebar's material

A sidebar view says two materials for its sidebar: what it stands on beside the
detail (`sidebarBackground`) and what it stands on while it slides over the
detail (`sidebarOverlayBackground`). A host whose sidebar can stand over the detail
knows which place it stands in - a drawer, an overlay pane, a collapsed
split - and asks the sidebar view for that place's material
(`sidebarMaterial(over:)`); a Mac sidebar stands beside the detail alone. An
empty material is the platform's own there. Beside the detail the platform's
own lets the window through, as a desktop sidebar does; over the detail it is
the window's background laid over the platform's drawer or overlay surface
([a page's ground](#a-pages-ground)), the platform's surface alone where the
window says none - so a clear window still leaves a sidebar over the page
something under its words. The sidebar page's own
background still paints the page on top. A sidebar view saying either material
gives its sidebar to the application to paint (`paintsSidebar`): a host whose
platform draws a sidebar's material of its own leaves it out then.

## Where a sidebar stands

The place a host stands a sidebar in for the room - over the detail or
beside it, by the platform's own breakpoint - is the application's to hear
(`sidebarOverlays`): a sidebar row closes a sidebar over the page once the
user has chosen and leaves one beside it open. The place is a layout's
answer, as a frame is, so a sidebar view driving it is followed as an element
whose frame is read (`readsOwnFrame`), and the host says its place with the
frame once laid out (`reportSidebarOverlays(_:in:)`) - on the display's
frame after a layout, never while a patch applies. The host layer writes
the state only where the place, or the state it drives, changed. A Mac
sidebar stands beside the detail alone, so it says beside.

## The way back

A window's way back (`ShownWindow.backNavigation`) takes the top sheet first:
its own stack's top page where it can go back, else the sheet itself; with no
sheet, the arrangement's stack. A stack can go back where it holds more than
one page and what it shows keeps its bar and its way back - each arrangement
from its top page to the page the user sees. Of stacks in stacks - tabs a stack
pushed, each tab a stack of its own - the innermost with a page to pop goes
back first (`backStack`), so the page the user sees goes before the tabs around
it. A stack at its root in the tab shown keeps the one bar in sight, so its bar's
Back pops the stack around it (`stackItsBarPops`); a bar the user does not see
pops nothing around it, and a stack in a sidebar its own pages alone. Tabs with
none to show leave the stack they stand on its bar, with its Back and a sheet's
close, and a sidebar view's detail its own, with the sidebar's toggle
(`showsTheStacksBar`, `offersClose`). GTK's back
button finds the outer stack itself, and each page there says whether it goes. A
system's own Back, which is on no bar, goes back from under a hidden one
too; a pushed page that keeps no way back holds it (`ShownWindow.holdsBack`):
taken, and going nowhere, where it would leave the application from a page its
user has to finish. Going back tells the
stack it is one page shorter, or writes false onto the top sheet's state
(`HostRuntime.goBack`). Sheets the user took away together have their states
written in one transaction, rendered once: a render between would ask again
for a sheet already gone, which a toolkit shows again.

## A path that changes

A navigation stack's pages change one way on every host (`StackPathChange`):
pages joining on top of every page that stays are a push, the last of them
arriving, however many join; pages taken from the top are a pop, one move
back to the page on top of those that stay, however many go; anything else -
a page under the top replaced, a stack's first pages, a stack emptied - is a
replacement, which does not move. The path is the stack's pages alone: what
it declares around them - an action, a bar - is held after them and stays as
they change, so a pop under it is a pop. No change moves for a user who asked
for less motion. A host moves its toolkit's way: UIKit's navigation controller,
libadwaita's navigation view, WinUI's entrance of a panel's children,
Android's transitions, the browser's animations on the page. AppKit changes
the page without motion, as the Mac's own applications do in a window.

## A sheet pulled down

Where a host draws its own sheets, a finger pulls a sheet down by one rule
(`SheetPull`): the sheet stands as far below its place as the finger went
past a press's distance, never above it, and as the finger lifts it closes
- the user's dismissal, its state written as Escape writes it - pulled past
a quarter of its height, at least 80 points, or thrown down past that, read
as a view thrown away is read (`MountedElement.dismissed`); else it comes
back. A finger on something that scrolls up and down is that scroller's.

## A page's ground

A page is an opaque surface the size of its room, so a page sliding over
another - a push, a pop - hides the one under it rather than mixing with it.
It stands on its own background where it paints one, else on the one the
nearest arrangement on its path declares for its pages - on past a sheet to
the view presenting it, as a bar's look; a sidebar's page on its sidebar's
material (`pageBackground`) - else on the color its host painted its
toolkit's window in - the window's color, or the platform's own ground where
the window says none: UIKit's system background, Android's theme background.
An arrangement draws no background of its own (`drawnBackground`): when it
changes, its pages are drawn again (`pagesGroundedAnew`), and a page made
under it presents the background it never wrote. A window whose color
changes stands every page in it (`MountedElement.pages`) on the new one.

What shows beside an arrangement's pages, under the insets around it, is their ground
too: what a page of it stands on where it says nothing (`insetsGround`), in a sheet as
in a window. In a sidebar it is the sidebar's material, and nothing is drawn over it.
UIKit draws it so; on the other hosts the insets stand on their window's or their
sheet's own ground, which is the same where the arrangement declares none.

A surface laid over the page - a sheet, a sidebar sliding over the detail -
stands on the window's background where the application says nothing of it
(`overlaidGround`), so the window's color reaches every surface the user
reads on. A host lays that background over the platform's own surface there -
its dialog, its drawer - so a clear or tinted window still leaves the surface
opaque under its words; a blur stands where the platform blurs inside a
window, else as its color. A window saying no background leaves the
platform's own surface alone. A window whose background changes grounds its
sheets and its sidebar views (`sidebarViews`) again.

## Sheets

A window's sheets are the pages its views present
(`MountedTree.presentedSheets`), in the order they showed: a sheet's page is
made as it shows, so one presented from beneath stands over the top one. They
follow by one rule (`SheetChange`): the
sheets shown that stand as asked, counted from the bottom, stay; the rest
leave, the top first; and each page asked for after them comes over the one
before. A sheet swapped beneath one that stays takes every sheet above it
along, so the stack's last page is always the one on top. A host says only
whether a sheet shown stands as asked - the same page, and on GTK and the Web
the same native page - and presents and dismisses as its toolkit does.

A sheet has no top bar of its own: a stack on its visible path brings one
(`bringsABar`), with a button closing the sheet unless the page shown says
not - over tabs or columns on that stack too, there on the detail's bar alone
(`offersItsSheetsClose`). A stack in each column has a button on each, as a
phone shows one column at a time. A page alone in a sheet has no actions for one
(`chromeActions`), whatever it declares. Columns in a sheet differ by host: where
each stands under a bar of its own - GTK, UIKit, Android - that bar shows its
page's items; where the sheet has one bar, it shows them only as a stack brings
it, both columns' on the Web, the visible page's on AppKit and WinUI. The host
says which (`showsInASheetTheTopItems`), and an item shown on no bar takes no
shortcut. Items a sheet leaves out are said once, as the window shows its sheets
(`losesItsItemsInASheet`) - but not where a stack stands in it already, its page
hiding the bar as it might in a window. The bar at the page's foot is the page's, and shows
in a sheet too.

## A sheet's size

On a wide screen a sheet stands as large as its page asks (`SheetSizeArithmetic`): the
page's natural size for the most width the platform gives a sheet, held
between the least and the most of that room (`SheetRoom`) - a page taller than
the most scrolls inside it. A stack, tabs and a sidebar view ask nothing, as
their pages come and go and a sheet resizing with each would jump; nor does a
page holding a view that takes the room it is given - a list, a custom layout,
a map, a web view (`NodeType.roomTakingTypes`). Those stand at the room's
standard size, no larger than its most. The bar at the page's foot is no part of
what the page asks: the sheet stands taller by it, as the page would otherwise
lose that height. Each host gives only its room - the
platform's dialog bounds and the window around the sheet -, how tall that bar
stands (`foot`) and its measure of the page; on a narrow screen a sheet rises from the bottom as the platform's
own does, and the rule is not asked.

The page's size moves with what it holds: a row come, words grown, a height a
state carries on its way. No bar changes then, so nothing would ask again. An
element whose measured value or children moved, by a render or on a frame, says
so where a sheet stands around it that asks a size (`measureMoved`) - a row that
faded out as its layout closes over it, not as it begins to fade, and a view made
anew in another's place too -, and the
runtime has the toolkit fit its sheets once after what it presented
(`RuntimeToolkit.fitSheets`); the user's text size, which moves every measure, asks
it by itself. A list, a custom layout, a map or a web view coming to the page or
going from it turns whether the page asks a size at all, which every host reads as it
presents its sheets: that touches the chrome (`roomTakerCameOrWent`). The size is never asked from a toolkit's own layout
pass, where a size asked would lay the sheet out and ask again.

## An anchor stands as what it holds

A composed view's anchor has no view of its own (`viewlessTypes`): what it
holds stands in its place. A layout places the anchor's view among its own
children (`arrangedChildren`), so its layout values, its drawing and its
replacement are that view's; the element placing it is the one around the
anchor (`placingParent`). The same list is an arrangement's pages, so a
window, a stack, a tab or a sidebar view holding an anchor shows the
arrangement or page it holds, and every walk down the page path goes through
it. A walk up the path steps through an anchor as through a stack: the page
an arrangement shows is the anchor's child, while the arrangement's own child
is the anchor, so a walk comparing the two compares what stands in the
anchor's place (`placed`). A list's item is found the same way - its context
menu stands on the view the anchor holds - and the content of a page is its
first arranged child, where a key walks out from with nothing holding the
keyboard. A menu's entries and a bar's items are elements, which their
builders take by type, so no anchor stands among them. What the anchor
presents - a sheet, a popover - stands by the view it shows (`presenter`).

## Slots

A slot holds a declaration on an element. A toolbar group, menu bar, context
menu or overlay lives in the tree where the author declares it. Layouts use
`arrangedChildren` to place only the children that belong in their bounds.
A toolbar search field therefore appears once in the bar. For a slot that
holds a view, `presentingElement` finds the first descendant that has a
native view of its own.

## The visible path

A page's chrome takes what is declared on its path (`declared`), but for its
actions, which are its own ([a page's actions](#a-pages-actions)): the slots of
each arrangement around the page, from the outermost in, then what the
page's own tree declares, in the tree's order. Each carries its level - the
outermost arrangement's 0, the page's own last. The path ends at the window
and at a sheet, so a sheet starts one of its own - and so does a split
view's sidebar, which is not on the path; a native
collection's items belong to no page. A page that goes takes its
declarations with it, and what the levels around it declare stands as it
stood: nothing is restored, because nothing was overwritten.

## A page's actions

A list that is a page's content declares as any view does: what is written on
it stands on the page's bars, and what its items hold belongs to no page.

A page's bar holds the groups its own tree declares (`declarations`) - a page
pushed onto a stack carries none of the page under it - and those the stacks
and tabs around it declare for every page they show (`arrangementsGroups`),
further out than its own, the outermost at the edge. Under a sidebar view the page stands under one part of the sidebar view's one
bar (`splitBarPane`), which holds the sidebar view's groups naming that pane, the
page's own, its stacks' and tabs', and those the other column's shown page and
the stacks and tabs around it name for it; a group's part
unsaid is its declarer's - a sidebar page's the sidebar's, a detail page's and
the sidebar view's the detail's. While the sidebar is not shown, its part's
groups stand at the start of the detail's - behind its overflow those that
stood behind the sidebar's - or are gone where they hide with it
(`hidesWithSidebar`); a part said off any sidebar view changes nothing.

A window's one chrome carries both parts (`WindowChrome`): the detail's from
the visible page (`actions`), the sidebar's from the sidebar's page
(`sidebarActions`) - none while the sidebar is not shown, its groups then
standing among the detail's. Each host stands the sidebar's part over the
sidebar natively: AppKit before the toolbar's separator tracking the sidebar,
the Web in the bar's part over the sidebar, WinUI on the head of the split
view's pane, as a Windows application's navigation pane holds its commands; a
host with a bar per column - UIKit, Android, GTK - shows each column's part
on its own bar.

One group is one background where the platform groups a bar's actions; an item
standing alone is a group of one. At each position - the start, the end, the
overflow - the groups stand by their `order`, then the outer at the edge -
first at the start and in the overflow, last at the end - by how far out their
declarer stands, the sidebar view's furthest, a page's by its depth in the page's
tree (`ChromeActions`), then as declared. A view wrapping its content - an
inset, an identity scope - counts as one with it, as an anchor does with what
it holds: its content stands at its depth, so an inset between two declarations moves neither, and its own
structure - an inset's layer, a scope's parking place - declares nothing for
the page, as the page takes its content's title alone (`standsOnItsPath`). Each group behind the overflow is a
section of it (`overflowSections`), as is each group that left the bar for want
of room (`BarFit.groupsBehind`): a line stands between two - AppKit's separator
item, a menu UIKit shows inline, a group of Android's menu, WinUI's
`AppBarSeparator` among the secondary commands, GTK's separator, the Web's. An
item standing alone is a section of one. A bar that draws no groups takes the
trailing actions in reading order (`primary`).

A group declared for the bar at the page's foot (`barEdge`, `.toolbar(.bottom)`)
stands there by the same rules, and on no top bar: the host layer composes the
top bar's actions (`chromeActions`) and the foot's (`chromeBottomActions`) from
one walk, each taking the groups of its edge. A group written for the other edge is
another group there, whichever way it moves (`barEdge` remakes it): each bar holds its
items in native views of its own, and none is handed one the other still owns. A page that hides its top bar
keeps its foot's. Words on a bar (`ToolbarLabel`) stand among its actions as
an item does; behind the overflow they are an entry nobody can choose
(`MenuEntry.isEnabled`).

## A bar's search

A search (`ToolbarSearchField`) stands on the bar it is written on
(`ChromeActions.search`): no group holds it, it never leaves for
the overflow and it counts as no action. A bar holds one: the nearest
declarer's, whichever edge each is placed at - a hidden sidebar's, moved to its
detail's bar, after every one of the detail's own - and a second declared for it
is left out, said once (`secondSearchWords`) - a window's one bar the detail's, else
the sidebar's part's (`WindowChrome.search`). A page holds one on its two
bars, as a platform's own search is the page's: the foot's is left out beside
the top bar's (`bothBarsSearchWords`).

A search is one field, where an action is drawn once a bar, so two rules keep it
in one place. Declared around pages - on a stack, tabs, a sidebar view - or in a
hidden sidebar, it stands on the page shown alone (`isShownByItsArrangements`): a
covered page's bar holds none. And one bar holds its field at a time
(`BarHeldSearch`): the bar taking it has the one that stood it let go first
(`SearchHolding.letGoOfSearch`), so whichever order the bars show themselves in,
none lets go of a field another stands already. UIKit alone needs no such rule: the
element keeps the one view its toolbars stand the search in, which a toolbar taking
it takes from the one before, and none of its bars lets go of it
([the bar's search](../platforms/uikit/pages.md#the-bars-search)). A sidebar shown or hidden on
screen has the chrome shown again, whatever the change carries
(`HostRuntime.sidebarShown`).

On a page's top bar each host stands it as its
platform stands a bar's search: AppKit's search item at the toolbar's end,
UIKit's search controller on the navigation item, Android's search action
after the bar's actions, WinUI's search box in the title bar's middle, GTK's
search bar beneath the header bar behind a toggle, the Web's field at the
bar's end ([a search with no room](#a-search-with-no-room)). At a page's foot
and in a toolbar standing in content the bar is a strip StateUI's hosts lay
out, so the search is one of its parts, where it was written
(`BarPart.search`): a field taking the bar's free room as a flexible spacer
does (`BarFreeRoom`), the groups before it before it and those after it after
(`groupsBeforeSearch`). Two platforms stand a strip's search themselves: a
phone's toolbar of UIKit's, and Android's bar, the same at a page's foot as at
its top.

The edge a platform searches a page from is a fact its host reports with the
device (`HostDeviceInfo.searchEdge`), which `ToolbarEdge.searchEdge` answers:
the core dresses each item for its bar's edge as it is built, so the edge is
settled before a host sees it.

## Room on a bar

A bar's run at each position - its start, its end - is a list of parts
(`BarPart`): its groups, and the room written among them, each in a group of
its own ([a spacer on a bar](../views/builders.md#a-spacer-on-a-bar)), in the
order its declarers compose. Where a bar keeps only its first groups, the room
among them goes with them (`BarPart.standing(_:groups:)`); behind the
overflow each group is a section, and room there stands as nothing.

A strip a host lays out itself stands its two runs by the same rule
(`BarFreeRoom.places`): the start run at the reading's start, bounded by the
room the end run leaves, the end run at its end, each widened by the free room
it takes - read right to left, the two change sides.

Room is the bar's own flexible space, and with a width its fixed space:
AppKit's toolbar `.flexibleSpace` and `.space` (at its own width), UIKit's
toolbar at a page's foot `flexibleSpace()` and `fixedSpace(_:)`, AppKit's strip
and the Web's bar at a page's foot a view as wide as it leaves or says. Where
the bar's free room goes is one rule (`BarFreeRoom`): to each edge holding
flexible room - its room takes it - alike where both do, and between the edges
where neither does; so the same declaration stands alike on every bar keeping
room - `Text("Ready")` at the start, `Button("Clear")`, `Spacer()`,
`Button("Save")` at the end stand Clear by the words and Save at the far end.
AppKit's strip fills a run by it, the Web grows an edge, and UIKit's foot
stands its space between the edges flexible or of no width, so its edges stay
told apart. A navigation bar keeps its own room, as do the bars that pack their
buttons at their edges - Android's toolbar, WinUI's command bar, GNOME's
header and action bars - and the Web's window bar: room is said never to stand
there.

## A bar button's menu

A `ToolbarButton` holds a menu as a `Button` does (`ButtonMenuElement`), and
the host layer reads both alike (`ButtonMenu`): how it opens - its click
where the patch says so, a `Menu`'s; else an arrow of its own or held - whether
the arrow shows, and its entries. Each host makes the bar item its toolkit
makes for a menu: a menu item on AppKit's toolbar, a bar button with a menu
on UIKit - where a split stands as held, the bar offering no arrow part - a
submenu on Android's bar where the click opens it, else the action on the bar
and its menu behind the overflow, a flyout on WinUI's command bar, a menu
button on GTK's header bar, a menu button on the Web's bar. Behind the
overflow, a button holding a menu is a submenu under its words
(`ButtonMenu.inOverflow`): its own action first where its click is its own,
a line, then its menu's entries. One whose menu holds nothing is its own item
there - no submenu of nothing - and every host takes that answer
(`inOverflow` is nil) rather than asking whether the button holds a menu.

## A setting on a bar stands as the tree says

AppKit, GTK and WinUI turn a two-state button over as it is pressed, before the
choice is told. The state may then stand where it was: a handler took the turn back,
the binding is one way, the choice was refused. Nothing of the item moved, so no bar
is drawn again, and the button would show the opposite of its state. So each of the
three puts the button back as the tree says before it tells the choice, and a state
that took the turn makes another button. WinUI turns a menu's checked item over the
same way, and the same is done there; the other hosts' menus take their marks from the
tree. UIKit leaves a bar's item where it stands
(measured on iOS 27 with the pointer), Android and the Web draw theirs from the tree.

## A bar with no room

Where a platform's bar keeps its own items from crowding - UIKit's, Android's,
WinUI's command bar - it decides itself; a host that measures its bar itself
stands its groups by one rule (`BarFit`). Every group stands where they all
fit around the title in the bar's middle; else around a title taking the room
they leave; else the first groups in reading order, the leading ones first,
while they fit, and the rest behind the bar's More - each group's items apart,
ahead of what is placed there anyway - as the platforms' own bars keep their
first items on a phone. The host tries each standing on its bar in that order
and keeps the first that crowds nothing. A title the page stands at the bar's
start (`TitlePosition.start`) is never centered: the groups stand around it in
the room they leave, words at their start, so a search field beside them too
(`BarFitTests`, `BarSearchFoldTests`).

## A search with no room

On a bar its host lays out itself (`BarSearchFold`) the search is a
field while it fits beside every group, unless it always collapses
(`alwaysCollapses`); else it folds into its button - the
magnifier - before any group leaves for More, and the groups stand beside the
button as `BarFit` stands them: a field never stands behind More, where a menu
could not hold it. Folded, its button opens the field across the bar
until the field lets the keyboard go holding no words; room enough for the
field stands it again and forgets it was opened. A host whose platform stands
its bar's search itself takes none of this: AppKit keeps its search item in
sight as the other items go behind its overflow, Android's search action
collapses into its magnifier, GTK's search bar stands behind its toggle, and
UIKit's search controller stands where the system puts it. AppKit's search item
and WinUI's title bar have no word for a search that always collapses: there a
magnifier among the bar's actions stands for it by the same fold, and gives its
place to the platform's own field as it opens. The fold is asked of a search that
collapses no more too, with room for its field, so an opening is forgotten there.

A search standing open for the words it began with was opened by nobody, so its
last letter taken off would fold it under the hand. A host says whether its
field has the keyboard as it stands the search (`isEdited`), and one typed into
is open as its button opens it: it folds as it lets the keyboard go empty. A
field letting go says it has no keyboard already, whatever its toolkit answers
meanwhile: AppKit's editor stands till the notice is over, and Escape ends a
search on GTK while its field has the keyboard still.

An outside press ends editing in the same window and leaves the target
free to handle the press. The native focus change drives the fold.
A nonempty query still holds it open. A hardware keyboard changes no
screen inset, so the host watches the press independently of keyboard
visibility. A native Close action and an unmodified Escape both cancel
the search. `KeyPresses` gives a composing input method and a divider
being dragged priority over cancellation. The toolkit clears its field
and reports the change once, then returns focus to the window.

## Words beside a picture

A button and a bar's item show words and may show a picture
(`TextAndIconElement`); which of them show is one rule on every host
(`TextAndIconArithmetic.shown`): the words always where there is no picture,
the picture always where there are no words, else as the element says -
unsaid or `.automatic`, a button both and a bar's item its picture alone, as
each platform's bar shows its items' pictures alone; `.textAndIcon`,
`.textOnly` or `.iconOnly` wherever it stands. Words left out still name the
element to assistive technology, and a bar's item's stand in its tip. A
picture is one the host found: a file the application holds under none of
its names is no picture, so the words stand in its place - each host asks its
own finder as it writes the element (`AndroidPictures.found`,
`GTKPictures.found`, `WinUIPictures.found`; on Apple's platforms the image
resolved), the Web once the browser has found none of the files
(`WebImageView.onNotFound`). A host
puts the words on again where `MountedElement.changesAccessibility` says,
asking it of everything that changed: the words, the picture and `shows` are
its registration's to show, and asked of what is left over they never name the
button.

A switch or a box among views shows no picture: its control stands where a
picture would, so `.iconOnly` leaves the control alone, its words out of sight
naming it (`MountedElement.wordsOutOfSight`) - each host writes that name as it
writes any, and its view only takes its words out of sight. A toggle's button
shows its words and its picture as a button does, and with no picture it keeps
its words whatever it says. One value says all of it, `ToggleFace`. Another
picture or other words for a state are the label's, which reads that state: the
turn writes it, the toggle is described again and the host is handed the label
as it stands then. A picture written on a switch or a box is left
out and said once (`LeftOutAmongViews`), judged by what the tree holds once a
message is taken - a later message writing a picture carries no form - and a
`.toggle` node is always one among views, as a menu's and a bar's are other
elements.

## A bar's capsules

Where a host draws a capsule behind its bar's buttons, which buttons stand on
one is decided once (`CapsulePlace.places(of:on:)`): the buttons of a group its
author declares stand on one capsule - its first at the start, its last at
the end, any between in the middle, one alone on the whole of it. A button
declared alone stands bare: StateUI stands it in a group of its own, which
says so (`ToolbarGroupContract.standsAlone`), and no host reads that from
the group's size. None behind "more" stands on a capsule, and none on the
bar at a page's foot: a desktop's thin bar there stands its buttons bare,
lit by the platform under the pointer, each group told by nearness alone.
The host draws its
parts: WinUI's buttons ([a bar's
buttons](../platforms/winui/pages.md#a-bars-buttons)); GTK joins a capsule's
buttons as libadwaita links buttons, on one rounded ground
([the chrome](../platforms/gtk/pages.md#the-chrome)).

## A bar's items in the application's look

A bar's items - a `ToolbarButton`, a `ToolbarToggle`, a `ToolbarGroup` - wear
the look of a control where a host draws its bar itself: a style, a
background and the pointer over it (`StyledElement`, `BackgroundElement`,
`HoverElement`), a press on a button (`PressElement`), the room between a group's buttons (`spacing`) and
between the bar's groups (`barGroupSpacing`), and the box and the words they
share with controls - `BorderElement`, `PaddingElement`, `TextColorElement`
and `FontElement`. Words on a bar nobody chooses (`ToolbarLabel`) wear the
same look but the pointer's states and the press: a style, a background, the
box and the words.
Which members those are is said once (`HostRecord.barItemStyling`): a host judges them all
alike, realized where it draws the bar (the Web), not planned where the bar is
the platform's own. Each is judged on the items, never on its tier: a view
wears the pointer's and the background's tiers too, and keeps its own
judgment (`BarItemStylingTests`). The style and the states are resolved by StateUI before
the patch, as a control's are; a host shows the values an item holds and tells
its element the pointer and the press. Every group on the bar wears the group
style - a lone item's own too - so a button standing alone stands in the same
box a declared group gives its buttons.

## The menus of a path

A menu's `HostMenuKey` carries its authored identity across page levels,
independently of its scoped runtime `ElementID`. Literal names, standard menu
roles and allocated value keys are separate cases; a description is never a
lookup key. The core supplies the key on complete patches, and the mounted
element keeps it through sparse updates.

The menu bar a page's window shows is composed from the menu bars its path
declares (`ChromeMenus`). A menu whose `.id`
was declared further out joins that menu, which its outermost declaration
heads - its caption, whether it opens - and places. The menus and the
sections inside a joined one stand by their declaration's `order`, then the
outer first, then as declared: a page's entries come after the window's as
a section of their own, parted by a line, and a page's own menus after the
window's. An entry whose `.id` an entry further out has stands in that
entry's place - its words, whether it can be chosen, its element - which the
others of that id leave; a section left with nothing is none. A menu that
`.joins(_:)` a `StandardMenu` names the platform's menu of that kind
(`standard`), which the host joins by it, never by its caption.

An entry left out that way stays mounted, and an item of it may still reach
its element - a click queued as the bar was written again, a held item, a
shortcut - so choosing an entry of a menu bar is refused while no page its
window shows composes it: the arrangement's visible page, its sidebar's page,
or a sheet's (`MountedElement.standsInAShownMenu`, read by both of
`chosen(in:)` and `chosen(_:in:)`). Any other entry - a context menu's, a
button's - stands as long as it is mounted.

## The bar a path declares

What an arrangement declares of the bar - its look: its material, its words'
color, how its items stand and how far apart - is a value on the arrangement
(`BarElement`), not a
declaration: each value of a page's bar is the nearest on its path, its own
arrangement included (`barValue`), so a stack further in paints its own bar.
A page has two bars, and what of its look the one at its foot takes has a
value of its own (`BottomBarElement`): a word said of both bars is written in
both values, so each bar is one walk up the path and the nearest arrangement
that said anything of it stands, whichever edge the others spoke of.
What the bar says is each page's own ([a page's title
area](#a-pages-title-area)). The
path is the declarations' (`arrangementsAround`), but for a sidebar view's
sidebar, which wears its own sidebar view's bar - a sidebar view's bar is both its
panes', so its colors paint a sidebar's own bar where a platform draws one
(`barArrangements`) - and nothing from around the sidebar view. The look
crosses a sheet, which has no bar of its own: a stack in it brings one,
in the look of the bar over the view presenting the sheet unless the stack
declares its own, as the sheet's content is that view's; what the bar says
stops at the sheet ([the visible path](#the-visible-path)). The colors are
`barColors` - the material as a host that blurs nothing paints it - and the
material itself is `barMaterial`, for a host whose bars blur.

## A page's title area

A page says what its bar says of it, and nothing climbs the path: its title
and its picture. A sidebar view's sidebar's page names the application
(`titleArea(applicationName:)`): its title, else the application's name ([a
sidebar's title](#a-sidebars-title)), and its picture as the application's
mark. A host shows that title area where its platform's chrome names the
application over the sidebar - a desktop's title bar, the sidebar's own bar
(`WindowChrome.titleArea`, none where the window shows no sidebar view).

A tabbed view's row wears the colors of the bar on its path too, and those
move on an element above it - a stack, a theme resolved again - that the
tabbed view never hears from. So where a host paints the row in the bar's
colors - UIKit and the Web - the row is painted with the
chrome: every time a window's chrome is shown again - a render touching it, a
frame moving it - the host paints each tabbed view its arrangements show
(`tabViewsShown`, through pages and arrangements of pages) in its
`barColors` as they stand.

## The overlays of a window

A window lays over its pages the overlays declared along the arrangement's
visible path (`ShownWindow.overlays`), the outer under the inner, then
the window's own - the library's docked inspector - over them; all of them
stand under the window's sheets. Each sheet lays over itself the overlays
declared along its own visible path (`ShownWindow.sheetOverlays`), a
pair for every sheet in order, so a sheet's notice stands over that sheet and
a sheet over the window's notices. The host lays a sheet's in the sheet's own
surface - its dialog, card or window - as it lays the window's in the
window. Each is one layer holding the views declared together. A page that
stops being shown - a page pushed over it, another tab selected - takes its
overlays with it; nothing is restored, because nothing was overwritten.
A layer is drawn in no view that declares it: the content of a sheet, a popover or an
overlay is under the hand though that view is deaf to input or drawn at no size
(`isUnderTheHand`), and a sheet's and an overlay's though it is hidden; a branch
disabled disables its layers.

## A popover

A view's popover is a slot of its own (`.popover`): its parent never lays it
out, and its host shows it in the platform's popover by the view its parent
shows (`presenter`) while `isPresented` is true, taking it away when it turns false - AppKit's
`NSPopover`, UIKit's popover presentation (a popover on a phone too), Android's
`PopupWindow`, WinUI's `Flyout`, GTK's `GtkPopover`, the browser's popover.
What it holds is a tree laid out on its own and sized by its content.
The platform taking it away while the tree asks for it is the user's
dismissal - false onto the state, then `isPresentedChanged`; taken away while the
tree no longer asks, it is the application's own write coming back, heard by
nobody (`MountedElement.reportDismissed`).

A closed popover keeps what it holds, mounted for the next time: none of it is
in sight (`MountedElement.shows`), so it takes no shortcut and no Next.

A popover shows only by an anchor standing in a window. One the tree shows from
the start, or in a page coming, may ask before that window is made: a host
whose windows are made once the render stands - AppKit, UIKit - lets it wait
(`waitForItsWindow`) and tries again after the render
(`MountedTree.takeWaitingPopovers`), each waiting popover once a render, so one
whose anchor stands nowhere costs nothing. The Web keeps the pages nobody sees
in the document, so it lets a popover wait until its anchor is in sight
(`standsInSight`) and drawn (`WebRelay.isLaidOut`): made with its anchor, its
sheet's dialog still closed, in a popover not open yet, on a covered page or in
another tab. It tries again after each frame too, as a state opens a popover
with no render. One open as its page is covered, or its view hidden, goes,
unheard, and comes back with it - a sheet over it covers it too, while a
question, which covers no page, has the browser close it as the user's press
beside it does. Android, WinUI and GTK wait for the anchor themselves -
attached, loaded, mapped.

A popover written on a view whose branch flips stands on that view's anchor,
and the view it shows by is made anew: the host layer hands the shown popover
back after the render the same way (`showsAnew`), and every host shows it by
the new view - AppKit showing it again there, UIKit moving its source view,
Android updating its popup, GTK popping it down unheard and up on the new
widget, WinUI showing the flyout at the new target, the browser placing it
anew. Nothing of it is heard as the user's.

## The window's chrome

A window composes one chrome from what it shows (`WindowChrome`): the title
of the page that names it (`titledPage`) - the visible page, but tabs on a
stack are its last place and name the window by their own title, else by the
page beneath, never by a page they show, their pages naming their tabs alone;
a selected tab that is itself an arrangement names the window as that
arrangement does - else the window's, an empty title saying none
(`WindowChrome.title(of:in:)`, which every host's window name and title bar
read), else the host's own; the way back, in the
words the page beneath gives, else "Back"; the actions the visible page's
path declares (`chromeActions`) - none where the page hides its bar - each
showing its words beside its picture where it says so and always where it
has none (`showsActionWords`), the title area its sidebar's page names
the application with ([a page's title area](#a-pages-title-area)); the bars' colors the path declares ([the bar a
path declares](#the-bar-a-path-declares)); the menus
its path declares
(`chromeMenus`); and the sidebar view the window shows (`sidebarView`), with its
sidebar's toggle unless the sidebar view offers none (`showsSidebarToggle`) - a
bar in two parts stands over the sidebar view either way. A host lays these out
in its own chrome. A page saying it shows no title (`showsTitle`) still names the window to the system and
the way back from the page above it; the chrome shows none for it. A host whose pages each stand under a header bar of their
own takes the same parts page by page: a page's actions (`chromeActions`),
its search field and its bar's colors.

A bar can be the page's own: [a page that stands alone](#a-page-that-stands-alone).

A stack shows its bar over what stands on it once (`showsTheStacksBar`): over
a page that keeps its bar, and over tabs or a sidebar view only where the page
they show stands in no stack of their own - that stack's bar is the one, so
tabs of stacks never stand under two bars.

## A page that stands alone

A page stands alone (`standsAlone`) where no arrangement around it has a bar
for it (`standsUnderABar`): in its window, in a sheet, and in a tab of tabs that stand alone
there, however deep the tabs. Alone in its window or a tab it has a top bar of
its own (`showsItsOwnBar`) while it has an action or a search to show there -
its own, or one the tabs declare for every page - and none in [a
sheet](#sheets). The rule reads the page and not the window: a desktop composes
one chrome from the visible page, and a phone has no chrome over its tabs. A
page's content keeps its place in the tree as either bar comes or goes.

## A render that touches the chrome

A render shows the windows and their chrome again only where it changed what
they are made of (`MountedElement+ChromeSources`, `MountedTree.
takeChromeTouched`); every host takes the answer as `presentRendered(
touchedChrome:)`, as a frame's walk hands it `presentFrame(movedChrome:)`.
The chrome is made of the application, its scenes and windows, the
arrangements of pages and the pages, and the declarations a page's path
gives it - its actions, its menus, its overlays - with what
each holds. A render touches it where it makes or lets go of one of them,
or changes one's values, handlers or children; where it puts children in a
new order and one of them holds a declaration, whose order the composed
actions keep; and where it turns the enablement of a branch holding a
declaration, whose actions are disabled with it. A page's content changing
beside them - its words, a layout's cards in a new order - touches nothing:
composing the chrome walks the whole page's tree, and writes the bar again,
for every render otherwise. An element a render makes is told by its type
alone - what it stands in is told as its parent's children change - so
mounting a list's rows walks no path.

A sheet is its window's, not its page's: it touches the chrome wherever the view
presenting it stands - on a page with an inset, in the inset's own layer, which
no page's path enters. A window that is not shown again never learns of it.

What a host does after every render whatever it touched stays outside the
answer: the scenes it keeps, the Web's reading of what moved on the page and
its sidebar view's first room, GTK's facts of the display once its window is
realized, UIKit's windows told the phase they stand in.

## A toolbar standing in content

A `Toolbar` is a view: the bar a page's foot stands, laid out where its
layout puts it. Its children are its own groups (`ToolbarGroup`), which no
page's path finds: the walk for a page's declarations looks into no toolbar
(`keepsWhatItHolds`, `declarations(_:)`), a group standing in one makes no
chrome (`standsInAToolbar`), and a render changing one touches no window's
bars. A page's action and a toolbar's item are told apart by where their
group stands, never by a value on it, so one `Button` is either.

What it shows is composed as a page's bar is, from its groups alone
(`MountedElement.toolbarActions`): each group at its position in reading
order, the ones placed behind the overflow its sections, under the rules a
bar's items keep everywhere - what cannot stand on a bar left out by name,
room and capsules as at a page's foot (`ChromeActions`, `BarPart`).

A render that makes, changes, arranges or lets go of anything inside a
toolbar names that toolbar (`touchesItsToolbar`, `MountedTree.touched(
toolbar:)`), and the pump, once the chrome is shown, has each one named show
again what it holds (`showAgainWhatItHolds`): its native arranges its
children, presents its visibility and is measured again, and the layout
placing it places its children again. A host's toolbar view shows
`toolbarActions` as its children are arranged, the one place it does: the
chrome pass never walks a toolbar, and a toolbar's change never composes
the chrome. A toolbar is named as it is made too: one made holding nothing
- its items behind a condition that is false - has no group to name it, and
is hidden before it is ever drawn. A change of the toolbar's own values is
its native's to present, as any element's, which arranges its children
again - so its items stand enabled as it does, by a render or by a state.

A toolbar holding nothing stands not shown (`holdsNothingToShow`), as a
page's foot holding none stands nowhere. It is the one rule that shows any
view that says so (`standsShown`): the tree's `isVisible`, and for a
toolbar that it holds something. So its view is hidden as any view is, its
layout gives it neither room nor spacing, and what stood beside it closes
up over the following frames as beside any view hidden. No host's bar
writes its view's showing from what it holds - a second writer of that flag
shows a toolbar its owner hid, at its next arrangement.

Its room is one rule (`ToolbarRoom`): the width it is offered - what its
items ask where none is - by its bar's own height.

Its ground is its bar's (`barBackground`) while it is given one, and its
view's own `background` where it is not. Where a host draws the two apart
the bar's ground lies over the background; where both are one property of
one native view, the host keeps both values and the bar's stands, whichever
was written last.

Its groups are no views, yet they are what it shows: they count among the
elements it holds (`holdsShownElements`), so assistive technology is led to
its items and a toolbar left out of it leaves them out too.

## Menus

A menu is walked the same way on every host (`MenuEntry`): its items, its
separators and its submenus in order, each submenu holding entries of its
own, each entry with its caption, its picture, whether the user can choose
it, whether choosing it destroys something and its identifier; a menu bar
holds only its menus. A host builds its toolkit's menu
from the walk, and an item's element hears it chosen.

## The Edit menu

A menu joining `StandardMenu.edit` keeps the platform's own entries before
the application's. AppKit and UIKit keep an Edit menu of their own and join
it there; a host whose platform keeps none - WinUI, GTK, the Web - takes the
entries from the host layer (`ChromeMenus.editing`): Undo and Redo, Cut,
Copy, Paste and Delete, Select All, sections apart, in the library's words in
the system's language (`EditWords`) and with the field's own keys beside them
- the field takes those keys itself, so the menu only shows them. Each entry
is an `EditCommand` the host does with its toolkit's own act on the field the
user last typed into in the window: the menu takes the focus as it opens, so
a host keeps that field as the focus leaves it and hands the focus back as
the entry acts. A window with no such field does nothing.

## Undo takes back typing

An undo - the Edit menu's, its keys, or the field's own - takes back what the
user typed into the field, never words the program wrote: a step taken on
words the user did not write would change them. A write of a field's words by
the program therefore leaves the field nothing of the user's to undo, each
host by its toolkit's own means - one dropping a field's history as its whole
words are written, another clearing the steps itself - and an undo's change
reaches the state as typing does. `TextInput`'s
`anUndoTakesBackTypingNotTheProgramsWords` and `anUndosChangeReachesTheState`
hold it on every host, through the driver's `edit` act, which takes the road
the platform's own Edit menu or the field's own undo takes. The trap is
AppKit's test run: an undo there changes the words and tells no change, so
its driver says it cannot hear one (`undoHeard`), its mark stands ◐ with
why, and the ⌘Z walk proves the platform.

## A checked entry

A setting's entry - a `MenuToggle` - stands checked or not
(`ToggleElementContract.isOn`), which each host shows as its toolkit marks a
setting: a check beside it. Choosing an entry is one rule on every host
(`MountedElement.chosen`): a setting's turns the other way - `toggled` with
the way it turned to, written through a binding - and a `MenuItem`, what a
`Button` in a menu is, which acts and shows no mark, is clicked. A setting on a bar - a `ToolbarToggle` -
turns by the same rule. The picture a setting shows - a menu's, a bar's, and
behind its overflow - is its label's (`MountedElement.itemPicture`, which every
host's entry reads), and a host whose item holds no state marks one standing on
itself (`standsOutAsOn`).

A menu is walked from the tree, never a channel of its own, so the two-way
`MenuToggle(_:isOn: $state)` - and a `Toggle` of a state written in a menu,
which is that entry - reads its state as its entry is described ([an
element reads what it was handed](../core/invalidation.md#an-element-reads-what-it-was-handed)):
the state turning describes that entry alone again, and the walk shows the new
mark on every host the same way a caption changing does.

## A menu's heading

A `Text` written in a menu heads the section it starts (`MenuHeadingContract`,
the walk's `heading` entry). The section is the host layer's, one pass over the
walk's last word (`MenuEntry.sectioned`) - a context menu's entries, and a menu
bar's after the menus of a path compose, each section on its own before they
join: a heading after entries is parted from them by a line - one, where a
line is written there already - and a heading over nothing, at its list's end
or over a line or another heading, stands as nothing. Each host shows the
words where its toolkit heads a section: a section header item, an inline
menu's title, a section's label, a labelled group; a toolkit heading none keeps
the line and leaves the words out, said once.

## A picker in a menu

A `Picker` written in a menu is one group of its options standing there - a
`MenuPicker` - which the walk (`MenuEntry.entries`) gives as one entry of the
kind `choices`, its rows the entries: one `option` row per option, in its
words, the selected one checked, none where none is selected. Each host makes
the group its toolkit's single choice among a menu's entries, and two pickers
written one after the other are parted by the `Separator` written between
them.

A row knows the place of its option and the number of its value (`MenuOption`,
[a number for each value](../core/identity-and-diffing.md#a-number-for-each-value)),
so two options of the same words swapped build the rows again. Choosing a row is
one rule on every host (`MountedElement.chosen(_:in:)`): the value it was shown for
is told where it stands now - onto the state, then `selectedIndexChanged` - and
nothing happens where that value is gone or the picker cannot be chosen from. A
picker UIKit shows as a menu finds its row the same way (`ShownChoice.number`). A setting is asked the same: a choice made in a menu that was
open as the setting, or a view around it, was disabled turns nothing. An open menu
stays as it was opened with on every host, its marks and words read again the next
time it opens; the element answers for the choice, never the row. What selects nothing new - the value it holds, at its
row or an equal one's, or a place no option stands at - the picker refuses
itself, in the core, as it does on a page ([an event that changes
nothing](../core/runs.md#an-event-that-changes-nothing)). A host whose toolkit checks the chosen row itself shows the mark the
tree says once the choice is taken, or refused.
