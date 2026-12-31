# StateUI for VS Code

The StateUI extension builds, runs, debugs, tests and packages an application
from the editor. You choose the platform once, in the status bar, and
completion, F5 and the tests all work as that platform.

| You want to | Do |
| --- | --- |
| run the application under the debugger | **F5** |
| run it for another platform | click the host in the status bar, choose, then **F5** |
| run the optimized build | choose **StateUI: Release** in Run and Debug, then **F5** |
| start a new application | **StateUI: New Application** |
| start a project of your own | **StateUI: New Project Group** |
| run the tests | the Testing view, or **StateUI: Run Tests** |
| find out what the machine lacks | **StateUI: Check Toolchain** |
| build what you give to others | **StateUI: Package** |

Everything here has a command in the terminal too
([The commands](../../hosts/README.md#the-commands-on-every-host)).

## Installing

1. Have the `stateui` tool on the search path
   ([Getting started](../../getting-started.md)). The extension works through
   it. A tool that stands elsewhere is named in the setting
   `stateui.cliPath`.
2. Install Node.js 20 or newer, which builds the extension.
3. In the StateUI checkout, run:

   ```bash
   stateui repo integration install --editor vscode
   ```

   It builds the extension and has VS Code install it, with the **Swift**
   extension it needs. Where VS Code's `code` command is not on the path, name
   it with `--editor-path`.
4. Install the **LLDB DAP** extension, which debugs Swift.
5. Run **StateUI: Check Toolchain**. It says what else the platforms you build
   for need; each platform's page lists it too: [AppKit](../../hosts/appkit.md#requirements),
   [UIKit](../../hosts/uikit.md#requirements), [Android](../../hosts/android.md#requirements),
   [WinUI](../../hosts/winui.md#requirements), [GTK](../../hosts/gtk.md#requirements),
   [Web](../../hosts/web.md#requirements).

The tool and the extension go together: after pulling a newer StateUI, build
the tool again and repeat step 3. An extension that finds a tool too old or
too new for it says both versions and stops.

## Running and debugging

Open the application's folder, its project group, or the StateUI checkout.
The status bar shows the [application](#the-application), the
[host](#the-host), and, where the host runs on one, the [device](#the-device).
Press **F5**.

| Host | StateUI: Debug | A breakpoint holds |
| --- | --- | --- |
| AppKit | starts the application under the debugger | from the first line |
| UIKit | installs it and starts it held for the debugger | from the first line |
| Android | installs and starts it, then attaches | once it has attached |
| WinUI | stops a copy still running and starts it under the debugger | from the first line |
| GTK | installs it, stops a copy still running and starts it under the debugger | from the first line |
| Web | serves the page and opens it in the browser chosen | [as the browser allows](../../hosts/web.md#debugging) |

- A notification shows the build's progress, and cancels it. The compiler's
  words are in the **StateUI Build** output.
- On UIKit, Android and the Web, and on another machine, the application's own
  output is in **StateUI Run**, and a notification stops the application.
- **StateUI: Release** runs the optimized build. On UIKit, Android and the Web
  it runs without a debugger.
- **Ctrl+F5** runs the debug build with no debugger.

## The host

Click the host in the status bar, or run **StateUI: Select Host**. The list
holds the platforms the application has a head for (`Platforms/<Host>`) that
this machine can run:

| This machine | Runs |
| --- | --- |
| a Mac | AppKit, UIKit, Android, Web; GTK and WinUI in a [guest](../../hosts/every-host-from-a-mac.md) |
| Windows | WinUI |
| Linux | GTK, Web |
| any of them | what a [machine paired](../../hosts/another-machine.md) with the project runs |

**The editor works as the host chosen.** With AppKit chosen, code under
`#if APPKIT` is completed and checked, and code under `#if GTK` is not, so
build each platform you ship. For Android, UIKit and the Web the language
server compiles for that platform, with its SDK. Without the Swift SDK for
Android it compiles for the Mac, and says so.

Choosing another host restarts the Swift language server; the window stays.
Where the status bar says **no host**, no head of the application runs here,
and the editor works as plain Swift.

A choice is this machine's and is kept out of git, in the application's
`.stateui/`. `stateui run` in a terminal takes the same one when it names no
host and no device, and `stateui settings` changes both.

## The device

For UIKit, Android and the Web, and for GTK and WinUI on a Mac, a third item
in the status bar shows where the application runs. Click it to choose:

| Host | It offers | Command |
| --- | --- | --- |
| UIKit | the iPhones and iPads paired with this Mac, and the simulators | **StateUI: Select UIKit Device** |
| Android | the devices attached and the emulators | **StateUI: Select Android Device** |
| Web | the browsers installed, the system's own first | **StateUI: Select Browser** |
| GTK, WinUI on a Mac | [the machines](#the-machine) | **StateUI: Select Machine** |

A simulator, an emulator or a guest that is not running is started when it is
needed. A launch asks for a device only when none is chosen, or the one chosen
is gone. What an iPhone needs before it runs your build is on
[UIKit's page](../../hosts/uikit.md#requirements).

## The machine

**StateUI: Select Machine** offers the machines that run the host chosen where
this one does not: a Mac's Parallels guests, and the machines
[paired with the project](../../hosts/another-machine.md). F5, Package and
Check Toolchain then work there, and a package is brought back here.

On a machine paired, StateUI: Debug holds the application for the debugger, and
a breakpoint in the sources you have here stops it. In a guest that is not
paired the debug build runs without a debugger, and says so
([Debugging in a guest](../../hosts/every-host-from-a-mac.md#debugging-in-a-guest)).

## The application

The first item in the status bar is the application F5 runs. Click it, or run
**StateUI: Select Application**. It offers the applications listed in the
nearest `stateui-workspace.json`; a folder that is one application offers that
one.

## A new application

**StateUI: New Application** asks for a name and makes a whole application
beside the others: a first page, a test of it, and a head for every platform.
It is chosen at once, so F5 runs it.

- The name is letters and digits, starting with a letter. It names the folder,
  the program and the Swift module, `<Name>UI`.
- Its identifier is `com.example.<name>`. Give it your own in `stateui.json`
  before you publish it.

## A project group

An application of your own lives outside the StateUI checkout, in a project
group: a folder of applications and the StateUI they build with. **StateUI:
New Project Group** asks where to make it, its name, its first application's
name, and which StateUI to use:

- **A release from GitHub**, cloned into the group's `StateUI/`;
- **The local checkout**, the one open here, the one `stateui.checkout` names,
  or one it asks for.

```text
MyApps/
  stateui-workspace.json  the applications, and the StateUI they build with
  .gitignore
  .vscode/                StateUI: Debug and StateUI: Release
  StateUI/                the release, left out of git; absent with a local checkout
  Notes/                  the first application; its Package.swift names ../StateUI
```

Somebody who clones the group gets its StateUI back with one command, and the
same command moves every application to another release:

```bash
stateui project library --release <release>
```

## Tests

The Testing view lists the suites of the applications in the window. Open one
to see its tests, which can build it first, and run one test, a suite, or all.
**StateUI: Run Tests** runs every suite, one after another, and names the ones
that failed.

An application's tests need no device: they show its pages in a [test
window](../../interface/testing.md), the same on every platform. With AppKit
chosen they are built with your `#if APPKIT` code; with another host chosen, as
plain Swift, without any platform's.

After adding or renaming a test, refresh the view. In a StateUI checkout it
lists the library's own suites too
([Working in VS Code](../../internals/development.md#in-vs-code)).

## Package

**StateUI: Package** builds the application chosen for release, for the host
chosen, and lays it in `artifacts/<application>/<platform>` of its workspace.
For WinUI on an ARM64 machine it asks for arm64 or x64, and gives each a
folder. What the package holds, and what it is not ready for, is on each
platform's page, under *Packaging*.

## The toolchain

**StateUI: Check Toolchain** lists what the platforms of this machine need,
what it found, and what to install for the rest, in the **StateUI Toolchain**
output. It installs nothing. With another machine chosen, what that machine
has comes after this one's. `stateui doctor` prints the same in a terminal.

## Commands and settings

| Command | What it does |
| --- | --- |
| Select Host, Select Application, Select Machine, Select Browser, Select UIKit Device, Select Android Device | choose what the status bar shows |
| New Application, New Project Group | make one |
| Run Tests | every suite in the window |
| Package | the application chosen, for release |
| Check Toolchain | what the machine has and lacks |
| Clean Index | throws the language server's index away and builds it again |
| Conformance - Rebuild all, Rebuild changed; Reinstall VS Code Extension | in a StateUI checkout alone, for [work on the library](../../internals/development.md#in-vs-code) |

| Setting | What it holds |
| --- | --- |
| `stateui.cliPath` | the `stateui` tool, where it is not on the search path |
| `stateui.checkout` | the local checkout a new project group builds with |
| `stateui.minimumRelease` | the oldest release a new project group offers, `0.9.0` at the least |

The launches stand in `.vscode/launch.json`, or are picked from Run and Debug
with no such file. `"application"` runs one application whatever is chosen:

```json
{ "name": "StateUI: Debug", "type": "stateui", "request": "launch", "configuration": "debug" },
{ "name": "StateUI: Release", "type": "stateui", "request": "launch", "configuration": "release" },
{ "name": "Notes", "type": "stateui", "request": "launch", "configuration": "debug", "application": "Notes" }
```

## When something goes wrong

| You see | Do |
| --- | --- |
| no completion under `#if ANDROID` | choose Android as the host: the editor works as one platform at a time |
| **no host** in the status bar | the application has no head this machine runs: look in `Platforms/`, or choose a [machine](#the-machine) |
| completion that lost its way after a failed build | **StateUI: Clean Index** |
| a host refused, naming another window | that window works on the same application as another host: choose one host in both |
| a breakpoint that never holds | run **StateUI: Debug**, not Release; on Android it holds only once the debugger has attached |
| a tool of another version | build the tool and the extension from the same checkout ([Installing](#installing)) |
