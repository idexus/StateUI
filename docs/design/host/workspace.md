# Workspaces on the host

A `SplitWorkspace` presents a `SplitLayout` on one element. The element lays
out a logical tree of regions, branches and groups, but its children never
follow that tree: every panel, header, content and divider is a direct child
of the element. [Layout](layout.md) describes the arithmetic a
split view shares with it; [the model](../core/workspace.md) describes the
tree edits.

## One element, many places

```text
  SplitLayout (value)          regions, branches, groups, openings, sizes
          |
          v
  SplitWorkspace.body          one SplitWorkspace element and its places:
          |                      frame(group)  content(tab)  header(group)
          |                      divider(branch, after child)
          v
  Differ.describeWorkspace     names each place by its element ID and writes
          |                    the element's `arrangement`
          v
  SplitPresentation            lays the tree out with SplitWorkspaceArithmetic
          |                    and hands each child its frame
          v
  the host's split view        stands each place and divider where it is told
```

Each child is identified by a `SplitPlace` value, so the differ matches it
under the same parent whatever the tree does - a tab's content by its opening
and its item, so another item under the same number, in a layout made anew,
is other content and inherits nothing. Their order is fixed by identity, not
by the tree: frames by group ID, contents in opening order, headers by group
ID, then dividers by branch and the child before them. A move or another
selected tab changes the `arrangement` and not the list; a new group adds its
frame and header, and a tab's first selection its content, around the places
that stand - the native control in a standing content place keeps its parent. The arrangement is structural: it names the tree's nodes, each slot's
declared length, bounds and adjustment, and the element IDs of each group's
places and each branch's dividers. Node IDs cross the boundary as two 32-bit
halves.

A tab's content is made the first time the tab is selected and stays on the
element until the opening closes (`SplitWorkspaceMemory`). Content that the
arrangement does not show has no frame; the host hides it, so it takes no
input and no part in measurement.

## Measuring the tree

`SplitWorkspaceArithmetic` measures from the leaves. A group needs its header's
height, the workspace's header spacing (`SplitWorkspaceContract.headerSpacing`,
none unless set) and its panel's insets; a branch needs the sum of its children's
minimums along its axis, its dividers included - each the workspace's
`DividedElementContract.dividerThickness`, read from the owner as a split
view's is - and the largest across it. Unless set, a workspace's room is the
one its host states its platform leaves around a floating panel
(`HostBoundary.setPanelInset`, AppKit's 8 from macOS's sidebar) in every look,
else 8, or the dots' 4: `DividedElementContract.defaultThickness` answers the
differ and the host layer alike, so neither keeps a default of its own. The dividers themselves are
not places of the workspace's description: the differ lays them after its
places, as it lays a split view's, with the thickness its own value or its
style gives and the state driving it, so each divider's drawing is clipped to
that room and a bound thickness moves the dividers with no place described
again.
An automatic slot asks for its subtree's natural size: a group's header and
content, a branch's children. A fixed slot asks for its length, whatever its
content's, as the sizing gives it - one slot (`SplitSlot`) read alike in
measuring and placing. Each branch then divides its rectangle with the
same `SplitSizing` a split view uses, and each group stands its header,
measured at the panel's width, over its content, the header spacing between
them - given up first where the panel is shorter than its header and the
spacing, so the content never stands above the panel's foot. The spacing is
a channel-driven member: a binding moves every content without describing a
panel again, and the carry's candidate arrangement is measured with it. Right-to-left reading
mirrors each row within its own rectangle. Where the minimums of several
groups exceed the room, the room is narrow ([a narrow room](#a-narrow-room));
a single group keeps its minimums and reports the larger extent. A slot's
bounds are lengths along its branch: across the branch only its content's
minimum counts.

## A header's tabs

A header stands its tabs from its start and its `…` menu at its end. Every
tab stands where all of them fit in the room the menu leaves; else one
button of them stands in their place - the shown tab's name and picture,
choosing among every tab - at its own width where that fits, never
narrowed: a platform's button given less than its words breaks them over
lines; else neither stands, and the menu stands as its twin that lists the
tabs first. The plain menu lists none:
what the header shows is never named twice. The tools stand only beside
every tab, where they fit too, and the menu is their overflow
(`SplitGroupMenu.overflowEntries`), a section of the menu's own - the menu
stands its sections in order, the tabs, the tools, the split, opening apart
and moving, closing, a line between two holding entries and nowhere else
(`SplitGroupMenu.lined`), so a tool given up to the menu reads apart from the
group's commands; each command shows its picture, and a tab's entry is the one
the button of the tabs offers (`SplitTabPicker.entries`): a button its command; one holding a menu a
submenu under its words - its own action first where its click is its own, a
line, then its menu's entries - or its command alone where the menu holds
nothing, as a bar's button behind its overflow (`ButtonMenu.inOverflow`); a
toggle a checked entry (`MenuToggle(mirroring:)`); a link its command opening its
address (`MenuItem(mirroring:)`, `Link.entry(of:on:)`). A tool reaches the menu as
its node, so the entry takes the toggle's state from the tie its node holds:
it reads the state as it is described - a menu is walked from the tree, never
a channel of its own - and a choice writes it through the tie
(`StateAttachment.write`) before the toggle's handlers hear it; a tie it could
neither read nor write keeps it out. What names a tool and its entries - an id,
a shortcut, a name for automation - stays theirs where they stand.
As the room narrows the header gives up its tools, then its tabs for their
button, then the button for the twin - in that order, never back; the
decision is `SplitTabStrip.form`, the host layer's, the menus and the button
places of the core, which every host places as any other. A tab stands to
be carried only where every tab does: beside the button, the `…` menu's
Move tab to carries it, and the strip under the button still carries the
whole group and takes a drop at its end.

## Adjusting a branch

A divider belongs to one branch. A drag previews the branch's sizing in the
host and writes nothing. Letting go sends one `SplitBranchAdjustment`: the
branch, its children as they stood, and each adjusted slot with the length
it was declared with. The workspace applies it to the layout with one edit,
which writes the binding once; a branch whose children or declarations have
changed refuses it and writes nothing. The host shows the committed sizing
while the write is on its way and takes the arrangement's again once the
commit's handler has run (`dispatch(_:payload:ended:)`): at once where it left
no render owed - a refusal, by the layout or the binding's owner - else from
the patch that render applies, so a write the user's transaction holds never
steps back before it lands. Inside the host layer a slot's sizing
key is its node's whole number, which a 32-bit `Int` could not hold; at the
boundary it is always a `SplitNodeID`.

## Carrying a tab

The hand carries a tab from its place in a header, or a whole group from the
header's strip; where a group's tabs do not fit and one button stands for
them, that button carries the tab it shows. The tab's own view asks for the
drag; the host hands the drag to the workspace's presentation, which knows the
tab and its group from the arrangement.

The drag is the platform's own drag and drop, so the tab's picture follows the
pointer or the finger - on a touch screen after a long press, as every drag
between views starts there. `MountedElement.isCarriedByWorkspace` names the
parts it applies to: a workspace's child that hears drags, but for a divider,
which resizes. A host gives such a part no drag of its own press; its native
session carries the part's kind alone - nothing an editor it passes over takes,
and a field that takes every drag refuses that kind (Android's) - and only the
part's own workspace surface takes it, in the same window.
The host tells the session's way as a press dragged - begun where the part was
pressed, how far it has come in the window, let go where the surface took it or
cancelled anywhere else - so the carry below reads one road on every host. A
source that hears its own movement (AppKit, UIKit) tells it; elsewhere the
surface's target tells where the part stands over it (GTK, WinUI, Android, the
Web). Design of each: the platform's input note, a drag between views. `SplitWorkspaceDrop` names the destination under the hand: a
divider between two panels of a region, a position before a tab over a header, a panel's
edge within a quarter of its size, or its middle. A divider between regions
(`SplitWorkspaceBranch.isBetweenRegions`) takes no drop, so it never hides the
panel edges beside it. Right-to-left reading swaps the start and end edges.

The host tells the workspace only a change of destination. The workspace runs
`move` on a copy of its layout, the same edit a drop makes, and answers with
the tree that edit would leave, the group that would hold the carried
content - the active one after the drop - and the maximizations that would
stand. The host lays that tree out with the same arithmetic, a narrow room
and a maximized group included, and stands the preview place on that group's
panel, so the preview is the outcome. A divider the drop would insert at is
told it is the drop target (`SplitDividerContext.isDropTarget`). A
destination the layout refuses, such as a tool over the editors, or one that
would change nothing, has no preview. Letting go sends the destination once;
the workspace makes the edit with one write, or none where it is refused. The
list of children does not change while the hand carries: only the
arrangement does, after the drop.

## Two arrangements

The room picks the arrangement: wider than tall shows the landscape tree,
taller than wide the portrait tree, and a square keeps the one shown. Where
the room wants the other tree, the presentation asks the workspace once
(`variantChanged`), which shows it with one measurement write; later frames
on the same side of the line ask nothing. Before its first arrangement, a
room wanting the other tree places nothing, so the first look is already the
right one. The places of openings the new tree leaves out stay mounted and
hidden.

An on-screen keyboard is a passing cover, no part of the room's proportion:
while one stands, the arrangement shown stays, though the room it leaves is
wider than tall, and once it goes the room picks again. The host says only
whether one stands (`onScreenKeyboardStands`) - UIKit's docked at the screen's
foot, Android's input method, a phone browser's - and a desktop's never does.
A tap into a field so keeps its panel in the tree it was tapped in.

## Places on the way

The places are children of one layout, so the layout's motion moves them
([layout motion](motion.md#layout-motion)). An edit reaches the element as a
new arrangement, and every shown place travels from where it stands: a
maximized group grows out of its slot, a docked tab's content goes from its
old panel to its new one, and a second edit bends the way from where it has
reached. A room that moves - a window resized, a screen turned - starts no
way of its own; the places follow the room. A place the arrangement hides
stops where it stood and takes the place it is shown at next at once: a tab
selected again, or shown in another panel, appears there instead of flying
from where it was last seen.

## A narrow room

A room short of the minimums of its groups shows one group alone: the active
one, else the first, across the whole room. The other places stand nowhere,
with no divider, and the picker stands at the start of the shown group's
header strip, its tabs after it; it names every group by its region and the
tab it shows, empty groups too, and choosing one activates it with one write.
The decision is the host's, taken from the room on each pass after the
arrangement for the room's proportion is chosen and before any maximization:
the layout is not edited, so a room that widens again shows every group as
the tree places them. A tree of one group has nothing to choose between and is
never narrow, and a room not measured yet - no width or no height - is none.

## Content under a header

A panel's header stands over the top of its content's safe area, as a page's
bar stands over a page's. A tab's content that ignores the top
(`.ignoresSafeArea(.top)` on the content its author wrote) stands from the
panel's top, the whole panel's height, under its header; its scroller keeps
the header and the room under it clear, so its first rows scroll out from
under them (`SplitWorkspacePlacement.clearances`). Content saying nothing
stands under its header, keeping nothing clear, as it always has. The
header is StateUI's own composition, so the rule is the same on every host,
whether or not a host's own bars stand over its pages
(`SplitPresentation.underHeader`, `SplitWorkspaceArithmetic.places`).

The trap is the place's wrapper: a tab's content stands in a clipping stack
of the workspace's own, so what the author said is read from the wrapper's
one child, not from the place.

Each host hands each content's scroller - the ScrollView or ItemsView it
holds alone - what it keeps clear once the panes are placed
(`SplitPresentation.takeClearances`). A scroller that kept something clear
and is no longer a content's scroller is handed nothing once, so no padding
outlives the content that asked for it. A page never finds its scroller
inside a workspace: the workspace holds its headers beside its contents, and
a page seeks its scroller only through views holding one
(`MountedElement.pageScroller`), so the page's bars and a panel's header
never both pad one scroller. As a content's edges
change, the workspace it stands in places it again
(`MountedElement.headerWorkspace`) - a toolkit that measures again only what
changed size would otherwise leave the room where it stood.

How each toolkit keeps the depth clear:

| Host | ScrollView | ItemsView |
| --- | --- | --- |
| AppKit | content insets | content insets |
| UIKit | content inset | content inset |
| Android Views | its document's padding | the recycler's padding, its items kept where they stood (`StateUIItemsView.pad`) |
| WinUI 3 | its document's padding | `Padding`, which the template gives its repeater inside the scroller |
| GTK 4 | its document's padding | a CSS padding, its rows drawn on through it |
| Web | padding and scroll padding | padding and scroll padding |

A document's padding is the author's padding with the depth added
(`SafeAreaArithmetic.padding`), so neither replaces the other.

Over the content and under the header stands the header's ground, a place of
its own (`SplitPlace.headerGround`, `SplitWorkspaceGroup.ground`): the
arithmetic gives it the strip and the room under it - as deep as what the
content keeps clear - only while the content reaches under its header, and no
place otherwise, so the host hides it. Its look is `.panelHeader`'s
([styles](../views/styles.md)). It takes a press on it: nothing of the content
passing under it reaches one.

At the ground's foot stands the header's edge (`SplitPlace.headerEdge`), a
line in the panel's outline color, while the content's rows pass under the
header - the same rule a page's bar shows its edge by (`ToolbarEdge.covers`):
content scrolling none always, a scroller once it stands past its start. A host
gives the presentation how it reads a scroller's standing
(`SplitPresentation.scrollerStanding`) and hands each scroller, with its
clearance, a follower its moves call (`handClearances`): the follower reads
its own scroller alone, and the panels are laid out again only as that
scroller's edge turns, never on every move.

## The group worked in

The keyboard's focus coming into a group's content - its shown tab's, or
what an empty group shows - activates that group with one write, as
selecting its tab does: the user works there, so a narrow room shows the
panel being typed in. The rule is the presentation's
(`SplitPresentation.focusMoved`); a host says only that the focus moved
somewhere and whether a view holds it, itself or a view in it. UIKit and
AppKit tell it in the pass that reports focus to every element; Android from
the window's global focus change, GTK from the window's focus widget, WinUI
from the thread's `FocusManager`, the browser from the page's `focusin`.

Only a change of the group holding the focus counts: the focus told again
where it stood - a window coming back to the front - undoes no choice the
user or the program made since, and the focus leaving, or standing in the
active group, writes nothing. The workspace hears it at once, not on a later
turn, so a layout pass the keyboard forces before the turn is followed by one
that shows the group in the same frame. The activation reveals the group, as
any does; a maximization of the group itself stays.
