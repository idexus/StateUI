# StateUI handbook

This handbook is the complete conceptual guide to the current StateUI model.
The declarations in `lib/StateUI/Core/Sources` are the API reference, the Gallery
exercises the contract, and the platform matrix records which native hosts have
proved each part.

StateUI is under active development. Before 1.0, public declarations and the
host contract may change together when native evidence improves the shared
model. A declaration that has no checked host in the platform matrix is not a
usable platform promise.

The handbook stands in folders by topic, in the order below: `editors/` each
editor's extension, `concepts/` the model, `interface/` building an interface,
`internals/` the core and the host layer, `hosts/` each native host; the
matrix, the control dictionary and the design notes beside them.

## Start here

- [Look up a symbol offline](authoring/README.md#look-up-a-symbol-offline) with
  `stateui explain TextEditor.selection` to see overloads, a verified example
  and the test for the project's version.
- [From a request to tested Swift](authoring/README.md) helps authors and coding
  agents find the API in the version their app uses. Try the
  [text selection](authoring/review-desk.md) and
  [navigation](authoring/note-reader.md) recipes with their tests.
- [Getting started](getting-started.md) lists what a machine needs, builds the
  smallest application, and explains the application module, native host,
  resources, and registration boundary.
- [Every host from one Mac](every-host-from-a-mac.md) builds and runs the GTK
  and WinUI heads in Parallels guests of a Mac, beside the Mac's own hosts.
- [Working on another machine](another-machine.md) pairs a project with the
  `stateui` service of a machine of the network and builds, runs and packages
  a head there.
- [StateUI for VS Code](editors/VSCode/README.md) installs the StateUI
  extension and covers everything it does: the host and the application chosen
  once, the launches, the suites, deploying, the conformance marks and project
  groups.
- [Glossary](design/glossary.md) maps StateUI's own words - kept, worn,
  honors, channel, handle - to the common term for each; keep it open beside
  the rest.

## Concepts

- [Architecture](concepts/architecture.md) defines StateUI's two reactive
  paths, the motion channel, host-side motion, engines, and ownership split.
- [Why StateUI is shaped this way](concepts/why.md) states the decisions every
  API follows and the shapes deliberately rejected; read it before
  contributing.
- [State and reactivity](concepts/state-and-reactivity.md) is the practical
  guide to `@State`, `@Binding`, persistence, conversions, sampling, and
  engines.
- [Motion and channels](concepts/motion-and-channels.md) defines motion laws,
  precedence, a state's channel, interruption, visibility, layout motion, and
  how a view comes and goes.
- [Environment](concepts/environment.md) covers application objects, the
  facts the library offers by name (`\.application`, `\.scene`, `\.window`,
  `\.device`, `\.locale`), dates, time and time zones.
- [Localization](concepts/localization.md) covers typed resources in each
  language, messages and plural forms, formats, and a document in its own
  language.

## Build an interface

- [Applications and sessions](interface/application-and-sessions.md) covers
  `Application -> Scene -> windows -> a view`, restoration, scene-local state,
  window groups, lifecycle, and geometry.
- [Navigation and presentation](interface/navigation-and-presentation.md)
  covers stacks, tabs, sidebar views, modal pages, toolbars, menu bars, and
  context menus.
- [Choose a layout](interface/layout.md) for a row, column, overlay, grid, or resizable split.
  The chapter also covers sizing, scrolling, and frame readings.
  - [Identity across layouts](interface/layout.md#identity-across-layouts) shows how to move
    a view between parents while keeping its local state.
  - [Custom layout](interface/layout.md#custom-layout) shows how to place children with
    `Layout`, measure them, and adapt their positions to available space or a gesture.
- [Split view API](interface/split-view-api.md) covers panel lengths, divider appearance
  and editing saved sizes. [Studio](../apps/Studio) uses these primitives for a document workspace.
- [Controls and input](interface/controls-and-input.md) explains control
  initializers, modifiers, two-way input, text, selection, focus, and control
  events.
- [Styles and drawing](interface/styles-and-drawing.md) covers style
  resolution, themes, control states, images, brushes, shapes, and `Canvas`.
- [Interaction and actions](interface/interaction-and-actions.md) covers
  gestures, accessibility, a control's handle, dialogs, and host actions.
- [Composition and identity](interface/composition-and-identity.md) covers
  composed views, builders, identity, lifetime reactions, frame reports, and
  render diagnostics.
- [Extending StateUI](interface/extending.md) adds an element, a value and
  the application's own acts and events: the second public surface, which
  the library's own controls are written with.
- [Testing an application](interface/testing.md) shows a page in a test
  window and uses it as its user does: views found by their identifier or
  handle, acts, and reads of contract members.
- [Concurrency](interface/concurrency.md) defines handler isolation on
  `MainActor`, what an awaiting handler does when its event comes again
  (`GatePolicy`, `Gate`, `Task(gate:)`), a run superseded, posting to state from other threads,
  `Ticker`, and the application module's compiler setting.

## Internals

- [Host contract](internals/host-contract.md) specifies typed sparse patches,
  update order, host-carried state, native ownership, and the values a host is
  handed.
- [StateUI core](internals/core.md) maps the library every application and
  host links, folder by folder: what each part owns, who reaches it, and the
  typed boundary a host reads.
- [Host layer](internals/host-layer.md) maps the Swift every host runs on,
  module by module: what it decides for every host, and what a host provides
  and calls.

## Hosts

Each page builds, runs, and tests one Swift host, in the application's
process.

- [AppKit](hosts/appkit.md) renders an application with AppKit on macOS.
- [UIKit](hosts/uikit.md) renders it with UIKit on iOS and iPadOS, on a
  simulator or a device.
- [Android Views](hosts/android.md) renders it with Android views.
- [WinUI](hosts/winui.md) renders it with WinUI 3 on Windows.
- [GTK](hosts/gtk.md) renders it with GTK 4 and libadwaita on Linux.
- [Web](hosts/web.md) renders it in a browser's page, as a WebAssembly module.

## Support and development

- [Platform contract](platform-contract.md) is the matrix of controls,
  properties, events and acts. Each mark is the verdict of the conformance
  case the host's suite runs.
- [Control dictionary](controls/README.md) lists every control and part of an
  application's structure member by member, each with a mark per platform.
- [Tested setups](tested-setups.md) names the systems, toolchains and
  devices on which each host's suites pass and its Gallery is walked.
- [Project structure and development](development.md) covers repository
  layout, Gallery samples, vertical feature work, tests, and native builds.
- [Testing the CLI](development.md#testing-the-cli) explains how to check
  the tool itself, including on a machine without an installed copy.
- [Design notes](design/README.md) draw the architecture and give the reasons
  behind the code, with a glossary of StateUI's terms.
- [Contributing](../CONTRIBUTING.md) states the evidence, documentation, and
  review rules for changing the contract.

## Project terms

- [License](../LICENSE) and [NOTICE](../NOTICE) state the terms and attribution
  carried by the source.
- [Trademark policy](../TRADEMARK.md) explains use of the StateUI name and
  mark, including forks and integrations.
- [Contributor agreement](../CLA.md) records the terms accepted for submitted
  contributions.

## Sources of truth

StateUI uses one source for each kind of question:

| Question | Source |
| --- | --- |
| What StateUI means | this handbook and public `///` documentation |
| What an application can spell | public declarations in `lib/StateUI/Core/Sources` |
| What crosses a host boundary | the element contracts and [Host contract](internals/host-contract.md) |
| What a particular host implements | [Platform contract](platform-contract.md) and the [control dictionary](controls/README.md) |
| What works as visible behavior | the native Gallery |
| What keeps the contract stable | core, host, and Gallery tests |

A declaration is not evidence that every host implements it. Check the matrix
before relying on a capability on a target platform.
