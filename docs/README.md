# StateUI handbook

Start with [a button that counts clicks](../README.md#start-with-a-button).
Then [remove one `$` from a progress bar](../README.md#two-layers-of-reactivity)
to see which Swift code runs as you drag a slider. In the
[motion example](../README.md#motion), one assignment moves a dot
and your code follows it frame by frame.

| You want to | Read |
| --- | --- |
| make a first application | [Getting started](getting-started.md) |
| understand which decisions you make once for all six platforms | [Why StateUI is shaped this way](concepts/why.md) |
| find a control, its initializers and its events | [The control dictionary](controls/README.md) |
| look up one name, offline | `stateui explain Toggle.onToggled` ([how](authoring/README.md#look-up-a-symbol-offline)) |
| go from a request to a passing test, with an agent or alone | [One way of working](authoring/README.md) |
| run on another platform, or package | [Hosts](hosts/README.md) |
| know what a platform cannot do | [The platforms side by side](platform-contract.md), and each control's page |

Examples assume `import StateUI` unless they show their imports.

## The ideas

| Reading a view | What to look for |
| --- | --- |
| Who owns the value? | [`@State` owns it, `@Binding` borrows it](concepts/state-and-reactivity.md#borrowing-with-binding). Both can pass it on as `$name`. |
| Which code runs when it changes? | [`Text(name)` reads the value while building. `Text($name)` lets the host update the text directly.](concepts/state-and-reactivity.md#selecting-a-reactive-path) Both labels are read-only. |
| Who made the change? | [`.onTextChanged` responds to typing. `.onChanged(name)` also sees changes made by code.](interface/controls-and-input.md#who-hears-a-change) |
| What moves between two values? | [Motion and channels](concepts/motion-and-channels.md) explains how one assignment can drive many frames and how to read the current frame. |
| How do several views share a model? | [Environment](concepts/environment.md) covers your own objects and values the platform provides. |
| How do I work with dates and languages? | [Dates and time](concepts/dates-and-time.md), [localization](concepts/localization.md) and [a bilingual app](concepts/localized-application.md). |

## Building an interface

| You want to | Read |
| --- | --- |
| choose among controls, take what the user types or picks | [Controls and input](interface/controls-and-input.md) |
| give views their size and place, scroll, keep clear of the edges | [Layout](interface/layout.md) |
| place views by a rule of your own | [Custom layout](interface/custom-layout.md) |
| know how large a view is, or where it stands | [Frame readings](interface/frame-readings.md) |
| build a window of panels | [Panels](interface/split-views.md) |
| go from page to page: stacks, tabs, sidebars, sheets | [Navigation and presentation](interface/navigation-and-presentation.md) |
| put commands on a bar, in a menu, in a context menu | [Toolbars and menus](interface/toolbars-and-menus.md) |
| open windows, keep a scene's state, restore it | [Applications and sessions](interface/application-and-sessions.md) |
| give the application its look: styles, themes, shapes | [Styles and drawing](interface/styles-and-drawing.md) |
| handle taps, drags, pinches and pointer input | [Gestures, drag and drop](interface/gestures.md) |
| give commands their keys | [The keyboard](interface/keyboard.md) |
| call what a control can do: focus, scroll to a row | [A handle on a control](interface/handles.md) |
| ask the user, open and save files, copy, share, fetch | [Asking the platform](interface/asking-the-platform.md) |
| support screen readers and add tooltips | [Accessibility](interface/accessibility.md) |
| write reusable views and decide when their state resets | [Composition and identity](interface/composition-and-identity.md) |
| await in a handler, search as the user types, work off the UI thread | [Concurrency](interface/concurrency.md) |
| test all of it | [Testing an application](interface/testing.md) |
| build a reusable component and add its package to an app | [Sharing a component in a Swift package](interface/component-packages.md) |
| show a native control of your own, call platform code | [Extending StateUI](interface/extending.md) |

## Element by element

[The control dictionary](controls/README.md) opens with a table of what you want
and what to write. Each page has the element's forms, its events, its look, what
differs between platforms, and every member. Some of the most used:

- words and pictures: [Text](controls/Text.md), [Label](controls/Label.md),
  [Image](controls/Image.md), [Link](controls/Link.md)
- actions and choices: [Button](controls/Button.md),
  [Toggle](controls/Toggle.md), [Picker](controls/Picker.md),
  [Menu](controls/ButtonMenu.md)
- input: [TextField](controls/TextField.md),
  [TextEditor](controls/TextEditor.md), [Slider](controls/Slider.md),
  [DatePicker](controls/DatePicker.md)
- containers: [Stack](controls/Stack.md), [Grid](controls/Grid.md),
  [ScrollView](controls/ScrollView.md), [ItemsView](controls/ItemsView.md),
  [CarouselView](controls/CarouselView.md) with its
  [PositionDots](controls/PositionDots.md)

What many elements share has a page of its own: what
[every view](controls/tiers/View.md) can do, [fonts](controls/tiers/FontElement.md),
[what every field has](controls/tiers/TextInput.md),
[text alignment](controls/tiers/TextAlignmentElement.md).

## Running and packaging

| Platform | Page |
| --- | --- |
| macOS | [AppKit](hosts/appkit.md) |
| iPhone and iPad | [UIKit](hosts/uikit.md) |
| Android | [Android Views](hosts/android.md) |
| Windows | [WinUI 3](hosts/winui.md) |
| Linux | [GTK 4](hosts/gtk.md) |
| a browser | [Web](hosts/web.md) |

[Hosts](hosts/README.md) has the commands they share.
[Every host from one Mac](hosts/every-host-from-a-mac.md) builds for Windows and
Linux in virtual machines, and
[Working on another machine](hosts/another-machine.md) on another computer of
your network. [StateUI for VS Code](editors/VSCode/README.md) explains which
targets you can run from the editor.

[Changes](../CHANGELOG.md) says what a new release breaks and what to write
instead. [Support](../SUPPORT.md) says what to expect when you need help, and
[Security](../SECURITY.md) where a vulnerability is reported.

## Working on StateUI itself

Changing the library, a host or the tool is another job, with a part of its own:
[Working on StateUI itself](internals/README.md). Start a change from
[Contributing](../CONTRIBUTING.md). The terms are in the
[license](../LICENSE), the [notice](../NOTICE), the
[trademark policy](../TRADEMARK.md) and the
[contributor agreement](../CLA.md).
