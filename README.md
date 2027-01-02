[![Core macOS](https://github.com/idexus/StateUI/actions/workflows/build-mac.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/build-mac.yml?query=branch%3Amain)
[![Core Linux](https://github.com/idexus/StateUI/actions/workflows/build-linux.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/build-linux.yml?query=branch%3Amain)
[![Core Windows](https://github.com/idexus/StateUI/actions/workflows/build-windows.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/build-windows.yml?query=branch%3Amain)\
[![AppKit](https://github.com/idexus/StateUI/actions/workflows/appkit.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/appkit.yml?query=branch%3Amain)
[![UIKit](https://github.com/idexus/StateUI/actions/workflows/uikit.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/uikit.yml?query=branch%3Amain)
[![Android](https://github.com/idexus/StateUI/actions/workflows/android.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/android.yml?query=branch%3Amain)
[![WinUI](https://github.com/idexus/StateUI/actions/workflows/winui.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/winui.yml?query=branch%3Amain)
[![GTK](https://github.com/idexus/StateUI/actions/workflows/gtk.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/gtk.yml?query=branch%3Amain)
[![Web](https://github.com/idexus/StateUI/actions/workflows/web.yml/badge.svg?branch=main)](https://github.com/idexus/StateUI/actions/workflows/web.yml?query=branch%3Amain)

# StateUI

**Native applications for six platforms, written once in Swift.** Share
your views, state and animations across macOS, iPhone and iPad, Android,
Windows, Linux and the web. Each platform supplies its own controls,
keyboard handling and accessibility support.

> **Made for [a person and an AI to build together](docs/concepts/why.md#a-person-and-an-ai-build-together).**
> You share the Swift code and the tests, so either of you can pick up where
> the other left off.

## Start with a button

```swift
import StateUI

struct CounterPage: View {
    @State private var count = 0

    var body: some View {
        Button("Clicks: \(count)") { count += 1 }
    }
}
```

Click twice and the button shows **Clicks: 2**. Each click changes
`count`. Because `body` reads `count` to build the title, StateUI runs
`body` again and updates the button.

The same Swift code gives you an `NSButton` on a Mac, a `UIButton` on
an iPhone and a `<button>` in a browser. StateUI provides its own
`View`, `@State` and `Binding`. Each platform has a small Swift adapter,
called a *host*, that connects them to its native controls.

## Two layers of reactivity

When a state changes, only the view bodies and content closures that
read its value during a build need to run again. What if you just
want a control to follow a value?

```swift
import StateUI

struct LevelPage: View {
    @State private var level = 0.5

    var body: some View {
        VStack {
            Slider($level)
            ProgressBar($level)
            Text($level.convert { "\(Int($0 * 100))%" })
        }
        .spacing(12)
        .padding(16)
    }
}
```

Drag the slider. All three controls update without rebuilding any part
of the view tree. `$level` gives you a binding to the same state. The
slider edits the value, the bar displays it, and `convert` turns it into
a percentage for the label.

Now **remove one character**. Change `ProgressBar($level)` to
`ProgressBar(level)`. The bar still follows the slider. What changes
is how much Swift code runs as you drag.

| Layer | What you write | What happens when `level` changes |
| --- | --- | --- |
| 1. View updates | `ProgressBar(level)` | The closure inside `VStack` reads the value. StateUI runs that closure again and compares the views it describes. |
| 2. Property updates | `ProgressBar($level)` | The bar receives a binding. The platform updates the existing control directly. |

In both cases the platform draws the bar. The binding saves the work of
building and comparing the surrounding views on each change.

Most properties accept either a value or a binding. You can use both
layers in the same view. For example, `if level == 1 { Text("Full") }`
reads `level` to decide whether to add a label. That read makes the
stack's content run again even if the bar uses `$level`.

[Try both paths side by side](https://stateui.dev/gallery/#sample/two-layers)
in your browser. The example shows how often each row is built.

## Motion

Move a dot 240 points to the right. You set the destination once.
How do you keep a label in sync with the dot along the way?

```swift
import StateUI

struct MovingDot: View {
    @State private var offset = 0.0
    @State private var caption = ""

    var body: some View {
        VStack {
            Ellipse()
                .fill(.cornflowerBlue)
                .width(24)
                .height(24)
                .alignment(horizontal: .start)
                .translationX($offset)
            Text($caption)
            HStack {
                Button("Move") { offset = 240 }
                Button("Back") { offset = 0 }
            }
            .spacing(8)
        }
        .width(264)
        .spacing(16)
        .layoutDirection(.leftToRight)
        .motionLaw(.eased(.milliseconds(800), curve: .linear), for: $offset)
        .engine(sampling: $offset) { _, sample in
            caption = "Now \(Int(sample.value.rounded())), target \(Int(sample.destination))"
            return .wait
        }
    }
}
```

Press **Move**. The button sets `offset` to 240 immediately. With motion
enabled, the dot takes 800 ms to get there. Halfway through, its position
is 120 and its target is still 240. Press **Back** while it's moving to
send it back from its current position.

**Motion is independent of both layers of reactivity.** A property can
animate whether you computed it during a build or passed a binding.
Here the binding connects the dot and the engine to one **motion
channel**. It tracks position and velocity. The engine receives the
current sample, updates the caption and returns `.wait` until the sample
changes again. The stack stays out of the animation loop.

Replace `.eased(.milliseconds(800), curve: .linear)` with `.none` and the
dot jumps to its destination. The same code still decides what rebuilds.

Each platform tells StateUI when to draw a frame. The same Swift code
uses that timing to calculate the motion on every platform. You can
start or stop a movement through `$offset.motionChannel`, follow it or
write the animation yourself without calling a platform's animation API.

- [Layout](https://stateui.dev/gallery/#sample/customLayout) uses the speed of a
  drag to spread cards apart without rebuilding their contents.
- [A layout that moves](https://stateui.dev/gallery/#sample/livingLayout) gives
  each row its own spring. Turn on **Springy rows** and press **Shuffle**.
- [Engine animation](https://stateui.dev/gallery/#sample/engine-animation) computes
  a spring's position and velocity in Swift with `.engine(animating:)`.
- [Cube3D](https://stateui.dev/gallery/#sample/webWebGL) passes the same binding to
  a slider and a custom GPU view. Drag to resize the spinning cube.

## In action

[Explore the Gallery in your browser](https://stateui.dev/gallery/) and see the
Swift code beside each example. In [PackLight](https://stateui.dev/packlight/),
uncheck the tent. The number drops from 99% to 55% while the gauge catches
up. In [Aura](https://stateui.dev/aura/), pick another day while the
temperature graph is moving. The curve continues from its current shape.

<p align="center">
  <img src="docs/assets/appkit.png" alt="PackLight on macOS with a trip checklist, packing progress and a weight gauge" width="48.73%">
  <img src="docs/assets/web.jpg" alt="Aura on the Web with hourly and seven-day forecasts for Krakow" width="48.67%">
  <br>
  <sub><a href="apps/PackLight/README.md">PackLight</a> on macOS · <a href="apps/Aura/README.md">Aura</a> on the Web</sub>
</p>
<p align="center">
  <img src="docs/assets/gtk.jpg" alt="Gallery on GNOME with colored Grid cells and the Swift code that places them" width="48.70%">
  <img src="docs/assets/winui.jpg" alt="Gallery on Windows with the Animation card centered on the home page" width="48.70%">
  <br>
  <sub>Gallery on Linux (GNOME) · Gallery on Windows</sub>
</p>
<p align="center">
  <img src="docs/assets/android.jpg" alt="Aura on Android with the hourly forecast for Los Angeles" width="27.79%">
  <img src="docs/assets/uikit-ipad.jpg" alt="Gallery on iPad showing a spinning teal cube in “A Metal view”" width="42.80%">
  <img src="docs/assets/uikit-iphone.jpg" alt="PackLight on iPhone with a packing list for a weekend in the Dolomites" width="26.28%">
  <br>
  <sub>Aura on Android · Gallery on iPad · PackLight on iPhone</sub>
</p>

## Where it runs

| Your application on | Native toolkit | The button above | You build it on |
| --- | --- | --- | --- |
| [macOS](docs/hosts/appkit.md) 26.4 or newer | AppKit | `NSButton` | a Mac |
| [iPhone and iPad](docs/hosts/uikit.md), iOS 26.4 or newer | UIKit | `UIButton` | a Mac |
| [Android](docs/hosts/android.md) 9 or newer | Android Views | `android.widget.Button` | a Mac |
| [Windows](docs/hosts/winui.md) 10 1809 or newer | WinUI 3 | `Button` | Windows, or [a Mac](docs/hosts/every-host-from-a-mac.md) |
| [Linux](docs/hosts/gtk.md) with GTK 4.20 or newer | GTK 4 and libadwaita | `GtkButton` | Linux, or [a Mac](docs/hosts/every-host-from-a-mac.md) |
| [a browser](docs/hosts/web.md) | DOM and CSS | `<button>` | a Mac or Linux |

On the web, the Swift application and its host compile to WebAssembly.
Each host runs the same conformance tests. The results show
[which controls, properties and events work where](docs/platform-contract.md).

You can also test your application in Swift without launching a simulator.
For example, [Aura's chart test](apps/Aura/Tests/TemperaturePlotTests.swift)
advances a `TestClock` by 260 ms, switches days mid-animation and checks
that the curve doesn't jump.

## Your first application

On a Mac with Xcode 27, install `resvg` 0.50.0 to draw the icons and build
the `stateui` tool from this repository.

```bash
brew install resvg
git clone --depth 1 https://github.com/idexus/StateUI.git ~/StateUI
cd ~/StateUI
swift build -c release --package-path tools/StateUI.CLI
mkdir -p ~/.local/bin
ln -sf "$(swift build -c release --package-path tools/StateUI.CLI --show-bin-path)/stateui" ~/.local/bin/stateui
```

Make sure `~/.local/bin` is on your `PATH`. Then create a project in your
own folder. Quit the application before running the last command.

```bash
stateui doctor --host appkit
stateui new Notes --directory ~/Projects --checkout ~/StateUI
cd ~/Projects/Notes
stateui run --host appkit
stateui test run --suite Notes
```

The new project starts with a text field and a counter. Its test presses
the counter button twice. [Getting started](docs/getting-started.md#4-change-it)
walks you through both layers of reactivity and motion while keeping
that test working.

To run any example above on its own, replace `Sources/MainPage.swift`
with the example and rename its view to `MainPage`. Run the app again.
The starter test needs its original counter button.

## Where to go next

| You want to | Read |
| --- | --- |
| build your first application | [Getting started](docs/getting-started.md) |
| understand the design choices and their trade-offs | [Why StateUI is shaped this way](docs/concepts/why.md) |
| find a control and see how to use it | [The control dictionary](docs/controls/README.md) |
| see what updates when state changes | [State and reactivity](docs/concepts/state-and-reactivity.md) |
| arrange a page | [Layout](docs/interface/layout.md) |
| navigate between pages or show a sheet, tabs or a sidebar | [Navigation and presentation](docs/interface/navigation-and-presentation.md) |
| handle gestures or keyboard input | [Gestures, drag and drop](docs/interface/gestures.md), [The keyboard](docs/interface/keyboard.md) |
| ask the user a question, open a file or fetch data | [Asking the platform](docs/interface/asking-the-platform.md) |
| animate a change | [Motion and channels](docs/concepts/motion-and-channels.md) |
| test what you wrote | [Testing an application](docs/interface/testing.md) |
| work with a coding agent | [The first day with a new application](docs/authoring/first-day.md), then [From a request to a passing test](docs/authoring/README.md) |
| run and debug in VS Code | [StateUI for VS Code](docs/editors/VSCode/README.md) |
| browse all topics | [The handbook](docs/README.md) |

**Before 1.0** names may change from release to release.
[Changes](CHANGELOG.md) says what each release breaks and what to write instead.
What to expect when you need help is in [Support](SUPPORT.md), and how to report
a vulnerability in [Security](SECURITY.md).

## Working on StateUI itself

The Gallery is the application that shows every part of the library, and Studio
a document editor built with it. [Aura](apps/Aura/README.md) is a weather app
with an adaptive layout, a live city search and an animated forecast. It needs
an internet connection. [PackLight](apps/PackLight/README.md) is a packing
checklist. It uses [CapacityKit](lib/Extensions/CapacityKit/README.md), a
separate Swift package, to display the load against a weight limit. Both
exercise the public API, including in their tests. [Notes](apps/Notes/README.md)
is the Mac notebook you build with a coding agent on
[the first day](docs/authoring/first-day.md). Run them from this repository.

```bash
stateui run --project apps/Gallery --host appkit
stateui run --project apps/Studio --host appkit
stateui run --project apps/Aura --host web --configuration release
stateui run --project apps/Notes --host appkit
stateui run --project apps/PackLight --host appkit
```

[Working on StateUI itself](docs/internals/README.md) has the library's parts,
its rules and its tests, and [Contributing](CONTRIBUTING.md) how a change is
proposed.

## License

StateUI is licensed under the Apache License 2.0: see [LICENSE](LICENSE) and
[NOTICE](NOTICE). [TRADEMARK.md](TRADEMARK.md) says how the name and the mark may
be used.
