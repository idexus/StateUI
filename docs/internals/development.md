# Project structure and development

For whoever changes StateUI: the library, a host, the tool, the Gallery or the
editor's extension. Building and running an application, the Gallery among
them, is on [the hosts' pages](../hosts/README.md).

| You want to | Do |
| --- | --- |
| find where something is | [Repository layout](#repository-layout) |
| build the tool you work with | [The tool](#the-tool) |
| run the tests your change touches | [Test](#test) |
| add or change a public name | [Changing the public contract](#changing-the-public-contract) |
| write a host's marks again | [Conformance and marks](#conformance-and-marks) |
| add a page to the Gallery | [Adding a sample](#adding-a-sample) |
| know why a test you never wrote is red | [What the tests hold](#what-the-tests-hold) |
| see what a render costs | [Diagnostics](#diagnostics) |

## Repository layout

```text
Package.swift                      StateUI's core package, its sources in lib/StateUI/Core
lib/StateUI/Core/                  platform-neutral StateUI, its tests and their shared support
lib/StateUI/Foundation/            StateUIFoundation: the platform's C library, the model's days, times and zones
lib/StateUI/StateUI.Host/          the host layer every host stands on, and its tests
lib/StateUI/StateUI.Apple/         what the AppKit and UIKit hosts share: maps, the web view, requests, the system's facts
lib/StateUI/StateUI.AppKit/        the AppKit host and its tests
lib/StateUI/StateUI.UIKit/         the UIKit host, its tests an application of their own
lib/StateUI/StateUI.Android/       the Android Views host, its Java layer and its tests
lib/StateUI/StateUI.WinUI/         the WinUI host and its C++/WinRT relay; its tests in Testing/
lib/StateUI/StateUI.GTK/           the GTK host, Swift over GTK's C API; its tests in Testing/
lib/StateUI/StateUI.Web/           the Web host and its JavaScript relay; its tests in Testing/
lib/StateUI/StateUI.Conformance/   the conformance suite every host's tests run
lib/StateUI/StateUI.Testing/       StateUITesting, what an application's tests show and use its pages through
lib/StateUI/exports/               the records: the public API, what each host declares and proves, the offline reference
lib/StateUI.Head/                  the package that brings each application's head its host
lib/Extensions/CapacityKit/        a separate Swift package using the public API for animated capacity gauges
lib/Backends/                      one element on one host, its engine not shipped: WebView.GTK, WebView.WinUI
tools/StateUI.CLI/                 the stateui tool
editors/VSCode/                    the VS Code extension
apps/Aura/                         a live weather forecast
apps/Gallery/                      the Gallery: every capability of the library, shown; Models/ a package with no interface
apps/HelloWorld/                   the small application every new one is made from
apps/Notes/                        a Mac notebook from the authoring guide
apps/PackLight/                    a packing list and public API compatibility client
apps/Studio/                       a document editor built from the public blocks alone
docs/                              this handbook
```

The core takes one type of Foundation, `Date`, in the three sources of the
pickers of a moment. Neither it nor the host layer imports a platform's
interface framework: those stay inside the host packages and the heads.

An application's package declares the six hosts' traits, and each of its heads
builds it with one of them
([Where each thing goes](../hosts/README.md#where-each-thing-goes)). A build
of the application's own package enables none, so a portable test run
resolves no host. `NativeProjectTests` refuses a mention of a host outside its
condition in the shared sources. The packages and what crosses between them are
drawn in [the design notes](../design/architecture.md#the-packages).

## The tool

`stateui` does the repository's work too: its suites, marks, API records and
documents, under `stateui repo`. Build it from the checkout and put it on the
search path, a folder such as `~/.local/bin`:

```bash
swift build -c release --package-path tools/StateUI.CLI
mkdir -p ~/.local/bin
ln -sf "$(swift build -c release --package-path tools/StateUI.CLI --show-bin-path)/stateui" ~/.local/bin/stateui
```

On Windows the program is `stateui.exe`, and its folder joins the user's
search path:

```powershell
swift build -c release --package-path tools\StateUI.CLI
$bin = swift build -c release --package-path tools\StateUI.CLI --show-bin-path
[Environment]::SetEnvironmentVariable("Path", [Environment]::GetEnvironmentVariable("Path", "User") + ";$bin", "User")
$env:Path += ";$bin"
```

After pulling or changing the tool, the first line alone renews it.

### Testing the CLI

From the repository root:

```bash
stateui repo test --suite tool
stateui repo test --suite tool --filter RepoCommandTests,PackageTestsTests
```

Where the tool has never been built here, or does not start, SwiftPM tests it
directly. It is the one place that calls SwiftPM's tests by hand:

```bash
swift test --package-path tools/StateUI.CLI
```

It runs `StateUICLITests`, `StateUIToolingTests` and
`StateUIToolingProtocolTests`. If a protocol message changes, also run
`npm run test:tooling` in `editors/VSCode`, after `npm ci`.

## Build

The tool builds every application, the Gallery included, by the command on
[each host's page](../hosts/README.md#the-commands-on-every-host).

- **Builds run side by side.** Each holds the SwiftPM folder it writes, and a
  second build in the same folder waits and says for whom
  ([Builds side by side](../design/tooling/builds.md#builds-side-by-side)). A
  direct `swift build` takes no such lock.
- **A suite must build without a warning.** An incremental build hides them,
  so look for warnings in a scratch folder of its own.
- **The toolchains, systems and devices** the suites pass on are in
  [Tested setups](tested-setups.md).

## Test

Work from the checkout or a folder inside it.

| You want to | Write |
| --- | --- |
| see the suites | `stateui repo test --list` |
| see one suite's tests, which may build it | `stateui repo test --suite core --list` |
| run the classes you touched | `stateui repo test --suite core --filter PageTests,ArrangementWrapperTests` |
| run one test | `stateui repo test --suite core --filter PageTests/testAPageValueFromAStateIsAChannel` |
| run a host's tests | `stateui repo test --suite host:appkit` |
| run one conformance family on a host | `stateui repo test --suite host:appkit --filter Button` |
| run every suite any machine runs | `stateui repo test --plan portable` |
| run this machine's host suites | `stateui repo test --plan native` |

**A filter takes exact names**, a comma apart: a class, `Class/test`, or, on a
host, a conformance family. Every name must match a test, or the run fails. A
plan takes no filter: filter one suite.

The portable suites:

| Suite | What it proves |
| --- | --- |
| `core` | what the library decides, on the typed patch a host is handed |
| `host-layer` | the rules every host shares, with no toolkit; its benchmarks hold the work of five gestures by count |
| `conformance` | that every member of a contract has its case, and the runner itself |
| `testing` | the test window an application's tests use, and the recipes of the handbook |
| `capacitykit` | an independent extension and its CapacityLab test application |
| `aura`, `gallery`, `helloworld`, `notes`, `packlight`, `studio` | the applications, including the Gallery’s handbook examples and PackLight’s public API checks |
| `tool` | the `stateui` tool |

`--configuration release` and `--thread-sanitizer` are for a suite of this
machine's own. A race found by Thread Sanitizer fails the run; use it on macOS,
since on Linux it cannot see through a `Mutex`:

```bash
stateui repo test --suite host-layer --configuration release --filter StateUIHostBenchmarks
stateui repo test --suite testing --thread-sanitizer
```

A passing suite proves the contract it covers, not that a platform draws it
well. See a visible change in the running Gallery, on each platform it
reaches.

### A host's suite

`stateui repo test --suite host:<host>` runs the host's own tests, then its
conformance families held to their recorded marks, then holds its public
facade to its API record. Nothing is written.

| Suite | Runs on | What is its own |
| --- | --- | --- |
| `host:appkit` | macOS | |
| `host:uikit` | a simulator, `--device "iPhone 18 Pro"`, else the one booted | the suite is an application of tests, run with the simulator's accessibility on, as VoiceOver has it |
| `host:android` | a device or an emulator, `--device emulator-5554` | a test APK; every test stands in its class's `allTests` and every class in `AndroidTestRunner.swift`, or the run is refused |
| `host:winui` | Windows, on its desktop | every test in a process of its own; the conformance families, some fifteen minutes of them, run only where `--filter` names them |
| `host:gtk` | Linux, in a desktop session | the web view's backend is registered; a case that writes a selection or the clipboard waits up to three seconds for its window to be active, as Wayland asks |
| `host:web` | macOS or Linux, with Node.js 20 or newer and Chrome or Chromium | the host's own tests in Node over a small page of its own, then what needs a browser, headless; `STATEUI_BROWSER` names another browser |

Why each runs so: [the repository's own
work](../design/tooling/repository.md#a-hosts-suite).

The Android suite can be built on one machine and run on another, as CI does:
`--build-only --architecture x86_64` builds the test APK and says its folder,
and `--artifact <folder>` runs it.

### Where a new test goes

| The test | Put it |
| --- | --- |
| of what executing the contract does | in the element's conformance family, `lib/StateUI/StateUI.Conformance`: one case, run by all six hosts |
| of a rule hosts share | in the host layer's tests |
| of a host's look, its runtime or its toolkit's traps | in that host's tests |
| of anything else | in the package that owns the code |
| on Android | also in the class's `allTests`, and a new class in `AndroidTestRunner.swift` |
| on the Web, needing a browser | its class also in [the ordered list](../../lib/StateUI/StateUI.Web/Testing/browser-tests.json), touch screens before the desktop's pointer |
| in a new suite | with its package and runner in [the checkout's manifest](../design/tooling/repository.md#test-manifest) |

A test that a named check runs - the documentation's, the samples', the API's -
has its role in `stateui-tests.json`: rename both in one commit.

### On another machine

A guest of a Mac and a [machine paired](../hosts/another-machine.md) run
suites too. The checkout is copied there, the machine's own `stateui` runs
them, and its marks come back:

```bash
stateui repo test --suite host:gtk --device Ubuntu
stateui repo test --plan portable --device "Windows 11"
stateui repo conformance run --host gtk --device Ubuntu --changed --record
```

### In VS Code

In a StateUI checkout the extension does more than [its
page](../editors/VSCode/README.md) says to an application's author:

| Command | What it does |
| --- | --- |
| **StateUI: Run Tests** | the core, the applications, and the chosen host's own suite, one after another |
| **StateUI: Conformance - Rebuild all**, **Rebuild changed** | the chosen host's marks, with `--all` or `--changed`, and the documents rendered |
| **StateUI: Reinstall VS Code Extension** | packages the extension from `editors/VSCode` and installs it, as `stateui repo integration install --editor vscode` does |

After a change to the extension, reinstall it; after one to the protocol, build
the tool again too.

## Conformance and marks

What executing the contract does is proved once, as a conformance case: a
family for each element's contract and each tier, a case for every member.
Every host runs the same families through its driver, and what each case said
is a mark in the [control dictionary](../controls/README.md) and the
[platform contract](../platform-contract.md). No mark is written by hand.

| File under `lib/StateUI/exports/` | Holds |
| --- | --- |
| `<host>.txt` | what the host declares it realizes; the Web writes none |
| `marks/<host>/<Family>.txt` | the family's verdicts, one a line, under the revision they were written at |

A run holds what it says to these files and fails where they differ.
`--record` writes them instead, and renders the documents once after:

```bash
stateui repo conformance status
stateui repo conformance run --host appkit --family Button --record
stateui repo conformance run --host appkit --host uikit --host android --host web --changed --record \
    --device "iPhone 18 Pro" --device emulator-5554
stateui repo conformance run --host appkit --host uikit --host android --host winui --host gtk --host web \
    --changed --record --device "iPhone 18 Pro" --device emulator-5554 --device "Windows 11" --device Ubuntu
```

- **`--changed`** takes the families whose verdicts are stale, `--family` the
  ones named, `--all` every one.
- **Several hosts make one round**, run at once. Each device goes to the host
  it belongs to.
- **Raise the family's revision** when a change alters what its cases prove, in
  `lib/StateUI/StateUI.Conformance/revisions.txt`: a line with the family for
  every host, one with a host and the family for that host alone. Its old
  verdicts show ⌛ until the host runs it again.
- **What a registry cannot know is written by hand** in the host's
  `<Host>Realization`, such as `AppKitRealization`: what is missing of a
  member, what the platform never has, what is left to the application or to a
  backend.
- **Render the documents alone** with `stateui repo docs update`, and hold them
  with `stateui repo docs check`.

How a verdict becomes a mark, and which of several counts:
[Marks](../design/contracts/dictionary.md#marks).

## Changing the public contract

One control, property, event or act is one change, through every layer:

1. Decide its name, the same for all platforms, and who owns it. [The rules of
   the public API](api-rules.md) say which shapes are not taken.
2. Declare it in its element's contract: its name, its value's type, its
   layer. Write the public Swift and its `///`.
3. Write what every host shares in the [host layer](host-layer.md) first, with
   its tests. Then each host adds its toolkit's calls.
4. Prove it: a core test on the patch, a conformance case for its effect, and a
   host's own test for its look.
5. Show it in the Gallery, and write it [where it
   belongs](documentation.md) in the handbook.
6. Write the records: the marks of the hosts it reaches, then

   ```bash
   stateui repo api record
   stateui repo docs update
   stateui repo explain record
   ```

   and `stateui repo api record --host <host>` where a host's own facade
   changed.

Taking something away goes the same road: its words, its host code, its tests,
its sample and its pages leave together. No alias stays behind.

## Gallery

The Gallery shows every capability of the library as something to use. Its
examples prove that a state read builds only its reader again, that a bound
state moves without that, and that motion runs in the host.

### Adding a sample

1. Write a `SampleContent` under `apps/Gallery/Sources/Samples/<Group>/`, with
   a unique, stable ID and a short title. Its summary says one thing to try.
2. Register it once in `apps/Gallery/Sources/Gallery/Catalog.swift`. The group
   pages, the navigation and the count on the home page follow.
3. Mark the code its page shows with `// listing: <name>` and
   `// listing: end`: the listing is that code, line by line.
4. Read the notes and the listing's comments against the code, then run
   `stateui repo samples update`, which writes `Listings.swift` and records
   the review. `stateui repo samples check` holds both.

A sample that scrolls or is dragged owns its page, never standing in the page's
scroller. A choice of on or off is a switch, a thing to do a button.

## The offline API reference

`stateui explain` answers an application's author from records under
`lib/StateUI/exports/explain/`. After a change to a public declaration, a
handbook example, a recipe, a sample or a mark, write them again and commit
them with it:

```bash
stateui repo explain record
stateui repo explain check
```

Both need `swift-symbolgraph-extract` beside the compiler. What the records
hold: [The offline reference](../design/tooling/explain.md).

## What the tests hold

The core's tests assert the rule a patch keeps - one changed number sends one
property of one label - and never compare it with a stored copy.

The examples are tests too. Every plain `swift` block of `README.md` and
`docs/`, the design notes aside, is compiled by the Gallery's
`DocumentationExamplesTests` in Swift 6 mode with the application's
`NonisolatedNonsendingByDefault` and `MemberImportVisibility` settings.
A block marked `swift quote` is quoted from a
source or a manifest, and `swift listing <name>` is cut from the Gallery's
marked code, which `SampleListingsTests` holds.

`lib/StateUI/Core/Tests/Project/` guards the repository itself:

| Guard | It holds that |
| --- | --- |
| `APISurfaceTests` | the public API is what its records say, and every public type is named in the handbook |
| `APIAccessTests` | what the library offers to read cannot be written |
| `InitializerParameterNamesTests` | an initializer names a parameter beside another for what it holds |
| `HandlerValuesTests` | a handler an application writes takes one value |
| `SampleKeyCatalogTests` | the handbook's catalog of sample keys is the API's |
| `DocumentationTests` | every public declaration has its `///` |
| `DocumentLinksTests`, `DocumentNamesTests` | every link and anchor leads somewhere; a page is named in lowercase words joined by `-` |
| `DesignNotesTests` | every `Design:` reference resolves, and comments stay under 30% of a file, or within eight lines |
| `LicenseTests` | every source under `lib/`, `editors/` and `tools/` starts with the two SPDX lines |
| `NativeProjectTests` | each host and head keeps its shape, and shared Swift names a host only under its condition |
| `RuntimeArchitectureTests`, `HeldByNumberTests` | a host does not do again what the host layer does, and hands out the one count's numbers |
| `RelayVocabularyTests` | a vocabulary a relay numbers in Java, C or JavaScript is the Swift enum it mirrors |
| `FoundationSurfaceTests` | `StateUIFoundation` offers the C library and the model's types, and nothing else |
| `AppsTests` | every path an application's manifest names resolves, and no two of its pictures share a name |
| `ConformanceCaseTests`, `WaitTests` | a case sees that nothing happened only after a turn, and a wait stops as its condition holds |
| `ReleaseTests`, `ToolchainTests` | every place names one release, one Swift, one Xcode, one NDK and one oldest system |
| `TestingInstructionsTests` | instructions run the tests through `stateui` |
| `VsCodeTests` | every name the VS Code configurations point at exists |

## Diagnostics

The [inspector](../interface/composition-and-identity.md#build-diagnostics)
shows the renders inside a running application, and two switches write the same
as text: `STATEUI_TALLY=1` the running totals, `STATEUI_INSPECT=1` every
render. A third is for work on the library:

`STATEUI_PROBE=1` says, once a second, where the runtime's time goes: for each
stage its milliseconds, how often it ran and its longest run. On the Web it
also says what the page spends.

```bash
STATEUI_PROBE=1 stateui run --project apps/Gallery --host gtk --configuration release
```

Judge speed in a release build. A leak is counted, never read off the
process's memory: the tally's live elements and views come back to the same
numbers after a page is left.

## Package

What the project itself ships:

| What | Made by |
| --- | --- |
| the `stateui` tool, for one system and processor, with its notices and its SHA-256 | `stateui repo distribution package`, into `artifacts/stateui`, read back as it is made |
| the VS Code extension | `stateui repo integration package --editor vscode`, into `artifacts/` |
| the Web's module sizes, held to their budgets | `stateui repo web-size check` |

An application's package is [its host's page's](../hosts/README.md) subject.

## Distribution boundary

StateUI is used as a complete checkout of a release tag, or of a development
tree. The root `Package.swift` is the platform-neutral library; each host is a
sibling package that takes the root by its path, so nobody pulls a toolkit
into the core. On a native platform the head and its host link one dynamic
`StateUI`, so a process holds one runtime; on the Web all of it links into one
module.

A release has one version, stated in `ApplicationInfo.libraryVersion`. The
extension's `package.json`, the published-package line of the root
`Package.swift`, each application's `stateui.json`, the tool's
`Release.version` and the bug report's example name the same one, and
`ReleaseTests` holds them to it.

## Continuous integration

Every workflow that builds or tests runs on each push to `main` and to `code`,
the branch work lands on, and on each pull request. The contributor
agreement's check runs on pull requests and their comments alone.

| Workflow | Runs |
| --- | --- |
| **Core macOS**, **Core Linux**, **Core Windows** | the core, the host layer, the conformance runner, application testing, CapacityKit and all workspace applications. Linux also checks the offline reference and runs the release benchmarks. macOS also runs the libraries under Thread Sanitizer and tests Studio's AppKit head. |
| **AppKit** | the host's suite |
| **UIKit** | the host's suite, on an iPhone and an iPad simulator |
| **Android** | the test APK, Aura and PackLight built on Linux x86_64, then the test APK run on a Linux emulator |
| **WinUI** | the host's suite on Windows |
| **GTK** | the host's suite on Linux |
| **Web** | the host's suite in Node and headless Chrome on Linux, release size budgets and the Aura and PackLight builds |
| **stateui tool** | the tool's suite on macOS, Linux and Windows, the extension's client of it, and the tool's distribution |

A workflow holds every verdict to its mark and writes none. A family whose
verdicts changed fails there: record it on a machine of that platform.
