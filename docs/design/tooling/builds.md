# Builds

How the tool builds an application: what one build is, where it writes, how
builds on one machine wait for each other, and what the tool keeps of each
operation.

## A build's context

A build is an application's product for a host and an architecture, compiled
by one compiler against one platform SDK and one StateUI checkout
(`BuildContext`). Its SwiftPM scratch folder is
`<application>/.build/<host>/<architecture>-<key>`, the key twelve hex digits
of FNV-1a over the compiler's own name of itself (`swift --version`'s first
line), the SDK and the checkout's real path. The same build writes the same
folder on every run and machine; another compiler, SDK, checkout or
architecture writes another, so a new toolchain never meets modules an older
one compiled. The configuration is not in the key: SwiftPM keeps debug and
release apart inside one scratch folder, and a folder each would compile every
dependency twice. Nor are the traits a build enables beside its host's
(`--trait`): SwiftPM compiles again, in the same folder, the modules a changed
trait reaches. The published artifact names them, so a head built with a
trait stands beside the one built without. Source contents and the checkout's
revision are not in the key either - a commit to the library keeps the
incremental build. A result names
the paths its build wrote; no client spells them.

## Builds side by side

Builds run at once, each in a folder of its own, and wait only for what two of
them would share (`BuildPermit`, `BuildResource`). A build holds the SwiftPM
scratch folder it writes - an application's `<application>/.build/<host>/<key>`,
a host suite's own, the package's `.build` of a plain `swift test` - from
before it compiles until nothing reads what it made: two builds in one folder
would rewrite the same objects, and the second could run or package the
first's stale output. An application's builds for two hosts, two hosts'
suites, a suite beside an application - their folders differ, so neither
waits; a plan runs its suites so itself ([A plan](repository.md#a-plan)).
What still waits its turn, by design: two runs of one host's suite (one
scratch folder, whatever device each names), everything on one device, and
every step on the checkout's root package - an API record, the documents
rendered from the marks - which is short.

A device, a simulator or an emulator is held too, by its identifier: a
suite from its install until what it proved is taken off the device, an
application's launch from its install until it has started (`DeviceUse`) -
an application started on a device a suite's tests stand on would take its
screen. Another machine - a guest, a machine paired - is held by its identity
while a command works there, from before it is reached until its work is
done ([One command at a time](service.md#one-command-at-a-time)): the copy
there is one folder every such command writes. A folder several builds
share is held while it is made: WinUI's projection is checked again once the
wait is over, so the second build finds the first's. A NuGet package is unpacked beside its place and put there at
once (`WinUIPackages.place`), so one found is one finished.

Each is a lock the system holds on a file of the resource under `builds` in
the user's state folder - `~/Library/Application Support/stateui` on macOS,
`$XDG_STATE_HOME/stateui` (else `~/.local/state/stateui`) on Linux,
`%LOCALAPPDATA%\stateui` on Windows, or the folder `STATEUI_STATE` names -
shared by every `stateui` of every checkout. A folder's is named by where it
stands - the real path of the nearest folder above it that exists, the rest
after it - so it is one lock by every path naming the folder, before its first
build makes it and after. `flock` holds it on macOS and Linux, `LockFileEx`
on Windows; the system lets go of it when the holding process ends however it
ends, so a crash leaves no lock behind. A waiter tries again every quarter
second, is told who holds it as the holder wrote in the `.owner` file beside
the lock, and can be cancelled while it waits. An operation holding several
takes them in one order - its scratch folder, a shared folder, its device, the
root package's folder for a step - so no two wait on each other.

Every run of SwiftPM says how its scratch folder is held (`TestRun.swift`,
`scratch:`): leased for that run, or the lease its operation holds, which
must be of that folder - a build in a folder nobody holds does not compile,
and `BuildPermitTests` reads the tool's sources for one run past it.

## An application build

`stateui build` (`application/build`) reads the project, picks the
application - the one named, else the only one - and refuses before anything
runs what cannot be: a host whose row has not moved to the tool, an
application with no head for it, one naming no checkout, a trait not named as
SwiftPM names one - a letter or `_`, then letters, digits and `_` - as the
name reaches the published artifact's folder. It resolves the
build's context, waits for its scratch folder, journals the operation, and
runs `swift build --product <Name><Host>` in the head's own package,
`Platforms/<Host>` - which enables the host's trait on the application - with
the traits the request names (`--traits`, once each, in order) and the
target's triple and SDK: an AppKit head's only for an
architecture not the machine's own, a UIKit head's always - the simulator's
or the device's the build is for (destinations.md) - and an Android head's
Swift SDK and triple, built by the swift.org compiler of the SDK's release
(android-heads.md). A device's signing is
found before the compile, so a device no profile provisions is refused in a
second, not after the build; every
line SwiftPM writes goes to the journal and, as the operation's output, to
the client. A failed compile publishes nothing and says SwiftPM's last
lines. Then it asks SwiftPM where it laid the product (`--show-bin-path`),
assembles the host's artifact in staging and publishes it whole
(apple-bundles.md). `stateui package` (`application/package`) builds for
release unless told otherwise and lays the bundle, made anew, in its
`--output`, else `<workspace>/artifacts/<Name>/<Host>`; a UIKit package is
for the device or simulator `--device` names. A result names the bundle, the
program it starts by, and for a UIKit head the destination it was built for. `stateui run` builds,
then runs the program in the foreground, sharing the terminal, until it ends
or Ctrl+C stops it with everything it started; standard output keeps the
result alone, the build's words going to standard error. The run ends with
the program's status - one a signal ended as 128 and the signal, as a shell
says it - so a crash is never a success.

## Where SwiftPM laid a build

Every build the tool runs - an application's head, a host's tests, the
tool's own release - finds its products where SwiftPM says it laid them:
`swift build --show-bin-path` with the arguments that placed the build (its
package, scratch, configuration, triple and SDK), one step for all of them
(`ProductFolder.swift`). The folder is the last line of SwiftPM's standard
output; what it writes to its errors - a warning about an unhandled file - is
never taken for it. The answer is a step of the build, not a query: SwiftPM
reads the whole package graph again, which a busy machine takes more than
half a minute to do, so it has the limit any build step has, five minutes.
Where SwiftPM names no folder, the build fails saying what SwiftPM said and
how it ended - its status, a signal, the limit it ran past - and never as a
test phase failed without a word.

## A package

A package is laid, made anew, in a folder that stands empty or where a
package was laid before - the `.stateui-package` it holds names the head
laid there. A folder holding anything else is refused (`ALREADY_EXISTS`),
and so is the application's folder, its project's or its checkout's, or a
folder holding one of them (`INVALID_CONFIGURATION`): what stood there stays.
The folder is judged before the build, so a refused package costs no
build and leaves no half-laid folder, and again as the package is laid: what
came to stand in it while the build ran stays, and the package is refused.
Only a package's own folder is taken away; an empty one is kept and filled
(`PackageOutput`).

## The operation journal

A connection keeps its operations in memory; what stays is the project's
journal (`OperationJournal`): `<root>/.stateui/operations/<id>/` - the root a
workspace's folder, else the application's - with `operation.json` (schema
version 1: the operation, its kind, what was asked, its state, when it started
and ended, the failure) written as it opens and again as it ends, through a
file written beside and moved into place, and `output.log`, what its programs
said. `.stateui/` stands in every workspace's `.gitignore`, and an
application's standing alone. The journal keeps the newest 50: as one opens,
the records beyond them - by when they opened, then by id - go, but one still
running, or a folder whose record is not written yet, which another process
may be opening.

## An artifact published whole

What a build makes is an artifact (`ArtifactStore`): assembled in
`<application>/.build/stateui/staging/<operation>/`, then given its
`artifact.json` - schema version 1: its identifier `<host>-<context
key>-<configuration>`, the operation that made it, when, the application,
the host, configuration and architecture, the product, the programs it
starts by and how it is signed - and moved into
`.build/stateui/artifacts/<identifier>/` in place of the last, which waits
aside until the new one stands. A failed operation drops its staging and
never touches the last artifact, so nothing ever runs or packages what an
earlier build left after a later one failed. On Windows a folder's move is
asked again, every quarter second for up to 30 s, where the system refuses
it: a scanner reading a program just written holds it for a moment, and the
move is refused for as long.
