# Invalidation

A write to a state rebuilds exactly the closures that read it. The fallback -
run the application's closure in full and diff the result - is always correct,
but for a large tree it builds every page so one label can change. The clean
walk needs two facts recorded as they happen.

## Two facts

```text
  reads     while a body or a container's content is built, every state it
            reads is recorded against THAT element (ReadScope, Core/Render)
  changes   every write names the state it wrote (Renderer.stateChanged)

  next render:  element.reads ∩ changed  ≠ ∅   ->  build that element again
                otherwise                        ->  carry it, walk its children
```

The identity in both is the storage, not the box. A `@State` box is rebuilt
with its view on every render and adopts its predecessor's storage, so the
storage is the one object that means "this piece of state" across renders. A
`@State` in a class has a storage of its own the same way, and a `Ticker` is
its own.

## The reader is the closure that read

A read lands on the innermost open read scope. The differ opens one around
each build it runs - a composed view's body, or a bare container's content -
and a body constructs its children's placeholders, never their bodies. So the
reader of a state is the closure that read it: the innermost container whose
content did, or the body itself. Nothing outside that closure is built again
for it.

The scopes are a stack, although builds do not nest across elements in a
render, because a structural expansion in a test builds everything eagerly.

## An element reads what it was handed

A member handed a state whose value the library translates to the
host's shape - a picker's place in its list, a tab's index, a list's selected
identities, a stack's pages, a sheet's page - does not read it while the body
writing the member builds. It leaves a closure on the element's node
(`readsWhenDescribed`), and the differ runs it as it describes that element,
in the element's own scope, as it picks a themed value. The element is the
state's reader: a write describes the element alone again, from its
placeholder, and the body that handed the state over is not built. Handing a
state over never makes a body its reader; reading it does.

## A part read

A read through a part's binding while a build records - a child reading its
`@Binding var title`, `$draft.title.wrappedValue` in a body - records the
part's source, not the owner (`LentPart.read`): the reader is built again
when that part changes and not when another part of the record does. The
owner's write reaches it through the source, which is written only where the
part differs ([a part's source](state.md#a-parts-source)). `draft.title`,
read off the `@State`, is a read of the whole record, as Swift hands it. With
no scope open a part's read makes no source and records nothing.

## Reads outside a build

`ReadScope.note` runs on every read of every state, almost all of them from
handlers with no scope open, so its first step is the empty check on the
stack of open scopes and nothing more. Every read is the UI thread's, as every
build is, so the stack a read finds is the one the render opened.

## Erring toward rebuilding

Every piece of the bookkeeping errs toward building too much, never toward
skipping: a recycled `ObjectIdentifier`, a state read in a branch the body did
not take this time. Each can
only add a dependency or a change that was not strictly needed, and the cost is
a subtree built and diffed for nothing. A dependency missed would be a frozen
interface. Writes therefore always land, and anything that cannot name what
changed falls back to the full build.

## Live readers

Each rendered element counts itself as a reader of what it read, for as long as
it lives: `RenderedNode.init` adds its reads to the renderer's count and
`deinit` takes them away. The root build counts what it read outside every
element. A write to a state no live element reads cannot change the screen, so
it asks for nothing - no dirty tree, no wake - and is counted in the tally's
`refused` column.

An element's reads are fixed for its life, because the count must be taken
back exactly as it was given. A build that read something else makes a new
element.

A state's own `readAtBuild` flag spares even the call to the renderer: a state
no build ever read has no reader to find. The flag is sticky - a state read
once and then abandoned goes on asking and is refused - which is the cheap
direction; what it makes free is a carried value nobody ever prints, written
forty times a second.

## Writes during a render

An element is counted as a reader when it is made, which is after its build
has read. A write landing between the read and the count would find no reader
and be dropped for good. So while `rendering` is set, every write goes on the
books unasked; the render that follows walks to nothing at worst.

## Why a view is described

`debugInfo()` answers which view is being described, how many times, and why,
in the author's own names. The differ already has the three facts within
reach and hands them to `BuildScope`:

```text
  the view     the composed view whose body, or whose container's content,
               is running now
  how often    how many times THIS element has been described, kept on the
               element so it survives renders that leave it alone
  why          the states this element read last time that were written since -
               the intersection the walk decided by
```

Nothing is computed until asked: the frame carries the two sets and the
intersection is taken inside `debugInfo()`, so a render nobody watches pays
for a counter and two assignments. A write names nothing either: the renderer
holds the state it wrote until the render takes it, and its name - the
property a walk named it by, else its type - is worked out only for
`debugInfo()` or an inspector.

A state is named by the path the reflection walk reached it by - the author's
property name - which is the same path that pairs it with its predecessor. A
`@State` inside a class is named on the first touch of the model, and a state
nobody owns, such as a ticker, is named by its type.
