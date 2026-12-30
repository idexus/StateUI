# Tests

A folder's tests are found and run by the tool (`tests/discover`,
`tests/run`; `stateui test list` and `stateui test run`), as one host or as
plain Swift; an editor shows what it found and runs what is picked through it.

## What a folder holds

In a checkout, the test manifest determines the packages, host ownership,
execution order and device requirements. Workspace suite IDs keep the
package paths used by editors. The shorter IDs in `repo test` come from
the same entries. A project may supply its own manifest. Without one,
`TestDiscovery` takes, in order:

- the folder's own package, then the packages in `lib/` and `lib/StateUI/`,
  each with the `Testing` package standing inside it, then the folder's
  applications - each that is a Swift package with a test target;
- a package a host owns - its folder name ends with the host's name,
  `StateUI.AppKit`, `WebView.GTK`, or it is the `Testing` package of one -
  only for that host, and as that host's suite;
- for AppKit an application builds as an AppKit head; for every other host an
  application runs as plain Swift, its own head running only on its platform;
- for Android and UIKit, last, the host's suite that runs on a device -
  `lib/StateUI/StateUI.Android/Tests` on the device chosen,
  `lib/StateUI/StateUI.UIKit/Tests` on the simulator chosen;
- on a Mac, GTK's and WinUI's own suite runs on a device too: the guest
  chosen ([Guests](guests.md#a-hosts-suite-in-a-guest)).

A suite is named by its package's path from the folder, the folder's own name
for its root, and says whether it runs on a device (`onDevice`), so a client
asks for one only when such a suite runs. Only a host's suite runs on one: a
manifest declaring `onDevice` on a package or a project is refused, and a
device named for either is refused before anything runs.

## How one runs

`TestRunner` runs package tests through SwiftPM with recording disabled.
An application built as an AppKit head uses the `AppKit` trait and its own
`.build/appkit` folder. For a local SwiftPM suite, `stateui repo test`
applies `--configuration` and `--thread-sanitizer` to both discovery and
execution. Sanitized builds use `.build/tsan`. The host command
`stateui repo test --suite host:<host>` uses the checkout's host runner.
Each phase reports a `status` of `passed`, `skipped`, or `failed`. The run's
events carry its output.

The editor's Testing view holds each suite as an item, found again when the
host or the folders change; a run goes through the suites one after another
and does not stop at a failure - the point of running them all is to see all
of them.

## A run its runner ended

SwiftPM's parallel run - a process a test, as the WinUI host's suite asks
for - says what a failed test wrote only after the last test. A runner that
ends by itself in the middle therefore leaves no failure line and no word of
why: its counter stands short of its total, `[88/165]`, and the phase fails.
`TestRun.stoppedShort` names that run: the status the runner ended with as
the system gives it - on Windows an exception's code, written in hexadecimal -
how many tests it had finished, and how many never ran. No test is red by it
and none is green: the tests left never ran, and the ones it had finished have
no verdict either, their failures being said only at the end. So the tool
runs the whole run again, saying so, twice at most (`TestRun.runsAgain`); a
runner that ends a third time fails the phase. No red test is run again by
this: a test that fails does not shorten the counter. A run that reached its
last test says its failures itself, and a run the tool stopped is named where
it is stopped.

## Selecting cases

`tests/discover` with a package `suite` returns `tests`. Each entry
has its opaque `id`, display `name` and exact `selectors`. `tests/run`
takes either `ids` or `selectors`. A SwiftPM package also accepts its exact
test module name when no class or method matches. The original `filter` field
carries a SwiftPM expression for packages. Do not mix the fields. A package
selection holds its scratch directory from discovery through execution.
The result includes `schemaVersion`, `selected` and one phase per ID.
An explicit skip from XCTest, Swift Testing, or a project's runner accounts
for one ID. A selection of only skipped tests succeeds and reports each
skip. A failed process or a missing, duplicate, or extra result fails the
run even when every reported test was skipped. A remote plan cannot silently
drop a package filter. Use a host suite for a remote host.

## Every name matches

A filter names a class, `Class/test` or a host's conformance family
exactly. Each name needs evidence of at least one matching test.
A package lists its tests and rejects an unknown name before it runs
(`PackageTests.select`). A host suite and a manifest's check filter inside
SwiftPM or inside their test application. `TestReport` counts each
recognized text record once. A matching line of user output can supply
false evidence or appear to duplicate a result. SwiftPM reports timed
XCTest cases and parallel progress with a qualified test ID. A bracketed Apple case ends in a period. Only Android
reports bare outcomes, with exactly one class and method, optionally
followed by a numbered part. Progress and part numbers
start at one, fit in `Int` and cannot exceed their stated total. A positive
runner summary counts as evidence of execution but supplies no missing name.
A selected package needs exactly one recognized completion per qualified ID.
For text results, this check assumes separate runner phases and complete,
uninterrupted records within the process line limit. It also assumes user
output never imitates a record or its ending. Plain text alone cannot
identify who printed such a line. The fallback covers only the forms
described here and can miss results outside them.
Selection, duplicate checks, pending events and result counts distinguish
the original Unicode scalars. For example, a precomposed é and an e
followed by a combining acute accent can identify different Swift methods.
`TestName` compares and hashes their UTF-8 bytes and keeps the original
string for display. The mobile selectors compare scalar sequences directly.
Android checks callbacks against the ordered titles it sent to instrumentation.

A decoded Swift Testing run start or test event makes the event stream
authoritative for Swift Testing outcomes. An issue's `isFailure` decides.
When absent, warnings and known issues are nonfatal. A whole-test
`testCancelled` waits for `testEnded` and counts once as skipped unless
the test reports an error. Each completion consumes that occurrence's
pending status. A `testCaseCancelled` event belongs to one case.
The parameterized test keeps its own verdict and can pass without errors
even when every case is cancelled.
Only LF separates JSON records.
The reader drops carriage returns before LF and accepts a final record
without LF. Unicode separators inside strings remain data. The 64 KiB
[process output limit](processes.md#output-comes-in-lines) applies only to
text from the process. XCTest cases come from outside the Swift Testing phase.

The text fallback reads the Mac, portable and Windows
[runner marks](https://github.com/swiftlang/swift-testing/blob/main/Sources/Testing/Events/Recorder/Event.Symbol.swift).
The [runner formatter](https://github.com/swiftlang/swift-testing/blob/main/Sources/Testing/Events/Recorder/Event.HumanReadableOutputRecorder.swift)
writes a quoted display name, optionally followed by its function in
verbose output, or a function with its parameter list. Delimiters are
Unicode scalars, even beside a combining mark. Ordinary labels follow
Swift identifier rules or use `_`. Raw names and labels in backticks
can contain spaces and parentheses. They exclude backslashes, controls,
forbidden whitespace, all-whitespace spellings and operators.

A repeated test can start with `◇ Test "amount" started (repetition 2).` The
iteration fits in `Int`, exceeds one and has no leading zeros. Argument
starts carry their own repetitions. Neither start adds a completion.

For a function or verbose alias with parameters, the reader requires a
positive case count on passes and failures. This assumes a complete run
with test data. An empty parameter list rules out a case count. Only a
parameterless signature permits a timed cancellation. A plain skip works
with either signature. A display name alone leaves the signature unknown,
so a pass or failure can have a count or omit it. Counts agree
with their nouns. Counts and whole seconds fit in a nonnegative `Int`
without leading zeros. The fractional part has three digits. A zero-test
summary closes the phase without proving execution. A plain pass may have warnings. A pass
with known issues takes the known-issue mark, with any warnings listed
first. A failure requires a positive issue total exceeding any warning
and known-issue subtotals combined. Starts, argument records, diagnostics,
attachments, suite results and summaries supply no individual completions.

A skip ends with a period or a quoted reason. A whole-test cancellation takes the
skip mark and a duration, with optional nonfatal counts and the same
two endings. Each counts once as skipped. Names and reasons can span
lines. A name closes at a quote with a matching suffix, a reason at a
line ending in a quote. The same assumptions apply to every line of a
multiline record.
A package reporting only skips is skipped on its own and through a plan
(`TestRun.status`).

The Web's inventory and commands use the same parsed methods (`WebTestSelection.resolve`).
A method ID has the form `Product.Class/method`. Web discovery, browser
configuration, exact selectors, SwiftPM progress, Android registry
declarations, Android reports and timed XCTest results check ordinary
class and method names against the Swift
[lexer's scalar ranges](https://github.com/swiftlang/swift/blob/main/lib/Parse/Lexer.cpp).
An ASCII digit or `$` can continue a name but cannot start it. The final
BMP range ends at U+FFF8, so a decoding replacement (U+FFFD) cannot
supply a name. A lone underscore or `()` supplies no name. Web discovery
does not parse raw identifiers with spaces or operators. Host and manifest
checks run XCTest with scalar matching (`(?u)`). Swift Testing rejects
this regex mode. For a selected package, the tool lists XCTest and
Swift Testing separately under one build lease. Each selection runs
with the runner that listed its ID. Discovery can include a source
location to distinguish overloads. That location stays in the filter
and the result. A function listed without one allows a trailing
`/File.swift:line:column` at execution.

The reader matches complete event IDs first. It removes a location only
when discovery lists the unlocated ID and no located variant of it.
Missing, repeated and extra completions fail coverage. Swift Testing
controls which functions its own regex runs. Unicode whitespace
around selectors and records is trimmed by scalar. U+200B stays in the name.
A joiner next to a delimiter cannot hide a comma, slash, dot or bracket.
Android quotes the validated filter for the device shell and checks coverage
against the original names. A family matches
its conformance method with an optional ASCII decimal suffix. Unfiltered
runs pass Node IDs through with their original spelling and report
unroutable IDs containing a slash. Configured browser entries name
classes, including names without the `Tests` suffix. A check the
manifest names carries its selectors with its arguments
(`TestManifest.check(_:)`), so none of them is left out unseen.

## Project runners

A SwiftPM application normally needs only a test target. For custom
execution, place `stateui-tests.json` in the project root. Add a local
SwiftPM executable at the given package path.

```json
{"schemaVersion":1,"suites":[{"id":"desk","runner":"project","package":"tools/DeskTests","product":"DeskTests"}]}
```

The tool runs the product once to list and once to run. Read one JSON
request from standard input, write one reply to standard output, and log
to standard error. Keep IDs stable for the same project revision. A
nonzero exit, a wrong version or suite, or an incomplete reply fails the
operation. A failed, skipped or cancelled result includes a `reason`.

```jsonl
{"schemaVersion":1,"operation":"list","suite":"desk"}
{"schemaVersion":1,"suite":"desk","tests":[{"id":"17","name":"Save","selectors":["DraftTests","DraftTests/testSave"]}]}
{"schemaVersion":1,"operation":"run","suite":"desk","ids":["17"]}
{"schemaVersion":1,"suite":"desk","results":[{"id":"17","status":"passed"}]}
```
