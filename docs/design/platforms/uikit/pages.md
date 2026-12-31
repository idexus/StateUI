# Pages on UIKit

How the UIKit host shows pages and their arrangements: each held by a view
controller of UIKit's own, so a page stands under UIKit's bars, goes back by
UIKit's gestures and sits in UIKit's tab bar and sidebar view, and the user's
choices on them are handed to the host layer, which tells the pages and the
states.

A page is a controller whose view holds the page's own view within the safe
area its bars leave. An arrangement of pages is the controller UIKit has for
it; the window's arrangement is a child of the window's root controller, over
the whole window.

## The safe area

A page's view stands in its controller's safe area, clear of the screen's
bars, the notch, a stack's bar, the tabs and an iPad window's own controls in
its corner (the safe area with its corner adapted), and out to the
controller's edge where its content lets itself under them ([the safe
area](../../host/layout.md#the-safe-area)) - under the glass of a stack's bar
too; a scroller let under keeps their depth as its content inset, its offset
counted from its first row clear. The controller's own view shows the page's
background, so it stands behind the bars either way. Only a page's own layout
reaches under them; one deeper in stands where its page puts it. A sidebar
beside the detail is no part of it: UIKit lays the detail's column under the
sidebar and counts the sidebar in its safe area, so a detail's page takes the
sidebar's inset off its whole room too, and runs under the bars but never under
the sidebar - as far from its leading edge as the sidebar has come while it
slides. A frame report's safe area is that same one -
the page's, under its stack's bar as well as the status bar - so a view at its
page's top corner reads nothing from it.

## An arrangement's insets

An arrangement holding insets of its own stands in a container
(`UIKitArrangementController`) with their views around its controller's: the
window's root, a tab, a column and a sheet hold the container, and the stack's,
the tabs' or the split's controller is its child. UIKit works the child's safe
area out from where it stands, so a navigation bar under a banner no longer
reaches under the status bar and a tab bar over a player keeps clear of nothing.
The container holds its child from the moment it is made: a sidebar view's column
looks for a navigation controller in what it is given, stands the sidebar's button
on that one's bar, and lays a second bar over a container in which it finds none.
The container keeps clear of the keyboard at its foot as a page does, so an
inset there stands on it. What UIKit reads off the controller it holds - a
stack's navigation item, a tab's - is written on the container.

## The keyboard

A page stands clear of the keyboard docked at its screen's foot, as of the
screen's bars: its safe area's foot is the keyboard's top where that stands
higher ([the safe area](../../host/layout.md#the-safe-area)). UIKit tells
where the keyboard goes as it begins to move (`UIKitKeyboardPlace`, from
`keyboardWillChangeFrameNotification`): the frame it goes to, kept while it
reaches the screen's foot - one floating over the screen, or gone below it,
is none - and each page laid out again within the keyboard's own animation,
its duration and curve, so a bar at the foot rides on it. UIKit's keyboard
layout guide gives the same top, but a view reading it enrolls its window
with the scene's keyboard tracking for as long as the scene stands, past the
window leaving it, and a system guide cannot be taken off its view: every
window a scene ever showed would stay alive.

## A field shown nowhere

UIKit leaves the keyboard with a field or an editor hidden while it holds it
- its own visibility taken away, its tab replaced, its panel shown
nowhere - so the keyboard stays up over nothing to type in and nothing to
take it down. The host remembers the field UIKit said the user began typing
in, and after each pass of the main run loop, once Core Animation's commit
has laid the pass out (`RunLoopTurns`' `laidOut`), a field standing hidden
in its view or a view above it gives the keyboard up. Deciding after the
layout matters: the keyboard lays its followers out inside its own
notification, ahead of the turn, so a pass may hide a field before the change
that shows it again has landed - the later layout of the same pass shows it,
and it keeps the keyboard. A field fading out keeps it until it lands hidden.

## The bar

A page that stands in no stack - a window's, a sheet's, a tab's, a sidebar view's column's -
and a column's tabs are hosted in a navigation controller of the host's (`UIKitLonePage`), which
shows its bars as a stack's: the one UIKit makes for a column itself never shows the toolbar at the
page's foot. In a window or a tab the top bar appears for toolbar actions or search ([a page that
stands alone](../../host/pages.md#a-page-that-stands-alone)), in a sheet never; in a
column it stands as a stack's does, unless the page hides it. The bottom toolbar
appears when it holds items. Both can change while the page keeps its controller. A
navigation stack, tabs or a sidebar continues to present its own arrangement.

A page's bar is its navigation item: its title - a sidebar's page that says
no title names the application - and the actions the host layer composes along the page's path, each
group a `UIBarButtonItemGroup` of its own, so each keeps its own shared
background, the leading ones beside the way back, those beyond the bar in a
menu behind its last button - a picture on the bar, titled More, the word
UIKit's own menu of what a narrow bar has no room for and VoiceOver say of
it - whether it offers the way back, and its material and colors - a blur UIKit's
own effect in its thickness under its tint, glass the system's own bar
where the tree gives them, a gradient the picture UIKit takes for a bar's
background, drawn as large as the background stands - the bar's width, from
the top of its stack's view under the status bar to the bar's bottom edge,
a tab bar's whole size - and drawn again as the bar takes another width.
An action that destroys something is marked destructive in the menu
and tinted red on the bar. A bar button shows its picture or its words, never
both: one showing its words alone (`showsActionPicture`) takes an action of no
image on the bar, its title, and keeps its picture as an entry of the
overflow's menu. A setting is UIKit's two-state bar button
(`changesSelectionAsPrimaryAction`), selected while on, and checked
(`UIAction.state`) behind the overflow; the tree alone turns it. A clear bar is UIKit's transparent bar: nothing
under it and no line - an opaque bar of a clear color would draw its line
under nothing. A tabbed view's bar is its selected tab's page's, but for its
title: the page the window is named by ([the window's
chrome](../../host/pages.md#the-windows-chrome)) - tabs pushed onto a stack
by their own title, else by the page beneath - which names the window's
scene too. Every bar in the window is written again as the window is shown,
so a bar always says what its page says now.

UIKit's back button pops the stack its bar belongs to. On a stack at its root
in tabs another stack pushed, whose own bar is hidden, the bar's back button is
the outer stack's (`stackItsBarPops`), in the words the page under the tabs
gives it: the navigation item's `backAction`, of which UIKit makes its own back
button on a first page too, drawing the arrow itself. A bar in sight takes the
action's button only as its item shows its back button again, so the item hides
it as the action is written. A tab the More list shows keeps to the list's own
way back, on the list's bar over the stack's (`standsOnAMoreList`), and the
stack the tabs stand on hides its own Back over a plain page listed so
(`showsAListedTab`): the bars are written again as the list shows a tab or shows
it no more, by the user's choice or as the window turns narrow or wide
(`onListed`). More chosen again with a page still open on its list selects that
page's tab. The list offers nobody to edit its order: a tab is told by its
place among the application's, which each description says again.

A title stands where the page says (`TitlePosition`): in the bar's middle,
UIKit's navigator layout, or at its start, UIKit's browser layout
(`UINavigationItem.style`) - right after the way back, the actions at the
other edge. The conformance driver reads where the bar draws the title's
words, not the style it was given.

A bar's button holding a menu is a bar button with a menu: its tap opens it
where it is a `Menu`'s, else holding it does - UIKit's bar
offers no arrow part, so a split stands as held. The menu carries its
element's identifier, as an action does.

## The bar's search

UIKit can put the active search text field in a window while the search
bar itself has no window. The field identifies its keyboard owner and
the window that observes a simultaneous tap outside the search. That tap
resigns focus and dismisses an empty search. The native controller keeps
the query when there are words. A toolbar holder uses its magnifier as
Close while expanded, including after the keyboard goes away.

A page's search on its bar (`ToolbarSearchField`) is the search controller
its navigation item holds. The system moves a phone's search to its toolbar
unless it is told not to (`searchBarPlacementAllowsToolbarIntegration`), so
a search written on the top bar says no and stands there, and one written at the
foot says yes and stands among the toolbar's items as the item's own
`searchBarPlacementBarButtonItem`; `.integratedButton` stands one that always
collapses as its magnifier. On a toolbar the system stands no search in - an
iPad's at a page's foot, one in content - the element's search bar is a view of
the toolbar's (`UIKitBarSearchHolder`), folding by the host layer's rule
([a search with no room](../../host/pages.md#a-search-with-no-room)). UIKit
stands a toolbar's view as large as it asks and hides one that does not fit, so
the holder asks for the room the other items leave, measured as the toolbar's
own width is. The
element's view is the controller's search bar: a `UISearchController`
subclass hands UIKit the element's own `UISearchBar` as its bar. UIKit keeps
the bar with its controller, and a holder keeps the bar standing in it, so the
bar knows both weakly and the element keeps them
(`UIKitElement.searchController(of:)`, `holder(of:on:)`): the bar keeping either
would never be let go. A page that stops declaring the search lets the
controller go. A search moved to the page's other bar is another field there, whichever
way it moves ([a page's actions](../../host/pages.md#a-pages-actions)). The trap is one field for
both: a search controller stays the owner of a bar it once held, in whatever view the bar
stands since. It keeps the field without its capsule, which its own bar would draw; and as
the user types it hides the page's bar and takes the field into its own container. UIKit takes a second
controller in place of the one on a page in sight and shows it on neither bar, so a
pass lays the stack out with none between the two. It reads the placement as it takes a
search alone: one told to collapse, or no more, while its page stands is set anew the
same way. One that always collapses stands as its field while it holds words nobody is
editing - a query kept from the last visit, which the system's magnifier would hide -
and folds once they go (`UIKitBarSearchView.onRested`); as it is edited it is left as it
stands, a placement set anew taking the keyboard. A toolbar's search stands in one
bar button item while it stays on that toolbar (`UIKitBarSearchHolder.item`). UIKit
leaves the view of an item it already holds where it is as the items beside it are set
anew, and the field keeps the keyboard. In a new item each time the field left the window
for some passes, its keyboard with it, and nothing told when it stood there for good. The
search folds as its bar tells it before the bar's items are chosen
(`UIKitBottomToolbar.readySearch`): a search that opens as its bar composes it would have
the bar composed again from inside. An
iPad's foot is shown by a view of UIKit's own, its toolbar in no window, so the search
there is measured in the stack's. The page shows its own
results, so the controller covers nothing. What the user types reaches the bar's delegate and
lands on the state; the program's words are set on the bar, which tells its
delegate nothing of them.

When an iPad sidebar hides, its search can move to the detail's toolbar.
The column giving up the search updates first, so UIKit releases the
bar button item before the other column takes it. Showing the sidebar
reverses that order. A toolbar can finish laying out its previous items
after the transfer. Clear the old item's `customView` and give the new
toolbar its own item. Both moves preserve the field and its holder.

A search controller takes keyboard focus again just after
`didPresentSearchController` returns. If `unfocus()` arrives during
presentation, the bar releases its field on the next main actor turn
after that callback. A later focus request, the end of editing or
dismissal cancels the pending release.

Adding or removing a search under a visible title changes the page's safe
area. Commit both the navigation item and the navigation controller's
layout in UIKit's bar animation. Reversing it starts at the displayed
position. The initial layout, a navigation transition, a search integrated
into the bottom bar and a reduced-motion update need no additional motion.

## The bar at the foot

A page's actions for the bar at its foot (`.toolbar(.bottom)`) are its
`toolbarItems`, and its navigation controller shows its toolbar while the
page on top holds any - set as the move to a page starts, so the toolbar
comes and goes with its page. Tabs on a stack or in a column show their page's bars on the
controller they stand on, the page composing none of its own; a tab holding a stack
leaves them to that stack, and the tabs' controller shows none. Tabs in neither stand on
no bar, and each of their pages composes its own, on the navigation controller it stands on
in its tab or, where a phone lists it, in UIKit's More list. The groups stand apart by a fixed space of no
width, which UIKit draws as separate shared backgrounds; a flexible space
stands between the leading groups and the rest, and the overflow is a More
button at the end. The flexible space and the More button carry the same
`identifier` on every page, so UIKit carries them across a move as the same
items. An inset at a page's foot stands above the toolbar, as the safe
area UIKit gives the page already ends at it; one coming to stand inside an
animation stands at once ([an inset arriving](layout.md#an-inset-arriving)).

Words on a bar (`ToolbarLabel`) are a bar button holding a label - its
picture before its words in the footnote's size, in the bar's words' color
or the secondary one - off the shared background
(`hidesSharedBackground`), as status words stand on the bar itself; behind
the overflow they are an action nobody can choose.

## A toolbar standing in content

A plain bar sets `hidesSharedBackground` on its native items, including More.
Glass and automatic keep UIKit’s shared background. The items used for
measurement wear the same style, so changing the look also updates the
toolbar’s natural width.

A `Toolbar` is a `UIToolbar` of its own (`UIKitToolbarView`), holding the
items a page's foot is made of - built by the foot's own builder
(`UIKitBottomToolbar.items()`), made again only where they say something
else. A page's foot is its navigation controller's toolbar, which stands
nowhere but the foot; a view needs a bar it owns.

It is read in its element's direction. The bar's items stand in views of the
bar's own, which take a direction from the traits they inherit, never from
the bar's semantic content - so the bar's direction is a trait it overrides
(`traitOverrides.layoutDirection`), and read right to left its leading items
stand at the right.

It asks the width offered by UIKit's own bar height. Without a width it measures
the inline items in a hidden native toolbar in the same window, using the public
`UIBarButtonItem.frame(in:)` anchors of a single run packed against the leading
edge. Flexible space takes no natural width. Fixed spaces and the native edge room
count. The measurement items have no application handlers. Their width is cached
while the actions and traits stay the same. Holding nothing, the toolbar is hidden
by the host layer's rule. It wears
the material it is given by its appearance, painted at its own size so a
gradient is a picture as large as the bar, and the color of what stands on
it by its tint. A reader meets its buttons, each stepping as its kind does;
the bar takes no steps of its own.

## Pictures on the bars

A picture on a bar - an action's - stands 20 points tall, as a symbol stands
in the glass circle of a bar's button with room around it, and a tab's 25,
UIKit's own tab icon size, each as wide as its shape makes it
(`PictureArithmetic.glyph`); on a phone on its side, whose bars stand
lower, both stand 18 points tall (`landscapeImagePhone`). The picture keeps
its pixels and is drawn smaller: at its file's size it stands far taller
than the system's own pictures beside it. An icon is its SF Symbol
(`PlatformIcon.sfSymbol`), a template image the bar colors and sizes as it
does its own. A symbol can expose a `cgImage` even though its visible ink
occupies only part of the typeface. Scaling that bitmap by its height
enlarges short symbols such as the ellipsis. Keep the original symbol
for the regular and compact bars, tabs and pickers.

## A page's background

A page paints its background behind the whole screen it stands on, the bars
and the notch included: a color is its controller's view's, a gradient a
layer across that view under what the page shows, laid again as large as the
view stands after each layout, the window's background under it. A page that says none paints the window's - what the
window is made of under a page that paints nothing of its own, which a
UIKit window shows only through its pages: each controller's view is opaque
by convention - and with neither the system's background. The window's
background is the window's `backgroundColor`, so a page reads it as it
appears, and the window has every page under it paint again when its
background changes. A sidebar view's sidebar page that paints nothing stands
on the sidebar view's material for its place instead ([a sidebar's
material](../../host/pages.md#a-sidebars-material)) - over the detail, the
window's background when the sidebar view says none, the system's where the
window says none too - and
the sidebar view has its pages paint again as its room or its materials
change. A blur or glass behind a window shows its color
(`HostMaterial.painted`): iPadOS draws an application's window opaque.

## A navigation stack

A NavigationStack is UIKit's navigation controller over its pages, the top
one showing, and the bar hidden where the top page hides it. Pages joining on
top are pushed, the last arriving, and pages taken from the top are popped in
one move back, as UIKit does it, by the host layer's rule
([a path that changes](../../host/pages.md#a-path-that-changes)); any other
change, or one for a user who asked for less motion, shows without a move. The user taking pages away - the back button, the edge swipe, the
back button's menu - is told to the stack as how many stay, as the index of
its top; where the application keeps its pages, the stack stays as it is.
UIKit tells it once the move ends, so a render while the pages go still
describes them: the stack does not show them again, which would undo the
user's way back. A page comes in already wearing its bar: UIKit takes the
bar's look as the move starts, and a layout in the same turn - a sidebar
going away - can start it before the window's chrome is composed. A page
shown without a move - the top replaced by another - is laid out at once: a
move begun in the same turn, a sidebar going away, then carries it from its
place, where UIKit would lay it out within that move and grow it from nothing.

## Tabs

A TabView is UIKit's tab bar controller, each tab named by its page's
title and picture. Which tab shows is the host layer's rule: none selected
until the tree or the user selects one, a tab the tree asks for anew
selected, the user's selection standing where it is a tab there is. The
user's selection is told as the tab before and the tab now; one the program
makes is not.

Of more than five tabs a phone's UIKit shows four beside More, which lists the
others and whose own stack takes a tab's page off the navigation controller it stands on and gives it
back (`isLent`). A tab taken away while it stands on that list keeps the tab
bar controller as its parent, by a reference that owns nothing: let go after
the tab bar controller, it would write to what is gone. So the host ends the
parenthood itself, once the tab shown has settled - moving off the taken tab's
page is what hands it back. A tab the list shows as it is taken goes back
before the tabs change: UIKit drops the list whole as five tabs or fewer are
left, and what it showed would stay its child, on the screen. The list UIKit
makes as the tabs outgrow the bar again - more tabs, or an iPad's window made
wide and narrow - is another, told anew who hears it (`hearMoreList`).

## A sidebar view

A SidebarView is UIKit's sidebar view controller: its sidebar the first column,
its detail the second, a page standing alone in a column on a navigation
controller of the host's ([the bar](#the-bar)). It is never one column. In a narrow room - a phone, upright or on
its side - the sidebar slides over the detail from the leading edge, the
detail shaded behind it, opened by the sidebar button UIKit puts on the
detail's bar or a swipe from the edge and closed by a tap on the shade; in a
wide room it stands beside the detail. UIKit shows that button unless the
sidebar view offers none (`displayModeButtonVisibility` `.never`); the swipe
stays. The sidebar view says it is wide
whatever the room (`traitOverrides`), so UIKit never folds it into one
column, and each column says the room's own width, so the tabs, sheets and
bars inside stand as a phone's.

A sidebar the application paints ([a sidebar's
material](../../host/pages.md#a-sidebars-material)) stands apart from the
detail by a line of UIKit's separator color, one point down its column's
edge, the host's own: it stands on UIKit's sidebar material like the
platform's own sidebar, which UIKit parts by no line. UIKit's plain column
(`primaryBackgroundStyle` `.none`) would part them by its own, but the detail
of a plain column takes its new width at once as the sidebar shows or hides,
where under the sidebar material it slides with it. A blur or glass for the sidebar's
place is UIKit's own effect under what the sidebar page shows - a blur's tint
washed over it, glass tinted in itself - beside the detail and over it alike;
a color is the page's own background.

Whether the sidebar shows is the display mode the host prefers: over or beside
the detail while the tree asks for it, the detail alone while not. The tree's
move is UIKit's own (`show`/`hide` of the sidebar's column), which moves the
columns together with a page pushed in the same turn; an animation of the
host's own would lay the page's first frame out inside it and grow it from
nothing. The sidebar showing or hiding on screen is heard as the display mode
changes, whoever moved it; the program's own move and the host's adapting to a
new room are not told back. The traps: sliding over the detail, UIKit tells no
column shown or hidden (`willShow`/`willHide` stay silent for the sidebar);
entering its window it settles a display mode of its own before the first
layout, which is no user's move; and its sidebar button item is handed out
bare - the one on the bar is UIKit's own.

Beside a wide detail the detail's column spans the whole room under the
sidebar and never moves, and UIKit gives its page the safe area of where the
sidebar is going at once. So the detail's shown pages follow the slide
themselves ([a sidebar sliding](../../host/motion.md#a-sidebar-sliding)): as
the display mode changes, a `SidebarSlide` follows UIKit's own spring - its
time, never slowed - and each frame stands every shown page's content as far
from its leading edge as the sidebar has come, in place of the safe area's
inset; resting, the page takes its safe area again. As the slide sets out -
at once, as UIKit lays the detail out in the safe area of where the sidebar
goes before the slide's first frame - the pages stand where the sidebar
stands, and each is laid out once in its room at rest, its leading edge at
the safe area's inset UIKit gives then, to bind its texts there. The
sidebar's column
moves under UIKit's presentation modifiers, with no animation to read, so a
page following where the column is drawn stands a frame behind it: the
slide follows the spring, not the column.

## Sheets

A stack in a sheet brings its navigation bar, whose pages offer UIKit's close
button at the trailing edge (`UIBarButtonItem` `.close`) unless a page says it
offers none.

The pages a window's views present are UIKit's form sheets - a card in the
middle of a wide screen, rising from the bottom of a narrow one; a page sheet
would stand over nearly the whole of an iPad's screen. A sheet asks UIKit for
its page's size ([a sheet's size](../../host/pages.md#a-sheets-size)) by its
`preferredContentSize` - at least 320 x 180, within the window less 32 points
a side - which a wide screen keeps and a narrow one passes over; a page asking
none asks nothing, and stands at UIKit's own size. UIKit stands a sheet 20 points
taller than it was asked, which its round corners take a part of; a bar at the page's
foot takes that room, so the size asked for holds the bar and what the corners take at the
top (`UIKitLonePage.footHeight`). UIKit says the corners' inset once the sheet stands,
so the size is asked again then, once: the room they take is kept as it grows, as each new
size lays the page out for a moment without them. A sheet's page stands on
its window's background as every page does ([a page's
ground](../../host/pages.md#a-pages-ground)). Each is presented over the one
before once that one stands - UIKit presents over a controller only then -
and all of them only once the window stands on screen: a sheet presented
before, UIKit takes away again at once and tells as the user's. Which stay
and which go is the host layer's rule ([sheets](../../host/pages.md#sheets),
`SheetChange`): those standing as asked, counted from the bottom, stay; the
rest go from the top. Nor does UIKit present over a controller whose sheet
is still coming or going: it drops the request and says nothing, and the
window would hold a sheet never shown. So while a sheet the
window presented or took away still moves, what is asked waits - the latest
asking - and comes as that movement ends. The user swiping the top sheet down
is the window's way back, false written onto its state. UIKit does not always
tell the presentation's delegate: on an iPad, form sheets over one another
swiped down one by one tell only every other one. So each sheet tells the root
as it leaves the screen (`UIKitSheetStanding`), and the root holds its sheets
against UIKit's own: from the first being taken away or gone, each over it is
the user's; a window that leaves tells
nobody of its sheets, which leave with it. A window whose scene iOS lets go of
and brings back takes nothing UIKit kept presented over its root - UIKit takes
that away in its own time, dropping what is presented over it meanwhile - so
the root takes it away first and presents what is asked for anew; a movement
that began in the window gone ends there and does nothing.

## A sheet's overlays

The window's overlays are laid in its root's view over the window's pages
within the safe area, the first lowest, and a touch beside what one holds
reaches the page under it; every sheet UIKit presents stands over them. What
a sheet's own page declares stands in a layer of the sheet's
(`UIKitOverlayView`): a view over the presented controller's view within its
safe area, brought to the front each time it is laid - over the page and
its insets - and under a sheet presented
over it. A page pushed in a sheet's stack changes what the sheet lays, so the
layer is laid again over it. A touch on the layer beside what it holds goes
on to the sheet, and a sheet gone takes its layer with it.

## What passes over the sheets

A question, a file dialog and a preview pass over what the window shows, and
UIKit presents one thing over a controller at a time: a question asked in the
turn a sheet is asked for would be dropped, or would stop every sheet after it.
So the window's root presents everything (`UIKitRootViewController.pass`):
what passes waits until no sheet moves, then stands over the top sheet -
centered, where it stands as a popover with nothing to point at - and the
sheets asked for while it stands wait until it has gone. It goes with its
answer (`passed`): UIKit's own dismissal is let finish, else the root
dismisses it, and then what waited comes - the sheets first, then the next
thing passing.

A scene iOS let go of and brought back shows again what had no answer yet, and
every sheet asked for, those still to come over one on its way among them
(`requested`). UIKit
takes what stood away itself, by a transition of its own that goes on past the
completion of the host's `dismiss`, so the host presents once that one has
ended. UIKit makes a popover's presentation controller anew for each
presentation, and stops the application where one has nothing to stand by, so
its anchor and its delegate are written before every one (`pass`'s `dress`),
never as the controller is made.

## A popover

A view's popover is a controller presented in UIKit's popover style from
its anchor's view, sized to what it holds - a popover on a phone too. What it
holds stands in the popover's safe area by the rule every room keeps ([the
safe area](../../host/layout.md#the-safe-area)): iOS 26 lays the controller's
view under the arrow and says so by its safe area, iOS 27 moves the view clear
of the arrow itself. It passes over what the window shows like everything else that
passes ([what passes over the sheets](#what-passes-over-the-sheets)), so it
waits for a sheet in motion. A tap beside it or a swipe reaches its
delegate, which tells the host.

## Menus

A menu is UIKit's, built from the host layer's walk of its entries: an
action for each item, which tells its element when the user chooses it, a
submenu for each menu, and the entries between two separators a group of
their own, as UIKit parts a menu. UIKit holds no menu out of reach itself: a
menu out of reach holds each of its entries out of reach.

A view's context menu is UIKit's context menu interaction, which asks for
the menu as the user holds the view; it is built then from what the tree says
now. The menus the page the user sees composes (`chromeMenus`) are the
application's main menu - on an iPad its menu bar. One whose identity is a
standard menu stands as a section at the end of UIKit's own menu of that
identity (`UIMenu.Identifier.file`), one UIKit keeps none of where UIKit's
would stand - View after Edit, Help after Window - and any other before
Window. UIKit changes no built menu in place, so the main menu is built again
whenever they show something else - a word, a check, a destructive mark, a
picture, a shortcut - or an entry answers another element, as the host layer
says them (`MenuEntry.Said`): every action carries its element's identifier
(`actionIdentifier`), which UIKit keeps in the copies it makes, so a page's
Save standing in the window's place with the same words still rebuilds it.

On iPhone the same composed menus form the last section in the top
bar's overflow. A standalone page shows a top bar for its menus even
when it declares no toolbar actions. The system keeps the keyboard
commands. On iPad the system menu bar presents the menus itself.
Toolbar symbols use template rendering so a command moved into the
system overflow follows the menu's foreground color.

A picker's group is an inline `UIMenu` of single selection, an action for each
row, its state on for the selected one. A heading titles its section's inline
`UIMenu`, which a context or a button's menu shows over the section; the
iPad's menu bar draws no inline menu's title, so there the section stands
parted by its line alone.
