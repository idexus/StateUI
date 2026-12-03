# Workspace tree edits

The region tree is fixed by the preset. Each region holds a separately editable
root. A branch owns an ordered list of child node IDs. A group owns the ordered
IDs of its tabs and their selection. The layout owns the application items in
opening order, keyed by tab ID. This lets two tabs show the same document, and
keeps the document's identity independent of its position in a group.

## An atomic edit

`SplitLayout` edits a local copy. Source, destination, domain, ancestry and any
named insertion boundary are checked against the current tree. An existing
node is detached by ID. If this collapses the branch named by a destination,
the surviving child takes its place. A region-edge destination is resolved
against the remaining root. The derived `SplitIndex` reflects the candidate
being edited, including a tree that has just been normalized.

Reordering siblings preserves the branch, its child IDs and their slot lengths.
Wrapping a target in a new branch transfers its outer slot to the wrapper. Its
new inner slots begin with equal shares. Inserting a sibling beside a weighted
target gives the newcomer half its share. Inserting at a boundary takes one
quarter from each weighted neighbor. Fixed and automatic neighbors keep their
declared lengths. Closing a branch removes its openings together. Promoting
the last child of a branch preserves that child's ID and adopts the former
branch's slot. The last group in an emptied region provides a drop destination.

A successful edit installs the complete candidate and advances its revision
once. Rejection discards the candidate, including any ID it reserved. An edit
already satisfied preserves selection and activation as well as topology.
When an active group leaves, its replacement comes from the nearest surviving
group in that region's previous order, favoring the successor at equal distance.
Activating a tool preserves the document domain's last active group.

## Maximizing

`maximize` records a pair: what was asked for - a node, or a tab standing for
the group that selects it - and the scope it fills, its nearest ancestor
marked `.maximizationScope()`. The walk starts at the parent and goes up
through the group tree into the region arrangement; where nothing is marked,
the scope is the whole workspace. The list keeps the order requests came in.
A new request replaces every entry whose scope overlaps its own - the same
scope, one inside the other, or the whole workspace - so scopes apart keep
one maximization each. Asking again for what stands maximized, or restoring
what stands in place, changes nothing and writes nothing.

Every edit normalizes the list as it commits: an entry whose target left, or
whose nearest scope is another one now, ends; where two scopes came to
overlap, the later request stays. An edit that activates a group reveals it:
an entry covering that group ends, while one in a scope apart stays. A tab
entry follows its tab, so a successor chosen when a tab leaves never
inherits the maximization.

Escape is the workspace's key only while something is maximized: it returns
the maximization holding the active group, else the last one asked for, with
one write; the view holding the keyboard keeps it.

The layout says what fills which scope; the host projects it. It lays out
the tree for the current room first, then stands each target in its scope's
rectangle and hides what that covers, so a restore returns to the slot the
current room gives, never to a remembered rectangle. A scope is wherever it
stands: the root, a region's slot or the tree in it; a sole region's slot,
which the tree the host gets leaves out, is named by its tree's top.

## Two arrangements

`SplitLayout(openings:landscape:portrait:)` makes each opening once and
builds two trees over them, one allocator naming the nodes of both. A region
key names the same region in both trees, with its title and domain; a group
or branch belongs to one tree. The tree shown holds the fields an edit reads;
the other stands aside (`SplitVariantTree`), and `show` exchanges them.
Showing the other tree is no edit: the revision stays, and the write that
records it is a measurement.

An opening belongs to the pool. Closing it removes its place in both trees
in one edit; `unplace` takes it out of the tree shown only, and `move` places
it again. An opening made in the tree shown - `open`, a bookmark's - stands in
the other tree's same region too, selected in that region's active group, so
a turn of the device shows what was just opened; where the other tree has no
such region it stays aside there. Every other edit works on the tree shown.

A tab's maximization goes along to the other tree where the tab stands
selected there under the corresponding scope - the same region, or the whole
workspace in both. A node's maximization has no counterpart in another tree
and ends, as does one whose tab the other tree leaves out or does not select.
Ending a maximization closes nothing.

## An archive

`archive()` keeps what makes the window come back as itself: the openings in
the order they were opened, each with its item and the key its declaration
gave it, the keys of declared openings since closed, and each arrangement's
groups, selections, sizes and shares, the group the user worked in last and
the last one of each domain. Its regions are named by their keys, and a size
the user gave a region or a branch between regions by the keys of the regions
it holds, in their order. It keeps no maximization and not the arrangement
shown, which are this session's and the room's.

`unarchive(_:)` checks everything before it installs anything: the version,
every reference, each opening placed at most once in an arrangement, every
item in a region of its domain, every size one a declaration and a divider
can make (`SplitLayoutSize.flaw`, the rule a declaration traps on), a size on
every child of a branch, at most 64 levels in a tree, and every number at
most `Int64.max`, so a later edit always stands on what it installed. An
archive that does not fit throws and changes nothing.

It installs onto the layout's own declaration. A region the archive names gets
the archived groups, with their numbers unless another tree holds a number
already; a region the archive does not name - one a newer declaration added -
keeps its declared groups, holding only the openings the archive still has
under their keys, each in a region of its domain. The regions and the
branches between them drop every adjustment and take the archived ones where
the declaration holds the same regions in the same order at the same declared
length; a length declared otherwise since keeps no adjustment made for the
old one. A key the archive closed stays closed however the declaration names
it, and a new default opening is the application's to make. The allocators
continue past every number the archive gave, so no tab or group number comes
back.

No edit nests a region's tree more than 64 levels deep - a split, an opening,
a move or a bookmark that would throws `tooDeep` - and none gives a tab or
group number past `Int64.max`, which throws `exhausted`; neither changes
anything, so every layout an edit makes comes back from its archive as
itself, which a seeded run of edits of every kind holds after each one.

## A layout kept

A layout is `Codable`, and its coded form is its archive: the text holds no
declaration. Read back, it is a layout awaiting its declaration - its archive
and nothing else - and it lands over the declaration of the state it reaches,
on every road into a state: a store's landing as the state is made or as the
host's reader comes, a scene's alike, and a write the program makes (the
storage's laying, [kept state](state.md#kept-state)). There it is taken back
as `unarchive(_:)` takes an archive: each region it names gets its groups, an
opening declared under a key it closed stays closed; one that does not fit
leaves the standing layout. Under `persistentKey:` a layout is kept as text;
text of another version, or no layout at all, leaves the one declared.

A copy of the standing layout written back - `layout = kept`, the layout as it
stood before - keeps every number the standing one gave, as an archive taken
back does: a close asked of a tab opened since, answered after the copy was
put back, finds no other tab under its number. Any other layout written is
itself, so each edit the workspace writes back costs nothing more. A layout
read back and shown by a workspace with no state to land in shows nothing,
and the library says so.

## A close asked

Every close the user asks for - a tab or a panel from its `…` menu - goes
through one door: the workspace takes a ticket of what the close covers now
(the layout's instance, the arrangement shown, the source, the group a tab
stands in, the tabs it would close) and, where the application answers closes,
asks it with a `SplitCloseRequest` and waits. Nothing closes while it waits. A
yes closes only what still stands as the ticket says - the same layout
instance, the tab in the same group, the group holding the same tabs - in the
arrangement it was asked in, with one write: a turn of the device meanwhile
shows the other arrangement, which stays shown, and closes the same tabs; a
workspace taken away meanwhile takes its close with it, as removal revokes
what an element began. A tab
moved, a group grown or a layout made again or unarchived meanwhile closes
nothing, and a no keeps everything. With no answer given, the user's close
closes at once. A program's own `close` is a decision already taken and asks
nothing.

A layout's instance is given as a declaration makes it or `unarchive` takes an
archive back, and every copy an edit works on keeps it. It is no part of the
layout's value: two layouts are equal whatever instance each is.

## Opening elsewhere

A layout is the boundary of `move`; past it, an address opens what a tab or a
panel shows, a copy of the presentation, never the tab itself. The address is
made as the `…` menu is, from the selection as it stands, and the menu offers
Open separately only where one exists - a selection the application gives no
address keeps its tabs local. Choosing it hands the address to the platform
(`ApplicationSession.launch`); whatever the platform answers - opened, refused,
already open - the source layout, its numbers and its unsaved words stay as
they are. The receiving window makes openings of its own.

## A bookmark

An address names a resource the application owns; `SplitBookmark` is how a
group or groups travel in one. A selection's `bookmark(mapping:)` names each
tab by the application's resource for its item and keeps the shape: each
group's resources in their order and the position of the one it shows, the
axes between groups, each one's size along its branch and each branch's share
of the room its adjusted parts leave. It holds no tab or group number, no focus and
no item; a selection holding no tab, or a tab given no resource, has none. A
bookmark of one group holding one tab is `singleResource`, so an application
can spell that address as the bare key.

Its coding is checked as it is read - the version, each group showing one of
its resources or none when it holds none, each branch an axis, at least two
parts and a share no less than nothing, every size one a declaration and a
divider can make, at most 64 levels, at least one resource - so a bookmark
that exists can stand in a layout. `json` writes it with its members in one order,
equal bookmarks one text, and `init?(json:)` reads any spelling, so two
spellings of a link are one value; reading needs no Foundation, and text
nested past any value reads as nothing.

`open(_:in:resolving:)` resolves every resource and checks every item against
the region's domain before it changes anything; a resource with no item or an
item of another domain throws, and the layout stays as it was. Then one write
makes a new tab for each resource with the window's own numbers, in place of
the region's one empty group or beside the groups it holds, toward their end.

## Publishing the result

The binding operation edits a local value and writes only when the revision
changes. A program write uses the normal state path. A user edit lands at the
owner, including when a binding identifies a field or collection element.
Rejection by the model or the owner's write guard produces no partial edit.
The layout is structural state. Motion belongs to the presentation of its
parts. [Public examples](../../interface/workspace-layout.md)
