# A reference for the selected checkout

## Records

`stateui repo explain record` runs the checkout's API and example checks.
The recorder looks for `swiftc` beside the resolved Swift executable, then
on the search path. On macOS it runs `xcrun --find swiftc` only when that
lookup returns `/usr/bin/swiftc`. It looks for `swift-symbolgraph-extract`
in the resulting compiler directory. If the extractor is missing or cannot
execute, the diagnostic names the path it tried.
The `explain.examples` and `explain.recipes` roles in `stateui-tests.json`
select the handbook examples and the shared recipes. A recipe in its own
application has an `explain.recipes.<suite>` check. Its test link points
into that package's `Tests/`. The reference tracks the package manifest,
sources and tests so a change to the application invalidates the example. The manifest checks use the configured runner's text
as [evidence of execution](tests.md#every-name-matches). They assume
separate runner phases, complete and uninterrupted records within the
process line limit, and no user output that looks like a record or its
ending. These checks recognize a subset of runner output. Plain text
cannot identify the author of a matching line, so a matching line from
application code can satisfy a check even if the test never runs. A pass
or failure with a known parameterized signature needs the recorder's
case count. A display name alone leaves the signature unknown.

The Gallery's handbook test supplies the same source
blocks and wrappers it compiles. In the reference run it removes the
Gallery import. A compiler reference associates each call with the
declaring protocol and, where known, the concrete receiver. A missing
example stays missing. The shortest matching example wins, with document
and line order breaking ties.

`lib/StateUI/exports/explain/symbols.jsonl` records each public declaration
and conformance from the application, extension and testing surfaces. The
compiler symbol graph supplies documentation and relative source locations.
`evidence.json` links checked blocks, the control dictionary, host verdicts,
Gallery samples and the recipes in `docs/authoring`. A member joins its
dictionary row by the name the row gives it - the `on…` modifier where an
event is heard through one - and the Gallery index looks for calls on chains beginning with
`Receiver(` (`ReferenceBuilder.members(calledOn:in:)`). This lexical scan
skips comments and recognized literals while retaining string interpolations.
It looks for bare regexes after expression introducers such as `return` and
`=`. The opening slash must touch the pattern. The scanner takes the first
unescaped slash on the same line, stopping at an unmatched closing
parenthesis. A trailing space must be escaped. These rules identify
candidate calls by spelling. They cannot resolve aliases, infer receiver
types or disambiguate every operator and regex character class.

A recipe names the symbols it covers in an HTML comment beginning with
`stateui-explain`.
Its test link and run command come from the page itself. The publisher
never runs a command read from prose.

`manifest.json` identifies the schema, source fingerprint, compiler,
build target and generator version. It names no revision: the records are
committed with, or after, the change they describe, so the commit they were
made at is never the one holding their inputs. The source fingerprint says
which inputs they are of. An answer names the revision its checkout stands
at, and the fingerprint where Git says none.
The source fingerprint covers local edits and new files under the API,
samples, handbook and evidence roots. Generated records have their own
checksums and do not enter that fingerprint. Both `record` and `check`
validate the source fingerprint and the files on disk against the
manifest, then compare the generated record checksums. When they match,
`record` leaves all three files untouched across commits and toolchains.
The build details describe the run that produced the files.
A stale source fingerprint or a missing or damaged file requires a new
recording. Each replacement is atomic, with the manifest written last.

A missing symbol can have a migration in the selected checkout's
`CHANGELOG.md`. A `stateui-rename` marker names the exact source and
replacement. The reader checks that the target exists. Unknown names
retain the ordinary lookup diagnostic.

## Lookup

`stateui explain` uses the project's library path and declared hosts.
An explicit checkout uses all host families unless `--host` narrows them.
No query fetches a release or imports application code. A missing index,
an unsupported schema, changed inputs, a corrupt index, a missing member
and a host outside the selected project have separate error codes.

Members are grouped by owner. Conditional signatures retain their constraints.
A binding argument is taken from the signature. A member mark comes from
the contract and its evidence. When two events share a modifier name, the
recorder matches the callback payload to its dictionary row and files each
variant under its full argument labels. A collision stops recording. A
request covering different events lists the signatures and leaves support
empty. A checkout with only an ambiguous drop record also gives no single
verdict. The reader offers short choices for common overload groups only
where the checkout declares the forms. A partial member does not prove a specific
value. The index copies the recorded host verdicts without rerunning
native cases or checking each mark against the family's current revision.
Check freshness with `stateui repo conformance status`. A missing mark or
test is reported as a gap. The text renderer and
the JSON envelope use the same answer.

## A name written for a type

An application writes some receivers by a name that is not their type:
`Style<Button>()` is an alias of `Styling` with its scope fixed, and
`VStack { … }` is a function making a `Stack`. Such a name answers as the
type it stands for, read from the record alone: an alias by its target, a
function by the type it returns, where every function of that name returns
the same one. The answer names the declarations it stands by (`WRITTEN`).
An alias fixing a parameter of its type leaves out the members declared for
another value of it, so `Style.x` lists only what a whole style takes. A
name standing for nothing in the record - an alias of a function type, two
functions making two types - answers as before.
