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

**Native applications for six platforms, written once in Swift.** You describe
what the screen shows for each state, then change the state and the screen
follows. Each platform supplies its own controls, keyboard handling and
accessibility support.

> **Made for [a person and an AI to build together](docs/concepts/why.md#a-person-and-an-ai-build-together).**
> You share the Swift code and the tests, so either of you can pick up where
> the other left off.

```swift
import StateUI

struct TeaPage: View {
    @State private var guest = ""
    @State private var minutes = 3.0

    var body: some View {
        let tea = guest.isEmpty ? "Tea" : "\(guest)'s tea"

        VStack {
            TextField($guest)
                .placeholder("Who is it for?")
            Slider($minutes)
                .minimum(1)
                .maximum(10)
            Text("\(tea), \(Int(minutes)) minutes")
                .font(.size(20))
            Button("Start over", action: startOver)
                .isEnabled(!guest.isEmpty || minutes != 3)
        }
        .spacing(16)
        .padding(24)
        .pageTitle("Tea")
    }

    private func startOver() {
        guest = ""
        minutes = 3
    }
}
```

With *Ada* in the field and the slider at 5, the page shows
*Ada's tea, 5 minutes*. Pressing **Start over** clears the name, returns
the slider to 3 and disables the button. `$guest` and `$minutes` let the
controls change the same two values that `startOver` resets. The text and
the button update whenever either value changes.

## In action

[Explore the Gallery in your browser](https://stateui.dev). Try the controls
and see the Swift code for each one.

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

| Your application on | Is made of | You build it on |
| --- | --- | --- |
| [macOS](docs/hosts/appkit.md) 26.4 or newer | AppKit | a Mac |
| [iPhone and iPad](docs/hosts/uikit.md), iOS 26.4 or newer | UIKit | a Mac |
| [Android](docs/hosts/android.md) 9 or newer | Android's own views | a Mac |
| [Windows](docs/hosts/winui.md) 10 1809 or newer | WinUI 3 | Windows, or [a Mac](docs/hosts/every-host-from-a-mac.md) |
| [Linux](docs/hosts/gtk.md) with GTK 4.20 or newer | GTK 4 and libadwaita | Linux, or [a Mac](docs/hosts/every-host-from-a-mac.md) |
| [a browser](docs/hosts/web.md) | the browser's own elements | a Mac or Linux |

[Compare the platforms](docs/platform-contract.md) to see what the tests
found for each control, property and event.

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

The new project starts with a text field and a counter. Change
`Sources/MainPage.swift` and run it again. [Getting started](docs/getting-started.md)
walks you through the first change on macOS, Windows or Linux.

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
