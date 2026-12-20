# Diagnostics

Three instruments tell what the core is doing without changing it: the tally
of renders and live elements, the inspector's record of each render, and the
complaints the library says where it could not do what it was asked as
written. `debugInfo()`, which explains a single build in the author's names,
is in invalidation.md.

## The tally

```text
  renders    how many renders this process made
  empty      how many carried no patch - a write that changed no property
  refused    how many writes asked for nothing, because no live element read
             the state (invalidation.md)
  alive      how many rendered elements are alive now
  runs       how many runs are under way or wait their turn now (runs.md)
  built      how many composed views' bodies the renders built
  walks      how many views the renders walked for their state and inputs
  texts      how many identities the renders named with a text: a walked
             part, a statement, a conversion, a layout slot, an author's
             identity described, an ItemsView's entry
  visited    how many kept elements the renders entered to look for what a
             write changed (identity-and-diffing.md)
```

`empty` is how a write that should have asked for nothing is found; `refused`
is the other half, what counting live readers spared beside what got through.
`alive` is counted in as each rendered element is made and out as it goes, so a
page that was left and still stands in memory shows as a number that does not
come back down. It tells a leaked page from memory the allocator has not handed
back yet, which a process's resident size cannot. `runs` is the same count
for work: a run that its element's leaving does not end - a loop that never
looks at its cancellation - holds the number up after the page is gone. A host reads the tally
through `HostBoundary.tally` - a Swift runtime writes it with its own totals
under `STATEUI_TALLY=1` (host/patches.md): this side has no environment to
read.

`built`, `walks`, `texts` and `visited` are the renders' work rather than what stands:
the host layer's benchmarks count each gesture's share of them
(host/benchmarks.md), and a tally line leaves them out.

## The inspector

While an inspector records, the renderer opens a pass around every render and
the differ writes an entry for every composed view it reaches:

```text
  pass    road (walk, build, complete), causes in the author's names,
          microseconds describing, and the host's half: applying, per scene
          too, and the controls walked, made and kept
  entry   built  - with the reason it could not be carried
          carried - whole: not built, not compared, not sent
          walked  - only as the path to a view below it that was built
          each with its inclusive and its own time
```

Nothing runs while nobody looks: every hook in the differ is one read of
`recording`, false until an inspector opens, so an application that never opens
one pays a branch per composed view. A host that wants every pass as text
(`STATEUI_INSPECT=1`) asks for the log once, and recording then stays on.

The inspector is not its own subject. It is a tree like any other, built again
whenever a pass lands, so its own views are muted - their time is kept apart and
they write no entries - and a pass caused by nothing but its own state, or one
that built nothing but its own views, is not kept, whichever road it took.
Otherwise every pass would record the inspector drawing the pass before it,
and after a failed apply a complete render the inspector kept would ask it to
draw again, for good.

A pass keeps at most `most` entries, and the record keeps the last `kept`
passes; the host's report is matched to its pass by generation.

## Complaints

`complain` says, once, what the library could not do as written - a value held
to what it can be, a write it refused or dropped, a mistake it can only see
the sign of (a repeated identity, a write built on a value gone, a kept key no
list names) - and the caller carries on with what it did instead. The
complaint itself refuses nothing, and nothing depends on one being read. It
exists because the alternative is silence - a value quietly held to what it
can be, and an author left wondering why the constant they wrote does nothing.

Each message is said once per process, because a place that complains is often
a modifier, and a modifier runs on every render: an author who wrote 1.4 where
a fraction belongs would otherwise be told so as fast as the interface is
described. It goes to the host's log, outside the lock - the platform's own
log, where its developers read (`host/runtime.md#the-log`) - and to standard
output where no host has started. An application that wants them
elsewhere - its own log, a crash reporter - routes them (`Complaints.route`),
and each comes to it on the thread that complained, outside every handler's
run: a route posting what it heard to a state is not refused with a run that a
refusal complained of. Every one said is kept in order (`SaidOnce`), and an open
inspector is told of each and lists them. What was said is held to a thousand
different things, so complaints naming ever new values cannot grow without
end: past it, that is said once, and nothing after it. So a complaint is a
development aid and may never be the only thing between an application and
working.

## A complaint's code

A route hears a `Complaint`: its words and the code naming it. The words are
for a reader and are mended freely; the code is what a test, a log's reader
and the handbook hold on to, written one way everywhere - `REPEATED_IDENTITY`
in a log's line, the handbook's table and the tool's answers, under the member
of the same name, `Complaint.Code.repeatedIdentity`. `Complaint.Code` is a
value with static members rather than an enumeration, and `Complaint` has no
public initializer: the library names more codes and gives a complaint more to
say with no application's code breaking, and nobody switches over what grows.

A complaint is given its code where it is said, `complain(_:code:)`; a site
not yet named says nil - no catch-all stands in, since a published code is a
promise. Saying once a process stays keyed by the words: one code is said with
many values - each list's missing element - and each is heard. Written out,
a complaint is its code in brackets before its words, and its words alone
with no code: what a route interpolating it prints, and the line the host's
log writes (`HostLog.hearComplaints`). `ComplaintsTests` holds every code to
its own spelling, to its member's name and to the handbook's table, which
lists the declared codes and no other.
