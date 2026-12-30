# The repository's own work

`stateui repo` works on a StateUI checkout itself - the one holding the
working directory - through the packages and tests that own each rule; it
reimplements none of them.

## Test manifest

The checkout ships `stateui-tests.json`. Schema version 1 gives each suite
a unique ID, a runner and a relative package path. The portable plan
expands `@applications` from the workspace's projects in order. The native
plan lists suites per operating system. Checks map a role to the suite and
selectors that own it. The tool reads this file from the selected checkout
for every invocation. It rejects duplicate IDs, unknown references,
paths outside the checkout and unsupported versions.

`suites` is an array. A `swiftpm` suite gives its `package` and optional
`parallel` flag. A `host` gives its host, test package, product, conformance
class, ordered `apiModules` for its API checks and optional declarations class. The Android registry and Web
browser order belong to their packages. `heads` expands the workspace
applications as AppKit heads. The [project runner](tests.md#project-runners)
covers custom execution. Each entry in `checks` names a suite and its
exact selectors or its whole test module. The command chooses a role,
and the checkout supplies its class and method names.

## A host's suite

`stateui repo test --suite host:<host>` runs a host's own suite as the host's
CI runs it. The tool runs the host package's tests and checks every
conformance family against its recorded marks. It then checks the
modules in `apiModules` against their API records. The core's
`APISurfaceTests` receives the module name and the host build's output
directory for each check. Each is a phase of the result, so tests that pass beside an
API that differs read as what they are, and the command fails if any phase
did. Nothing is written: `STATEUI_UPDATE_EXPORTS`, `STATEUI_UPDATE_DOCS`,
`STATEUI_STALE_ONLY` and `STATEUI_FILTER` are taken out of what the suite
inherits - recording marks and exports is a request of its own, never a
variable left in a shell. The suite holds the scratch folder it builds in and
the device it runs on ([Builds](builds.md#builds-side-by-side)), so two hosts'
suites run side by side and two runs of one host's wait. AppKit's,
UIKit's, Android's, GTK's and the Web's suites run this way (`appkit.yml`,
`uikit.yml`, `android.yml`, `gtk.yml`, `web.yml`); WinUI's moves with its
row.

## One filter on every host

`--filter` names tests, a comma apart, and reads the same on every host
(`TestFilter`): a test class, whose name ends in "Tests"; a class and one of
its tests, `Class/test`; or a conformance family by its name, which stands
for the family's test in the host's conformance class and each of its
numbered parts. A name selects exactly what it names - never a class or a
family whose name only holds it, so `Button` runs no `ButtonMenu`. The tool
passes escaped selectors to SwiftPM in XCTest scalar mode and checks
each reported name by Unicode scalar sequence. The UIKit and Android test applications use `TestSelection`
on the validated names. Commas, slashes, dots and part markers separate
Unicode scalars, even next to a joiner. Numbered family suffixes use
ASCII digits. Android quotes the filter as one device shell argument.
Its registry scan checks ordinary Swift names in zero-argument test
methods and direct XCTestCase declarations.
The Web runner resolves the same names against its test inventory. An expression - `A|B` - is refused before anything is
built or copied to another machine, with the names to write. A conformance
round names its families the same way, the host's declarations' class with
them.

## The UIKit host's suite

A view stands in a window scene only in an application's process, so UIKit's
tests are an application of their own, `lib/StateUI/StateUI.UIKit/Tests`,
the suite's own identity `dev.stateui.uikit.tests` at StateUI's release
(`UIKitSuite.identity`). `--suite host:uikit` runs it on the simulator
`--device` names - the booted one, else an iPhone; a device is refused. The
simulator is booted first and the application built for its triple and SDK
against the simulator platform's own XCTest, read where it stands, bundled
and signed as any UIKit head (apple-bundles.md). The simulator's application
accessibility is turned on then, before the application starts, so UIKit's
accessibility answers for its controls as for a VoiceOver user, whatever ran
before - after the build, as a simulator booted for the first time answers
slowly at first: on a runner the write took more than two minutes just after
the boot. The application is started as a run starts one (runs.md) -
`--filter` handed to it as `STATEUI_FILTER` - its output followed until it
ends with `Executed N tests, with M failures`, which decides the tests'
phase. Then `StateUIUIKit` and `StateUITesting`, as that build made them,
are held to their API records for the simulator's triple and SDK.

## The Android host's suite

A view exists only in an application's process, so Android's tests are a
test APK, `lib/StateUI/StateUI.Android/Tests`, run by its instrumentation.
Before building, the tool checks top-level classes that directly inherit
`XCTestCase` or `XCTest.XCTestCase`. Each needs a `testCase(Type.allTests)`
entry in the runner's literal `testCases` array. The reader also accepts
a file containing just these calls separated by commas. An extension of
a nested type contributes nothing to the enclosing class.

For each zero-argument `test…` method in the class or its extensions,
the tool checks the static `allTests` array. It accepts a stored literal
or a single array returned by an implicit or explicit getter, with
optional `return`. Declaration modifiers such as `nonisolated(unsafe)`
can follow `static`. Each pair needs an unescaped, single-line label
matching the ordinary Swift method identifier exactly. A method can
appear alone or qualified with the declaring type or `Self`. A class
without such methods can generate cases, as the vocabulary walk does.
Only its registration in the runner is checked.

The reader skips nested comments and groups strings, including multiline,
raw and interpolated strings, and regex literals as single tokens.
Use bare regexes in expression positions such as after `=`, `return`
or an opening delimiter. Use matching pound delimiters for multiline
patterns or ambiguous slashes. The reader assumes ordinary identifiers
and unconditional declarations. It reports the source file for unclosed
literals or groups, conditional declarations and lists it cannot read.
It does not expand macros, resolve type aliases or evaluate expressions.

`--suite host:android` builds the
test APK for the device's ABI - an Android head (android-heads.md) - installs
it on the device or emulator `--device` names (a virtual device not running
booted first), clears the verdicts an earlier run left, keeps the screen on
for the run - a phone whose screen goes off freezes the tests - and puts the
setting back after, as it was. On an emulator it turns the system's error
dialogs off (`hide_error_dialogs`), as CI does: a loaded emulator's own
"isn't responding" dialog takes the tests' window's focus, and Android reads
the clipboard only to the window in focus; a phone's settings stay its
owner's. Instrumentation returns each title on the UI thread in the order planned.
`PendingTests` takes the next body only when the title matches byte for
byte. Canonically equivalent names keep separate bodies. Unexpected
callbacks and items still pending at the end fail the run.

The device's log says each test as it ends;
`am instrument` says `Executed N tests, with M failures`, which decides the
tests' phase, and a failure is followed by what the system did to the tests'
window. `--filter` is handed to the runner and stops the run there: a part
of the suite proves only part of what the host declares; a filter that
matched no test fails, as it does on UIKit - a run of none proves nothing. Unfiltered, what
the host declares (`files/android.txt`) and every family's verdicts
(`files/marks/android`) are taken off the device and held to
`lib/StateUI/exports/android.txt` and `exports/marks/android` - verdict by
verdict, whatever revision each stood at - and the facade the build made is
held to its API record for the ABI's triple and the Swift SDK.

CI builds the Android test APK on an x86_64 Ubuntu runner with the Android
SDK, NDK, JDK and the matching Swift SDK. A second Ubuntu runner starts the
emulator with KVM and runs that same APK.
`--build-only --architecture x86_64` builds the test APK alone into a folder
with its identity (`suite.json`: the suite, the architecture, the checkout's
commit, the Swift SDK) and says the folder; `--artifact <folder>` runs that
APK instead of building one, and refuses it where it was built for another
suite or ABI, or from another commit than the checkout's.

## The WinUI host's suite

`--suite host:winui` runs on Windows. The projection is made first where a
pin changed ([WinUI heads](winui-heads.md#the-projection)). Unfiltered, the
foundation's own tests run first - the branches no other machine runs; then
`lib/StateUI/StateUI.WinUI/Testing` is built, its test runner made
self-contained as an application is - the Windows App SDK's runtime, a
manifest naming its classes, `resources.pri`, what the backends among the
package's dependencies declare - and its tests run, every test in a process
of its own: WinUI keeps the GDI objects of every window a test closes, and a
process holds only so many. The conformance families - some fifteen minutes
- run only where `--filter` names them (`WinUIConformanceTests`, or a
family); then `StateUIWinUI` and `StateUIWebViewWinUI` are held to their
API records, their C modules found by their module maps.

## The GTK host's suite

`--suite host:gtk` runs on Linux, on the display the session gives it, as a
user who chose the accent (`ADW_DEBUG_ACCENT_COLOR=blue`, as GNOME's from 47
on), so every machine meets one desktop. Unfiltered, the foundation's own
tests run first - the C library's Glibc branches, which no other machine
runs; then the host's `Testing` package, every conformance family held to
its marks; then `StateUIGTK` and `StateUIWebViewGTK`, as that build made
them, held to their API records, their C modules found by their module maps
and `pkg-config --cflags libadwaita-1 libsoup-3.0 webkitgtk-6.0`.

## The Web host's suite

`--suite host:web` builds `lib/StateUI/StateUI.Web/Testing` for WebAssembly
with the Swift SDK of the compiler's release - the tests' archive made anew,
since it only gains members and one of a source since gone would link twice
- and holds the facade to its API record for `wasm32-unknown-wasip1`. The
host's own tests run in Node over a page with just enough of a DOM, through
the host's relay; the conformance families and the host's tests that run a
host - their classes listed in the Web package’s `browser-tests.json`, each needing a browser's layout,
focus, dialogs and input - run headless in Google Chrome or Chromium (or the
browser `STATEUI_BROWSER` names), each in a program of its own on a tab of
its own, so nothing a class emulated - a touch screen among them - reaches the
next. Every tab's pointer is a desktop's mouse that hovers, whatever the
machine has: a machine with no mouse makes Chromium say none. `--filter`
names a class, a class's test, or a conformance family, which then runs
where it belongs; a name the suite lists no test of - or a filter naming
none - fails the run, as a listing that came back empty does: a run of none
proves nothing.

## The Web modules' sizes

`stateui repo web-size check [--application <name>]` builds each
application's Web head for release - or the one named - and holds its module, gzipped at level 9 - what a page downloads - within the
application's budget (`WebSizes`): past it fails; a twentieth or more under
it is said, for the budget to come down with it. A budget is raised only in
the change that grows the module, with the reason.

## A family's revision

The revision a family's verdicts on a host stand at, and whether its recorded
files stand there, has one reader: the library's `HostVerdict` (its
`revision(of:on:in:)` and `standing(of:family:on:in:)`, over
`lib/StateUI/StateUI.Conformance/revisions.txt`). The tool links no StateUI
runtime, so it asks the conformance package's helper,
`stateui-conformance-metadata --repository <checkout> --host <host> --format
json`, built with SwiftPM: every family of `Families`, the revision it is to
stand at, the files recorded for it - `<Family>.txt`, else its parts
`<Family>-1.txt` on - with the revision each names, and whether they are
fresh, stale, missing or unreadable (`ConformanceMetadata`). `stateui repo
conformance status [--host <host>]` says it, family by family. Which family
a host realizes is its register's to say, never a revision's.

## A conformance run

`stateui repo conformance run --host <host>` runs a host's conformance
families whole - exactly one of `--changed`, the families whose verdicts
stand at another revision or at none; `--family <name>`, one option a family;
`--all` - through the host's suite, a test and every part of each family
(`ConformanceRun`). A filter that runs no test fails: a run of none proves
nothing. The verdicts are held to `lib/StateUI/exports/marks/<host>`, and the
control dictionary and the platform contract to them (`ControlDictionaryTests`);
`--record` writes the verdicts instead - `STATEUI_UPDATE_EXPORTS=1` handed to
the host's driver, the UIKit test application included - and renders the
documents (`STATEUI_UPDATE_DOCS=1`), each a phase of its own. A round reads no
API record: its families prove no module's API, and the host's own suite and
`stateui repo api check` hold the records ([The API records](#the-api-records)).

Several hosts make one round, `--host` once a host. The library's reader of a
revision is built once; the hosts run at once - as many as the machine
carries, each told whole in the matrix's order, as a plan's suites are
([A plan](#a-plan)) - each host's phases under `host:<host>`; and the
documents are held or rendered once, after every host, however its run ended:
what the others recorded stands in the marks, and a document left behind them
would fail the repository's own tests. A host that fails or throws stops
none. Under `--changed` a host whose families stand fresh runs nothing, and
where every host's do, the documents are left too. One host's round is the
same round. What cannot run is refused before any host starts: a family no
contract declares, a host this machine does not run, a device that is not one
host's, a host worked on another machine whose machine is not named.
`--device`, once a device, names UIKit's simulator, Android's device or
emulator, and the machine of a host worked elsewhere: each goes to the host
whose own choice among its destinations finds it (`HostDevices`), and a host
named none takes its own choice.

A driver that reads the repository tells the stale families itself
(`STATEUI_STALE_ONLY=1`). Android's device reads none: the tool names the
stale families from the helper ([A family's revision](#a-familys-revision)),
and writes each verdict file it takes off the device under the revision the
helper gives its family. On UIKit and Android, selecting `Button`
runs its own cases, including numbered parts. `ButtonMenu` is a separate
family.

What a host declares it realizes - `lib/StateUI/exports/<host>.txt`, which
the Web writes none of - is held with its families, whichever a run takes,
and recorded with them (`<Host>DeclarationExportTests` in the run's filter):
a member that left a contract leaves the declaration in the run that proves
the change.

A host this machine works on another - GTK and WinUI on a Mac, a host a
machine paired runs - makes its run there ([Work on another
machine](service.md#work-on-another-machine)), beside the round's other
hosts: `--device` names its guest or its machine, the checkout is copied
there and that machine's stateui runs the families in its copy
(`repository/conformance` with the copy's `folderUri`), holding them to the
marks copied with it. It is asked for the families alone (`documents`
`false`): the documents are the round's, held or rendered here once, and a
second time there would build the root's tests on that machine for nothing.
Recorded, the host's `lib/StateUI/exports/marks/<host>` is fetched home -
what the copy lacks removed - with what the host declares,
`lib/StateUI/exports/<host>.txt`, and nothing else of the copy returns; a
phase that machine answers beside the host's own is said as its copy's.

A machine works one host of a round - it runs one command at a time - so one
named that two hosts would take is refused, as is a name that is no machine
working the host: told from the machines listed once, before any is started
or anything is copied (`OtherMachines`, what the reach itself goes by, so the
check and the reach never differ). A round that takes every family, or the
ones named, refuses a host elsewhere whose machine is not named before
anything is built; under `--changed` the reader of a revision says first
which hosts run, and one whose families stand fresh needs no machine - nothing
is copied or run for it.

An editor asks for one host's round as an operation, `repository/conformance`:
the host, the selection - `{"changed": true}`, `{"families": [...]}` or
`{"all": true}` - whether it records, the device, and `documents`, `false`
where the one asking keeps the documents itself - they are held or rendered
where it is absent; its result is the run's phases, which the editor names
where one failed.

## The API records

`stateui repo api check` holds the library's public surfaces - what an
application writes and what an extension writes - to
`lib/StateUI/exports/api` through the root package's `APISurfaceTests`;
`stateui repo api record` writes them (`STATEUI_UPDATE_EXPORTS=1`). With
`--host <host>` the host's suite runs - its build is what the records are
read from - and its API phase alone records: the facade's, its backends' and
`StateUITesting`'s. A suite's tests never write an API record: the variables
that record are taken from an API phase unless it is asked to. A conformance
round has no API phase (`APIRecords.leftOut`).

## The handbook's own outputs

Some of the handbook is written by the repository's own tests, and the tool
runs them, never a second writer (`Handbook`). `stateui repo docs check`
holds `docs/controls` and `docs/platform-contract.md` to the marks
(`ControlDictionaryTests`); `update` renders them (`STATEUI_UPDATE_DOCS=1`) -
a conformance run's last phase is the same. `stateui repo samples check`
holds the Gallery's listings and the handbook's to the code they are cut from,
every sample's review to its sources and every listing to compiling
(`SampleListingsTests`, `SampleReviewTests`, `SampleCodeTests`); `update`
writes the listings and records the review (`STATEUI_UPDATE_SAMPLES=1`) - the
act that says each changed sample's notes and its listings' comments were
read against the change, which the tool does not do for the reader.

## A plan

`stateui repo test --plan portable` runs the owner packages' suites every
machine runs - the library, the host layer, the conformance runner,
application testing, CapacityKit, the workspace's applications and the tool (`RepositoryPlan`);
`--plan native` this machine's host suites - AppKit, UIKit, Android and the
Web on a Mac, GTK and the Web on Linux, WinUI on Windows - the `--device`
named going to the suite whose host it is a device of, by its UDID, serial or
name: an iPhone to UIKit's, an Android serial to Android's, the other taking
its own; a device neither has is refused before any suite runs.

A plan's suites run at once (`SuitesAtOnce`): each builds in a scratch folder
of its own and holds it, so they share nothing but the machine
([Builds side by side](builds.md#builds-side-by-side)). The machine says how
many run at a time - one for every two of its processors and for every four
gigabytes of its memory, whichever are fewer, never none: a build takes every
processor while it compiles and a test run one, so more suites than that only
wait for each other; and a suite's build and tests take some 3.5 GB where
three run at once on six processors, so a machine of 8 GB runs its suites in
turn - at once it works from its swap, and a test that waits a time for an
answer fails. The others start in the plan's order as places free.

What the suites say is told in the plan's order (`OrderedReport`), so a
plan's log reads as one suite after another: the earliest suite still running
speaks as it goes, and each after it is kept until those before it have
ended, then told whole. Only a suite's end is said at once, with how it went
and how long it took - `stateui: gallery passed in 91 s` - so whoever watches
knows which suites still run.

The library's portable suite runs tests in parallel processes,
which takes its two thousand tests a third of the time. No other package's
do: a process a test costs more than it gives where the tests are small -
the host layer's take twice as long so.

Each suite is a phase of its own, a host suite's phases under its id; one
failing never stops another - one that throws stands as failed, what it threw
said - and a suite this machine cannot run - an Android one with no device
running - stands as not run, never as passed. `--suite <id>` runs one
of the plan's. A plan runs each suite in full. Use `--suite` alone for
`--filter`, `--test-id`, `--build-only`, `--architecture`, `--artifact`,
`--configuration` or `--thread-sanitizer`. Full WinUI conformance is never
part of a plan.

`--device` naming a guest of this Mac or a machine paired runs the plan on
that machine ([Work on another machine](service.md#work-on-another-machine)):
the checkout copied there and its stateui asked for the plan in its copy
(`repository/plan`, `folderUri`), every phase as that machine says it - the
portable plan on Linux and Windows from the Mac, a machine's native suites on
it.

## An editor's extension

`stateui repo integration package --editor vscode`
(`repository/integrationPackage`) packages the checkout's editor extension
with its sources' own `npm run package` - their dependencies installed with
`npm ci` first where none are - into `artifacts/<name>-<version>.vsix`, and
says the file, the extension's identifier `<publisher>.<name>` and its
version, read from its `package.json`. `install`
(`repository/integrationInstall`) has the editor's own command line install
that file over any other version, then asks the editor to list its
extensions: an install holds only where the identifier stands there at the
version packaged. In the terminal `install` packages first, with `code` on
the search path unless `--editor-path` names another; the editor names its
own command line, and offers the reload itself.

## The tool's distribution

`stateui repo distribution package [--output <folder>]` builds the tool for
release - on Linux and Windows with the Swift runtime linked in
(`--static-swift-stdlib`), as those systems have none; macOS carries its own -
and archives it for this system and architecture,
`stateui-<release>-<system>-<architecture>.tar.gz` (a `.zip` on Windows, by its
own `tar -a`): the program in `bin/`, the project's `LICENSE` and `NOTICE`, and
`THIRD-PARTY-NOTICES` - every package `Package.resolved` pins, in order, with
the license and notice files its checkout holds; a package holding none is
refused. Beside the archive stands its SHA-256 (`<archive>.sha256`, the digest
and the name), computed by the tool itself, the same on every system.

The archive is then read back, unpacked in a folder of its own, each a phase:
it holds exactly those four files; its program loads no library from outside
the system - on macOS none but `/usr/lib` and `/System/Library`, on Linux no
Swift runtime, Foundation, dispatch or libxml2 - and it answers `version` with
the search path holding no folder of a toolchain. The tool links no XML
library: Windows' Swift has no static libxml2, so the Windows App SDK's
fragments are read by the tool's own reader (`XMLEvents`). On Linux the program
still loads the system's C and C++ libraries at the versions of the system it
was built on: an archive serves the systems of that generation, as the tool's
workflow builds it on the one it names. The checkout's `artifacts/stateui`
holds it where no folder is named.
