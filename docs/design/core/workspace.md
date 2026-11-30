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

## Publishing the result

The binding operation edits a local value and writes only when the revision
changes. A program write uses the normal state path. A user edit lands at the
owner, including when a binding identifies a field or collection element.
Rejection by the model or the owner's write guard produces no partial edit.
The layout is structural state. Motion belongs to the presentation of its
parts. [Public examples](../../interface/workspace-layout.md)
