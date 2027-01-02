# Getting started

Build a small Swift app on macOS, Windows or Linux. Start by clicking a
button. Then make a field update a preview as you type and animate the
preview with a single assignment. The same Swift source runs on all
six platforms. You can [try the controls in your browser](https://stateui.dev/gallery/)
before installing anything.

## Requirements

| You have | You can build for | It needs |
| --- | --- | --- |
| a Mac with macOS 26.4 or newer | macOS | Xcode 27, and `resvg` 0.50.0 |
| | iPhone and iPad | the same, and an iOS simulator from Xcode's settings ([more](hosts/uikit.md#requirements)) |
| | Android | [Android's tools](hosts/android.md#requirements) |
| | the Web | [Swift's WebAssembly SDK](hosts/web.md#requirements) |
| | Windows and Linux | [virtual machines](hosts/every-host-from-a-mac.md) |
| Windows 10 1809 or newer | Windows | Swift 6.4 and [Visual Studio's C++ tools](hosts/winui.md#requirements) |
| Linux | Linux | Swift 6.4 and [GTK 4.20](hosts/gtk.md#requirements) |
| | the Web | [Swift's WebAssembly SDK](hosts/web.md#requirements) |

All of them need Git. On a Mac Xcode brings Swift, and `brew install resvg`
brings the program that draws icons and pictures. It has to be that release
exactly; where Homebrew has another, `cargo install resvg --version 0.50.0`.

Nothing has to be right the first time: step 1 ends with a command that names
what is missing.

## 1. Get StateUI and its tool

StateUI is a checkout that your applications build with, and `stateui` is the
one tool that makes, runs, tests and packages them. On a Mac and on Linux:

```bash
git clone --depth 1 https://github.com/idexus/StateUI.git ~/StateUI
cd ~/StateUI
swift build -c release --package-path tools/StateUI.CLI
mkdir -p ~/.local/bin
ln -sf "$(swift build -c release --package-path tools/StateUI.CLI --show-bin-path)/stateui" ~/.local/bin/stateui
```

`~/.local/bin` has to be on the search path. On Windows the tool's own folder
joins it:

```powershell
git clone --depth 1 https://github.com/idexus/StateUI.git $HOME\StateUI
cd $HOME\StateUI
swift build -c release --package-path tools\StateUI.CLI
$bin = swift build -c release --package-path tools\StateUI.CLI --show-bin-path
[Environment]::SetEnvironmentVariable("Path", [Environment]::GetEnvironmentVariable("Path", "User") + ";$bin", "User")
$env:Path += ";$bin"
```

Then ask what the machine still lacks for its own platform, the easiest to begin
with. The answer changes nothing, and says what to install:

| On | Write |
| --- | --- |
| a Mac | `stateui doctor --host appkit` |
| Windows | `stateui doctor --host winui` |
| Linux | `stateui doctor --host gtk` |

The others are `uikit`, `android` and `web`.

`--depth 1` downloads StateUI as it stands today, without its history. When you
want a newer one, write this in the checkout:

```bash
git fetch --depth 1
git checkout -B main origin/main
```

Then the `swift build` line alone renews the tool. The second line stops before
it would overwrite a file you changed, but it moves `main` off commits of your
own without a word: keep those on another branch. A plain `git pull` downloads
the whole history.

## 2. Make an application

In any folder, not inside the checkout. On a Mac and on Linux:

```bash
stateui new Notes --directory ~/Projects --checkout ~/StateUI
cd ~/Projects/Notes
```

On Windows:

```powershell
stateui new Notes --directory $HOME\Projects --checkout $HOME\StateUI
cd $HOME\Projects\Notes
```

A name is English letters and digits, starting with a letter; `StateUI` itself is
taken. The new folder is a whole application, ready for a Git repository of its
own:

| In `Notes/` | Is |
| --- | --- |
| `Sources/NotesApp.swift` | the application: what windows it has |
| `Sources/MainPage.swift` | the first page |
| `Sources/Styles/AppStyles.swift` | how every control looks |
| `Tests/MainPageTests.swift` | the page's test |
| `Resources/` | its pictures and its icon |
| `Platforms/` | a few lines for each platform, which start the application there |
| `stateui.json` | its identifier, version and build |
| `Package.swift` | the Swift package, naming the StateUI checkout |
| `AGENTS.md` | the project's instructions for a coding agent, with an optional [StateUI workflow](authoring/README.md) |

Every platform's part is made. `--platforms appkit,web` makes those alone.
To use your own workflow, add [`--no-authoring`](authoring/choosing-your-own-workflow.md)
to `stateui new` or to `stateui workspace create` for a group of applications.

## 3. Run it

In the application's folder:

| On | Write |
| --- | --- |
| a Mac | `stateui run --host appkit` |
| Windows | `stateui run --host winui` |
| Linux | `stateui run --host gtk` |

The first build takes longer because it builds StateUI too. In the new
window, press **Click me** twice. The button now says **Clicked 2 times**.
Open `Sources/MainPage.swift` and find `count += 1`. The button's title
reads `count`, so StateUI runs the code that chooses the title again
when the count changes.

Press Ctrl+C in the terminal to stop the app. On a phone or simulator,
choose a device from `stateui devices --host uikit`.

```bash
stateui run --host uikit --device "iPhone 18 Pro"
```

Working with a coding agent? [The first day with a new application](authoring/first-day.md)
shows how to turn this window into a notebook together. To try a smaller
change yourself, continue with the same window below.

## 4. Change it

Give the name field a preview you can fade with a slider. Keep the
counter button so you can run the project's first test. Replace the
contents of `Sources/MainPage.swift` with this code.

```swift
import StateUI

struct MainPage: View {
    @State private var count = 0
    @State private var name = "Ada"
    @State private var opacity = 1.0

    var body: some View {
        VStack {
            TextField($name)
                .placeholder("Type your name")
                .width(240)
            Text(name)
                .font(.size(28).weight(.bold))
                .opacity($opacity)
            Slider($opacity)
                .minimum(0.2)
            Button("Fade in") { opacity = 1 }
            Button(Self.caption(clicks: count)) { count += 1 }
                .accessibilityIdentifier("main.click")
        }
        .spacing(16)
        .padding(30)
        .pageTitle("Notes")
        .motionLaw(.eased(.milliseconds(800)), for: $opacity)
    }

    static func caption(clicks count: Int) -> String {
        count == 0 ? "Click me" : "Clicked \(count) time\(count == 1 ? "" : "s")"
    }
}
```

### Change one character

Run the app again with the command from [step 3](#3-run-it). Edit
*Ada* and watch the preview change. There are two ways to get that result.

1. **View updates.** `Text(name)` reads the name while Swift builds the
   stack. Each edit causes the code inside `VStack` to run again.
2. **Property updates.** Change `Text(name)` to `Text($name)` and run the
   app again. Both controls now use the same binding. The field edits
   the name and the preview displays it. The platform can update the
   text directly, without running the stack's code again.

Press **Click me**. The stack runs again because the button's title
reads `count`. You've used [both layers of reactivity](concepts/state-and-reactivity.md#selecting-a-reactive-path)
on one page. Editing the name updates a property directly. Clicking
the button builds the stack's content again.

### Change the motion

Drag the slider to the left. The preview gets fainter as you drag.
Press **Fade in**. The button sets `opacity` to 1 once. The slider
and preview return together over 800 ms.

Replace `.eased(.milliseconds(800))` with `.none` and run again.
**Fade in** now restores the text immediately. The same two controls
still follow `$opacity`. You changed [how they move](concepts/motion-and-channels.md#one-binding-one-movement)
without changing what rebuilds. With reduced motion enabled, both
versions may already look immediate.

## 5. Test it

```bash
stateui test run --suite Notes
```

The test shows the page with no screen, clicks the button twice, and reads its
words. It passes still, since the button does what it did. Now see it catch
something: write `count += 2` in the button, and run the test again. It fails and
says what it read, `Clicked 4 times`, and what it wanted. Put the line back.

[Testing an application](interface/testing.md) has the rest.

## How the pieces stand

An application lists its windows, and a window shows a view:

```swift
import StateUI

struct NotesApp: Application {
    var body: some Scene {
        WindowGroup { MainPage() }
    }
}

struct MainPage: View {
    var body: some View { Text("Notes").pageTitle("Notes") }
}
```

A view that is to hold several pages is a `NavigationStack`, a `TabView` or a
`SidebarView`, written where `MainPage()` stands
([navigation](interface/navigation-and-presentation.md)). Several kinds of window
are in [Applications and sessions](interface/application-and-sessions.md).

Everything in `Sources/` is for every platform. What starts it on one of them is
that platform's head, such as `Platforms/AppKit/main.swift`; here HelloWorld's,
which every new application's is made from:

```swift quote
import HelloWorldUI
import StateUI
import StateUIAppKit

HelloWorldApp.register()
AppKitHost.run()
```

A head changes only to add something of that platform: a native control of your
own, or the web view on Windows and Linux
([where each thing goes](hosts/README.md#where-each-thing-goes)).

**Before you publish,** give the application its own identifier in `stateui.json`,
which every platform knows it by. The build is a whole number that grows with
each release:

```json
{
  "build" : 1,
  "identifier" : "com.example.notes",
  "schemaVersion" : 1,
  "version" : "1.0.0"
}
```

**A picture** goes into `Resources/Images` and is asked for by its file name:
`Image("photo.jpg")`. A vector file is asked for as a PNG: the page a new
application starts with shows `stateui_tile.svg` as `Image("stateui_tile.png")`
([Image](controls/Image.md#which-picture)).

## From the command line

In the application's folder:

| You want to | Write |
| --- | --- |
| run it, its output in the terminal | `stateui run --host <platform>` |
| choose the platform and the device once | `stateui settings --host uikit --device "iPhone 18 Pro"`, then `stateui run` |
| list its tests, run them | `stateui test list`, `stateui test run --suite Notes` |
| build what you give to others | `stateui package --host <platform>` |
| look up a name | `stateui explain Toggle` |
| build with another StateUI | `stateui project library --checkout <path>` |
| turn the StateUI workflow off or on in `AGENTS.md` | `stateui project authoring --disable` or `--enable` at the project root |

[Hosts](hosts/README.md#the-commands-on-every-host) has the rest of them, and
what each platform's page adds.

## In VS Code

The StateUI extension runs the application under the debugger with F5, and has its
tests in the Testing view. [StateUI for VS Code](editors/VSCode/README.md) says
how it is installed, with one more command of the tool.

## Several applications

Applications that share one StateUI make a workspace, a folder holding them all.
VS Code calls it a [project group](editors/VSCode/README.md#a-project-group):

```bash
stateui workspace create MyApps --directory ~/Projects --checkout ~/StateUI --application Notes
cd ~/Projects/MyApps
stateui new Tasks
```

With `--release <release>` in place of `--checkout`, the workspace holds that
release of StateUI itself, in `StateUI/`; `stateui releases list` names them.

## Next steps

1. [Why StateUI is shaped this way](concepts/why.md), for the few ideas that hold
   everywhere.
2. [State and reactivity](concepts/state-and-reactivity.md) to choose what
   rebuilds, and [Motion and channels](concepts/motion-and-channels.md)
   to control what happens between frames.
3. [The control dictionary](controls/README.md) and [Layout](interface/layout.md),
   to build pages.
4. [From a request to a passing test](authoring/README.md), if a coding agent
   works with you.
