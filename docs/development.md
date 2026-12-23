# Project structure and development

## Repository layout

```text
Package.swift                      StateUI's core package, its sources in lib/StateUI/Core
lib/StateUI/Core/Sources/          platform-neutral StateUI
lib/StateUI/Core/Tests/            core tests and shared test support
lib/StateUI/Foundation/            StateUIFoundation: the platform's C library, the model's days, times and zones, and their tests
lib/StateUI/StateUI.Host/          the host layer every host stands on, and its tests
lib/StateUI/StateUI.Conformance/   the conformance suite every host's tests run
lib/StateUI/StateUI.Testing/       StateUITesting, what an application's tests show and use its pages through
lib/StateUI/exports/               what each host's runs declare and prove, the marks
lib/StateUI/StateUI.AppKit/        independent AppKit host package and tests
lib/StateUI/StateUI.UIKit/         UIKit host package, its tests an application of their own
lib/StateUI/StateUI.Android/       Android Views host package, its Java layer and tests
lib/StateUI/StateUI.WinUI/         WinUI host package and its C++/WinRT relay
lib/StateUI/StateUI.WinUI/Testing/ its tests, and the driver its conformance runs go through
lib/StateUI/StateUI.GTK/           GTK host package, Swift over GTK's C API
lib/StateUI/StateUI.GTK/Testing/   its tests, and the driver its conformance runs go through
lib/StateUI/StateUI.Web/           Web host package, Swift for WebAssembly over its JavaScript relay
lib/StateUI/StateUI.Web/Testing/   its tests, and the driver its conformance runs go through
lib/StateUI.Head/                  the package that brings each application's head its host
lib/Backends/                      backends: one element on one host, its engine not shipped - WebView.GTK, WebView.WinUI
tools/StateUI.CLI/                 the stateui tool: making, building, running, testing and packaging applications
apps/Gallery/Sources/              platform-neutral Gallery application
apps/Gallery/Platforms/AppKit/     Gallery AppKit head, a package of its own as every head is
apps/Gallery/Platforms/UIKit/      Gallery UIKit head
apps/Gallery/Platforms/Android/    Gallery Android head
apps/Gallery/Platforms/WinUI/      Gallery WinUI head
apps/Gallery/Platforms/GTK/        Gallery GTK head
apps/Gallery/Platforms/Web/        Gallery Web head
apps/Gallery/Tests/                Gallery acceptance tests
apps/HelloWorld/Sources/           small platform-neutral example application
apps/HelloWorld/Tests/             its example test, which every new application starts with: a click in a test window
apps/HelloWorld/Platforms/AppKit/  HelloWorld AppKit head
apps/HelloWorld/Platforms/UIKit/   HelloWorld UIKit head
apps/HelloWorld/Platforms/Android/ HelloWorld Android head
apps/HelloWorld/Platforms/WinUI/   HelloWorld WinUI head
apps/Gallery/Models/               the Gallery's models, a package with no interface
apps/HelloWorld/Platforms/GTK/     HelloWorld GTK head
apps/HelloWorld/Platforms/Web/     HelloWorld Web head
apps/Studio/Sources/               Studio's split document workspace
apps/Studio/Tests/                 Studio's workspace behavior
apps/Studio/Platforms/             Studio's six host heads
editors/VSCode/                    the VS Code extension: new application, build, run, debug and test for every head
```

The core takes one type of Foundation, `Date`, in the three sources of the
pickers of a moment, and neither it nor the host layer imports a platform UI
framework. Application code may import Foundation. Platform frameworks remain inside host packages and
platform entry points.

The root package has three products. An application depends on `StateUI`, a
dynamic library, or on `StateUIStatic` in the one module the Web links; both
hold the module `StateUIFoundation`. A package of models with no interface
depends on `StateUIFoundation` alone
([which product, which import](concepts/environment.md#foundation-boundary)).

Swift written for one host alone stands under the condition named for it:
`#if APPKIT`, `#if UIKIT`, `#if ANDROID`, `#if WINUI`, `#if GTK` and
`#if WEB`, which every build of an application for that host defines through
its manifest, from the one package trait a build names its host by: `AppKit`,
`UIKit`, `Android`, `WinUI`, `GTK` or `Web`. `NativeProjectTests` refuses a
mention of AppKit, WinUI or GTK outside its condition in the core's and the
applications' `Sources/`.

An application's own package is its module and its tests, and declares the
six traits. Each head is a package of its own, `Platforms/<Host>`, which
builds the application with its host's trait -
`.package(name: "HelloWorldUI", path: "../..", traits: ["AppKit"])` - and
depends on `lib/StateUI.Head` with the same trait, which brings the
`StateUIAppKit` host; no head names a host package itself. The trait defines
`APPKIT` for every module of the application. A build of the application's
own package enables none, so its portable test suite resolves no host package and
compiles no line of one host's half, and a head's folder needs no condition
inside it. A trait is declared, never inherited: Xcode, the language server
and SwiftPM's caches all see it.

An application may declare traits of its own beside the six - a sample left
out of a build, a provider linked into one. Its head declares the trait and
hands it on to the application,
`traits: ["Web", .trait(name: "WebMap", condition: .when(traits: ["WebMap"]))]`,
and a build enables it by name: `stateui run --host web --trait WebMap`, the
same for `stateui build` and `stateui package`. A build with a trait is
published apart from the build without it.

The `stateui` tool, and the AppKit tasks, which call it, build a head by its
package. The editor indexes the application with the trait of the host chosen
in its status bar, and that host's head by its package
([StateUI for VS Code](editors/VSCode/README.md#the-host)).

## Gallery

Gallery is the acceptance surface for the element contracts. Its examples
show behavior directly and keep on-screen prose to a title and, when needed,
one short instruction.

Across the catalog, applicable examples prove:

- a state read rebuilding only its reader;
- a host-carried binding updating without that rebuild;
- a state's motion channel and host-side motion.

Detailed teaching belongs in the Markdown documentation and public `///`
comments. A sample outside the active contract does not remain in the catalog.

### Adding a sample

A sample is a `SampleContent` under
`apps/Gallery/Sources/Samples/<Group>/`. Register it once in
`apps/Gallery/Sources/Gallery/Catalog.swift`; group pages, navigation, and the
home count derive from that catalog.

A sample's listing is cut from its running code by `// listing: <name>` …
`// listing: end`, every line of it as it is written. Once its
notes and the comments in its listings are read against the code,
`stateui repo samples update` writes `Listings.swift` and records the
review. Run `stateui repo samples check` to verify both. Give the sample
a unique stable ID and a short title. Its summary describes one action
or result.

A sample that owns vertical scrolling or a continuous drag must own its page
viewport; do not nest it under the page's scroller. Boolean choices are
switches and momentary actions are buttons. Add group artwork only when a new
contract category genuinely needs a group; resources and catalog reachability
are checked by `GalleryTests`.

## Changing the public contract

Treat one control, property, event, or host action as one vertical change:

1. Decide its cross-platform semantic name and ownership.
2. Add or change the public Swift declaration and its `///` documentation.
3. Declare the member in its element's contract - its name, its value's type
   and its layer; its host-SPI token follows from the member.
4. Decide what of it every host shares and write that part in the host layer
   first, with its pure tests ([host layer](internals/host-layer.md)); then implement
   every host claimed by the change, keeping native adapters thin.
5. Add focused core tests and direct native-host tests, and a conformance case
   where executing the contract shows the effect.
6. Add or update the smallest Gallery demonstration and handbook section.
7. Record each host's conformance results with `stateui repo conformance run`
   and `--record`. The host writes its declaration,
   `lib/StateUI/exports/<host>.txt` - `appkit`, `uikit`, `android`, `winui`,
   `gtk` - and its conformance verdicts, and the contracts name each member's
   owner when the documents are rendered. What a registry cannot know stays
   written by hand, in the host's `<Host>Realization` - `AppKitRealization`,
   `UIKitRealization`, `AndroidRealization`, `WinUIRealization`,
   `GTKRealization`, `WebRealization` - every judgment: a partial record
   saying what is missing, what a host realizes none of, what it leaves to the
   application or to a backend, and what it presents with no view of its own.
   Where the change alters what a family's cases prove, raise the family's
   revision first. Then `stateui repo docs update` writes `docs/controls/`
   and the tables of `platform-contract.md`.
   [Conformance and marks](#conformance-and-marks)
   walks through it.

Removing a capability follows the same path: remove stale vocabulary, host
branches, tests, samples, and documentation together. Do not leave an inert
modifier or compatibility alias unless compatibility is itself an explicit
contract.

## The tool

`stateui` makes, builds, runs, tests and packages applications, and does the
repository's own work - its suites, marks, API records and documents. It is
the package `tools/StateUI.CLI`, built from the checkout and put on the search
path:

```bash
swift build -c release --package-path tools/StateUI.CLI
mkdir -p ~/.local/bin
ln -sf "$(swift build -c release --package-path tools/StateUI.CLI --show-bin-path)/stateui" ~/.local/bin/stateui
```

`~/.local/bin` is a folder the search path has to hold. On Windows the program
is `stateui.exe`, and its folder joins the user's search path:

```powershell
swift build -c release --package-path tools\StateUI.CLI
$bin = swift build -c release --package-path tools\StateUI.CLI --show-bin-path
[Environment]::SetEnvironmentVariable("Path", [Environment]::GetEnvironmentVariable("Path", "User") + ";$bin", "User")
$env:Path += ";$bin"
```

The link and the folder name the build, so after pulling, the first command
alone renews the tool. Its distribution -
the program for one system and architecture with its license and notices, the
Swift runtime linked in where the system has none - is made and read back by

```bash
stateui repo distribution package
```

into `artifacts/stateui`: `stateui-<release>-<system>-<architecture>.tar.gz`
(`.zip` on Windows) and its `.sha256`. Unpacked anywhere, its `bin` on the
search path, it needs no Swift; the tool's workflow keeps one for macOS, Linux
and Windows from every run. `stateui doctor` says what each host needs of the
machine - `stateui doctor --host gtk --device "Ubuntu 26"` of a Parallels guest
of a Mac a GTK or WinUI head is built in, whose own stateui
`stateui guest prepare --device "Ubuntu 26"` lays.

### Testing the CLI

From the repository root, run the tool's own tests with the installed
`stateui`. The first command runs all three test targets in
`tools/StateUI.CLI`. The second selects the command parser and package
selection tests.

```bash
stateui repo test --suite tool
stateui repo test --suite tool --filter RepoCommandTests,PackageTestsTests
```

If you are building the CLI for the first time, or the installed tool
cannot start, use SwiftPM directly to build and test the CLI in this checkout.

```bash
swift test --package-path tools/StateUI.CLI
```

Check the exit status and the results for `StateUICLITests`,
`StateUIToolingTests` and `StateUIToolingProtocolTests`. If a protocol
message changes, also run `npm run test:tooling` in `editors/VSCode`
after `npm ci` to verify the editor client.

## Build

The AppKit host requires macOS 26.4 or newer and Xcode 27, with its Swift 6.4.

Build the runnable Gallery bundle:

```bash
stateui build --project apps/Gallery --host appkit
```

Build and start the smaller example:

```bash
stateui run --project apps/HelloWorld --host appkit
```

In VS Code, **StateUI: Debug** and **StateUI: Release** build and start the
application chosen in the StateUI extension's status bar, on the host chosen
there ([StateUI for VS Code](editors/VSCode/README.md)). The Gallery's
build, and every application's, assembles its resources, icon, runtime
libraries, `Info.plist` and ad-hoc signature.

The UIKit host builds on macOS with the same Xcode and its iOS 26.4 or
newer simulator runtime, for iOS and iPadOS 26.4 or newer. An application's UIKit
head is built as an application bundle, installed on an iOS simulator -
booted first where it is not - or on an iPhone or iPad of this Mac's, and
started by the tool:

```bash
stateui run --project apps/HelloWorld --host uikit --device "iPhone 18 Pro"
```

A simulator is named by its name or its UDID, a device by its name or its
identifier (`stateui devices --host uikit` lists them); with none named, the
simulator booted runs it, else an iPhone. Ctrl+C ends the application.
[UIKit host](hosts/uikit.md) lists what it needs and what it builds.

The Android Views host builds on macOS with the swift.org toolchain, the Swift
SDK for Android, the NDK r30 and JDK 21. An application's Android head is
built, installed and started on a device by the tool:

```bash
stateui run --project apps/HelloWorld --host android --device emulator-5554
```

[Android Views host](hosts/android.md) lists what it needs and what it builds.

The WinUI host builds on Windows with the swift.org toolchain and Visual
Studio's C++ tools; the tool fetches C++/WinRT and the Windows App SDK itself.
An application's WinUI head is built and started by the tool:

```powershell
stateui run --project apps\HelloWorld --host winui
```

[WinUI host](hosts/winui.md) lists what it needs and what it builds.

The GTK host builds on Linux with the swift.org toolchain, GTK 4 and
libadwaita. An application's GTK head is built, installed for the user and
started by the tool:

```bash
stateui run --project apps/HelloWorld --host gtk
```

[GTK host](hosts/gtk.md) lists what it needs and what it builds.

The Web host builds on macOS and Linux with swift.org's Swift 6.4.2
toolchain and its Swift SDK for WebAssembly. An application's Web head is
built, its page served and opened in a browser by the tool:

```bash
stateui run --project apps/HelloWorld --host web
```

[Web host](hosts/web.md) lists what it needs and what it builds.

## Package

`stateui package` builds an application's head for release and lays it, with
what it runs with, in a folder it makes anew:

```bash
stateui package --project apps/Gallery --host appkit
stateui package --project apps/Gallery --host uikit --device <device-udid>
stateui package --project apps/Gallery --host android --device emulator-5554
stateui package --project apps/Gallery --host gtk
stateui package --project apps/Gallery --host web
stateui package --project apps/Gallery --host winui --architecture x86_64 --output artifacts/Gallery/WinUI/x64
```

- AppKit, the application bundle;
- UIKit, an application bundle for the device named - a simulator, or an
  iPhone or iPad it is signed for;
- Android, the APK, for the ABI of the device named;
- WinUI, everything the head runs with - StateUI, the Windows App SDK, the
  Swift and C++ runtimes of its architecture, its pictures - so the folder
  runs on a Windows machine with none of them installed;
- GTK, the head, the StateUI libraries it links, and its pictures;
- Web, the page: `index.html` with the head the application gives it, the
  relay and its style sheet, the module, the application's own scripts and its
  pictures - a folder any web server serves as it is.

In VS Code, **StateUI: Package** has the tool package the chosen application
and lays it in `artifacts/<application>/<platform>` of its workspace - the
folder of the stateui-workspace.json listing it, a checkout's or a project
group's. A WinUI head is laid per architecture, in
`artifacts/<application>/WinUI/<architecture>`: this machine's own, and on an
ARM64 machine x64 too, which Windows runs emulated. Git leaves `artifacts/`
out.

## Test

Start in the checkout or a folder inside it. List the plans, expand a
package suite, then select classes or a method. Listing individual tests
can build the package.

```bash
stateui repo test --list
stateui repo test --suite core --list --format json
stateui repo test --suite core --filter PageTests,ArrangementWrapperTests
stateui repo test --suite core --filter PageTests/testAPageValueFromAStateIsAChannel
stateui repo test --suite testing --filter DraftTests/testEmpty
```

A plan groups suites. Filter one suite directly. Separate exact names with
commas and join a class and method with a slash. Every requested name must
match. A host family selects all of its numbered parts. For a package,
`--test-id` accepts an ID from its list. Use `--format json` for selected
IDs and each step's `status` (`passed`, `skipped`, or `failed`). A skipped
test counts as a result and does not fail the command. An empty selection
or a missing result fails the command.

Add ordinary tests directly to their test target. For a new suite, declare
its package and runner in [the checkout's manifest](design/tooling/repository.md#test-manifest).
Keep device registration in the host package. No tool rebuild is needed.

| Where a case runs | How to add it |
|---|---|
| SwiftPM, AppKit, GTK, WinUI | Add the test to the owning test target. WinUI isolates each test and runs conformance only on request. |
| UIKit | Add an XCTestCase subclass to the simulator test application. Its runner discovers the test methods. |
| Android | Register the method in the class’s `allTests` and a new class in the Android test runner. The suite checks registration. |
| Web | Add the test to the Web test target. Add a browser-only class to [the ordered list](../lib/StateUI/StateUI.Web/Testing/browser-tests.json). |
| Documentation, samples and API checks | When renaming a class or method that serves a named check, update its role in `stateui-tests.json` in the same commit. |

For [application tests](interface/testing.md#run-a-test-in-your-application),
use `stateui test list` and `stateui test run`. To test the tool itself,
see [Testing the CLI](#testing-the-cli).

For a local SwiftPM suite, `--configuration release` selects an optimized
build. A filter can name a whole test module, such as `StateUIHostBenchmarks`.
Class and method names take precedence. On macOS, `--thread-sanitizer`
checks for data races using a separate build folder under `.build/tsan`.

```bash
stateui repo test --suite host-layer --configuration release --filter StateUIHostBenchmarks
stateui repo test --suite testing --thread-sanitizer
```

`stateui repo test --plan portable` runs the owner packages' suites every
machine runs, each apart; `--plan native` this machine's host suites, and on a
Mac the Gallery, HelloWorld and Studio again with the trait `AppKit`,
on a build directory of their own:

```bash
stateui repo test --plan portable
stateui repo test --plan native --suite host:appkit
stateui repo test --plan native --suite apps:appkit
```

The first suite covers core semantics and the typed boundary. The host
layer's suite proves the rules every host shares, pure, with no toolkit. The
conformance package's own tests prove its runner and that every member has
its case; each host's suite runs the cases themselves. The application-testing
package's suite proves its window, interaction, and teardown behavior; building
it as an application's dependency does not run those tests. The AppKit suite
drives native AppKit objects. The Gallery's treats Gallery as application behavior
and compiles the documentation examples. HelloWorld's holds one example test,
which a new application starts with: its page shown in a test window, its
button clicked. In VS Code, **StateUI: Run Tests**
runs them as the chosen host.

Each host suite runs its tests and its conformance cases. For AppKit,
run the full suite or select its conformance class.

```bash
stateui repo test --suite host:appkit
stateui repo test --suite host:appkit --filter AppKitConformanceTests
```

The UIKit host's suite is an application of its own, built, installed on an
iOS simulator and run there - every verdict held, then its API records; with
no simulator named, the one booted, else an iPhone:

```bash
stateui repo test --suite host:uikit --device "iPhone 18 Pro"
```

The Android Views host's suite runs on a device, in a test APK - every
verdict held, then its API record:

```bash
stateui repo test --suite host:android --device emulator-5554
```

`--filter <names>` narrows a UIKit or an Android run as it narrows every
suite: exact names a comma apart, `Class/test` for one test, and each must
match.

The WinUI host's suite runs on Windows, the Windows App SDK laid beside its
test runner first, every test in a process of its own: the foundation's
Windows tests, the host's own, then its API records. The conformance families
- some fifteen minutes - run where `--filter` names them:

```powershell
stateui repo test --suite host:winui
stateui repo test --suite host:winui --filter WinUIConformanceTests
stateui repo test --suite host:winui --filter WinUIConformanceTests/testButton
```

The GTK host's suite runs on Linux, in a desktop session whose display shows
its windows - the foundation's Linux tests, the host's, every verdict held,
then its API records:

```bash
stateui repo test --suite host:gtk
```

The Web host's suite is built for WebAssembly from
`lib/StateUI/StateUI.Web/Testing`: its API record held, the host's own tests
run in Node, then the conformance families and the host's tests that need a
browser's own page in a headless Google Chrome or Chromium, every verdict
held. `stateui repo web-size check` builds each application's release module and holds
it within its budget:

```bash
stateui repo test --suite host:web
stateui repo web-size check
```

A passing unit suite does not prove native drawing or interaction. Exercise a
user-visible change in the running Gallery on the affected platform. Run only
one application build at a time because Swift build directories are shared by
the package graph.

On GitHub each suite has a workflow of its own, so each shows its own state,
the core apart from the hosts: **Core macOS**, **Core Linux** and **Core
Windows** (`build-mac.yml`, `build-linux.yml`, `build-windows.yml` - the core,
the host layer, the conformance runner and the application-testing package,
and the Gallery, HelloWorld and Studio), and one for each host - **AppKit**, **UIKit**
(an iPhone and an iPad simulator),
**Android** (the test APK built on macOS, run on a Linux emulator), **WinUI**,
**GTK** and **Web** - and **stateui tool** (`cli.yml`), the tool's suites on
macOS, Linux and Windows with the editor extension's client of it. **Core
macOS** runs the core, the host layer, the
conformance runner and the application-testing package once more under
Thread Sanitizer. A detected race fails the run. On Linux the sanitizer
cannot see through a `Mutex` and reports every guarded access.
A host's workflow holds every conformance verdict to its marks and never
writes them: a family whose verdicts changed fails there, and its marks are
written again on that platform's machine. The Web's workflow runs the host's
own tests in Node and every conformance family in a headless browser; its
marks are written on a Mac by
`stateui repo conformance run --host web --all --record`.

### Conformance and marks

What executing the contract does is proved once, as a conformance case in
`lib/StateUI/StateUI.Conformance`: a family for each element contract and
each tier, with a case for every member. Every host's suite runs the families
through its driver, and what each case said is a mark in the [platform
contract](platform-contract.md) and the [control
dictionary](controls/README.md). No mark is written by hand: each is the
verdict of a run.

A host's run holds what it says to `lib/StateUI/exports/`, and fails where the
two differ:

- `lib/StateUI/exports/<host>.txt` - what the host declares it realizes, from
  its registry;
- `lib/StateUI/exports/marks/<host>/<Family>.txt` - a family's verdicts, one a
  line, under `# revision <every>.<host>`.

`stateui repo conformance run --record` writes them instead. The revision is
the family's in `lib/StateUI/StateUI.Conformance/revisions.txt`: a line naming
the family alone is its revision on every host, a line naming a host and the
family that host's own, 1 where no line names it. `stateui repo conformance
status` says, family by family, where each host's verdicts stand. A change that
alters what a family's cases prove raises its revision there - the host's own
line where one host's change alone does - and every verdict written at another
revision shows ⌛ until its host runs the family again.

A host's marks are written again, then the documents rendered from them - on
AppKit, every family, or only the stale ones, or those named:

```bash
stateui repo conformance run --host appkit --all --record
stateui repo conformance run --host appkit --changed --record
stateui repo conformance run --host uikit --family Button --record --device "iPhone 18 Pro"
```

Several hosts named make one round: they run at once, and the documents are
rendered once after them - each device goes to the host it is a device of,
and a host worked on another machine names that machine as its device:

```bash
stateui repo conformance run --host appkit --host uikit --host android --host web --changed --record \
    --device "iPhone 18 Pro" --device emulator-5554
stateui repo conformance run --host appkit --host uikit --host android --host winui --host gtk --host web \
    --changed --record --device "iPhone 18 Pro" --device emulator-5554 --device "Windows 11" --device Ubuntu
```

The run's last phase writes the tables of `docs/platform-contract.md` and the
pages of `docs/controls/` from the contracts and every host's verdicts
(`stateui repo docs update`). Without `--record`, the verdicts are held to the
marks, and `ControlDictionaryTests` refuses a document that differs from what
they render, a line that is no verdict, and a verdict on what no contract
declares.

In VS Code, **StateUI: Conformance - Rebuild all** and **Rebuild changed** run
the same, as the chosen host - a UIKit or an Android rebuild on the device
chosen in the status bar.
[Reading the matrix](platform-contract.md#reading-the-matrix) says what each
mark means.

## The offline API reference

Run `stateui repo explain record` after changing public declarations, the
handbook examples, recipes, Gallery samples or platform evidence. Commit
the records under `lib/StateUI/exports/explain/` with their inputs. Verify
them with `stateui repo explain check`. Both commands need
`swift-symbolgraph-extract` beside the selected compiler. On macOS the
system Swift tools use the Xcode selected by `xcrun`.
The [authoring guide](authoring/README.md#look-up-a-symbol-offline)
shows how to read a symbol from an application. The [record format](design/tooling/explain.md)
describes the inputs and checks.

## What the tests hold

The core's tests assert on the typed patch a host is handed, each by the rule
it keeps - one changed number sends one property of one label, every control
carries only the members its contract declares - rather than comparing it
with a stored copy. A failing assertion names what changed and why it
matters; a deliberate change updates the assertion that states it.

The documentation examples are another executable check. Every exact
`swift` fence in `README.md` and the handbook under `docs/` - the design notes
of `docs/design/` and the pictures of `docs/assets/` aside, which hold no
application code - is type-checked by the Gallery's `DocumentationExamplesTests`.
Mark a deliberately partial declaration or manifest as `swift quote`; keep
copyable application examples as plain `swift` so API drift fails visibly.

The core's suite also guards the project itself, in
`lib/StateUI/Core/Tests/Project/`:

- `APISurfaceTests` - the public API stands as its two records say, what an
  application writes and what an extension writes;
- `AppsTests` - every path an application's manifest names resolves, and the
  scaffolder makes a new application from `apps/HelloWorld`;
- `ConformanceCaseTests` - a conformance case sees that nothing happened only
  after a turn of the pump, and waits on the clock only for another process;
- `DocumentLinksTests` - every relative link in every Markdown document of
  the repository names a file or a folder that exists;
- `DocumentNamesTests` - every page under `docs/` is named in lowercase words
  joined by `-`, a folder's own page `README.md`, and a page of the control
  dictionary as its contract's type;
- `ReleaseTests` - every place that names the release names the one
  `editors/VSCode/package.json` states ([Distribution
  boundary](#distribution-boundary));
- `LicenseTests` - every source under `lib/`, `editors/` and `tools/` - Swift,
  Java, Gradle, TypeScript, JavaScript, C and C++, `Package.swift` aside -
  starts with the two SPDX lines;
- `DocumentationTests` - every public declaration of the library has its
  `///`;
- `FoundationSurfaceTests` - `StateUIFoundation` offers the platform's C
  library and the model's four types, and nothing else;
- `HeldByNumberTests` - every number a host hands out is the process's one
  count's, and what a host holds by number stands in the shared tables;
- `DesignNotesTests` - every `Design:` reference in the Swift sources of the
  library, the hosts, the backends, the tool and the tests names a note and a
  heading that exist, and in the Swift sources of the library, the host layer, every host
  and backend, the conformance runner and the tool, comments stay under
  30% of each file's lines - or within eight lines, where 30% is fewer - a
  public declaration's `///` and the license header not counted;
- `NativeProjectTests` - each host package and head keeps its shape, and
  shared Swift names a host only under its condition;
- `RelayVocabularyTests` - every closed vocabulary a relay numbers by hand in
  Java, C or JavaScript stands name for name and number for number with the
  Swift enum it mirrors;
- `RuntimeArchitectureTests` - each host holds only what its toolkit makes it
  write, and does not do again what the host layer does;
- `ToolchainTests` - every place that names the Swift release, the Xcode, the
  NDK and the oldest system names the same one;
- `VsCodeTests` - every name the VS Code configurations point at, in another
  file or a script, exists;
- `WaitTests` - a wait asks its condition once a step and stops as it holds.

## Diagnostics

The inspector and three switches say what each render costs and builds. None
records anything while it is off.

The inspector shows the renders inside the running application: each one's
cause, its road, the time Swift took to describe it and the host to apply it,
and the composed views it built and carried; a render selected shows its tree of
composed views, each with its time. An application's own ⓘ is a `Button` doing
`window.toggleDebugInspector()` - `window` the session a view reads with
`@Environment(\.window)` - on a page's bar or anywhere a view goes. The ⓘ
opens its scene's inspector along the bottom of its window, folded to one line;
opened out, it can dock at the side on a desktop or a tablet.
`window.debugInspector = .side` opens it from code, and `nil` closes it. A scene that declares
`Window(.debugInspector) { DebugInspector() }` can show it in a window of its
own, where the platform opens windows.

The switches write what the runtime does as text to the standard error, which
an Android application sends to logcat:

- `STATEUI_TALLY=1` - the running totals: messages applied, controls made and
  kept, renders, the elements alive, the runs under way or waiting and the host's
  own views alive, the numbers that tell a page left in memory from one let go;
- `STATEUI_INSPECT=1` - every render the inspector records, from the first;
- `STATEUI_PROBE=1` - where the runtime's time goes, stage by stage: each
  stage's milliseconds in the last second, how often it ran and its longest
  run, one line a second (`HostProbe`); on the Web also what the page spends,
  second by second, as `?STATEUI_PROBE=1` in its address.

The host layer's runtime reads them from the process's environment as it
starts (`Diagnostics`), so they hold on every host. `stateui run` hands
every `STATEUI_` variable of the shell that runs it to the application on
every host - on a simulator, a device, Android and the Web too, the Web's as a
parameter of the page's address:

```bash
STATEUI_TALLY=1 stateui run --project apps/Gallery --host gtk
```

[Build diagnostics](interface/composition-and-identity.md#build-diagnostics)
covers the first two, and `debugInfo()`, which says why the composed view it is called
in is being built.

## Distribution boundary

The repository-root `Package.swift` is the package boundary for the
platform-neutral `StateUI` product. Native hosts remain sibling packages so a
consumer selects a toolkit without pulling it into the core. The supported
installation is a complete checkout of a release tag or a local development
tree. Each host and backend uses the root checkout as a local dependency, and
`StateUI.Head` selects the application's host. A
[project group](editors/VSCode/README.md#a-project-group)
keeps applications outside the checkout while naming it by path, and the
`stateui` tool builds them with it.

Every native head and its host link the same dynamic `StateUI` product, so one
process holds one runtime. The Web build compiles the application, StateUI and
its host into one WebAssembly module.

A release has one version, stated in the library's own
`ApplicationInfo.libraryVersion`. Every other place that names it - the
editor extension's `editors/VSCode/package.json`, the published-package line
in the root `Package.swift`, each application's `stateui.json` - the version
every head of it carries - the `stateui` tool's `Release.version`, which the
UIKit and Android hosts' test applications carry, the bug report's example -
names the same one, and `ReleaseTests` holds them to it.
