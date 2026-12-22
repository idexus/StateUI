# Control dictionary

Every element StateUI declares - each control, and each part an application, its windows and its pages are made of - member by member, with what each target host's tests proved of it.

A page is its element's contract rendered: the members it declares itself, then one section per tier it wears, each linking that tier's page. Every member shows its kind - a property, an event or an act - its value, the layer that realizes it, and a mark for each platform, because a host realizes the same inherited member differently on different elements: a background is a layer color on a label and a drawn fill on an outlined layout.

<!-- legend:begin -->
| Mark | Meaning |
| :---: | --- |
| ✅ | Proven by every test of it that ran on that host. |
| ☑️ | Proven, the host recording what is missing. |
| ✓ | Proven only through the host's own entry or record, not the toolkit's; it counts as met. |
| – | Never on that host's family, which meets the contract there. |
| 🧩 | Left to the application, which registers its own control for it with that host. |
| ❌ | A test of it failed. |
| ◐ | Some of its tests proved it, another could not run or read. |
| · | The driver cannot yet do or read what its test needs. |
| ⏸ | Its test waits on a member the host does not realize. |
| ⌛ | Said at another revision of its family than it stands at. |
| empty | Not realized, or no run - the note says which. |
<!-- legend:end -->

A host's column is its tests' verdicts: each host's suite runs the conformance families - one for each contract, a case for every cell of every page - and writes what each said under `exports/marks/<host>/`, one line a member of an element, read here. A host's register - its records, what its runtime registers, what it never has - decides whether a case runs and what its verdict says, and nothing it declares marks a cell by itself. A tier's member is marked on every element wearing the tier, each by its own case. What the hosts note of a member stands in a row beneath it, across every cell but its name, a line for each thing noted, the hosts noting it named before it: `AppKit, UIKit: …`. Nothing on a page is written by hand: `ControlDictionaryTests` fails when a page or a table below differs from the contracts and the verdicts, or when a verdict names what no contract declares, and `stateui repo docs update` writes them again.

## Controls

The elements a layout positions - every one wears [View](tiers/View.md).

<!-- controls:begin -->
| Control | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Button](Button.md) | 119 | 68 ✅ · 3 ☑️ · 42 ✓ · 4 – | 69 ✅ · 2 ☑️ · 41 ✓ · 6 – | 89 ✅ · 8 ☑️ · 13 ✓ · 6 – | 77 ✅ · 3 ☑️ · 33 ✓ · 6 – | 82 ✅ · 3 ☑️ · 27 ✓ · 7 – | 91 ✅ · 2 ☑️ · 23 ✓ · 3 – |
| [Canvas](Canvas.md) | 86 | 43 ✅ · 3 ☑️ · 39 ✓ · 1 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 65 ✅ · 5 ☑️ · 11 ✓ · 4 – | 45 ✅ · 3 ☑️ · 31 ✓ · 6 – | 53 ✅ · 3 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Capsule](Capsule.md) | 93 | 50 ✅ · 3 ☑️ · 39 ✓ · 1 – | 49 ✅ · 4 ☑️ · 38 ✓ · 2 – | 72 ✅ · 6 ☑️ · 11 ✓ · 3 – | 51 ✅ · 3 ☑️ · 32 ✓ · 7 – | 59 ✅ · 4 ☑️ · 23 ✓ · 7 – | 65 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ColorPicker](ColorPicker.md) | 91 | 47 ✅ · 3 ☑️ · 39 ✓ · 2 – | 44 ✅ · 3 ☑️ · 38 ✓ · 6 – | 91 – | 52 ✅ · 3 ☑️ · 30 ✓ · 6 – | 58 ✅ · 3 ☑️ · 23 ✓ · 7 – | 63 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [DatePicker](DatePicker.md) | 103 | 52 ✅ · 3 ☑️ · 40 ✓ · 8 – | 45 ✅ · 2 ☑️ · 38 ✓ · 14 – | 76 ✅ · 6 ☑️ · 14 ✓ · 5 – | 62 ✅ · 5 ☑️ · 30 ✓ · 6 – | 67 ✅ · 6 ☑️ · 23 ✓ · 7 – | 71 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Ellipse](Ellipse.md) | 93 | 50 ✅ · 3 ☑️ · 39 ✓ · 1 – | 49 ✅ · 4 ☑️ · 38 ✓ · 2 – | 72 ✅ · 6 ☑️ · 11 ✓ · 3 – | 51 ✅ · 3 ☑️ · 32 ✓ · 7 – | 59 ✅ · 4 ☑️ · 23 ✓ · 7 – | 65 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Grid](Grid.md) | 98 | 55 ✅ · 2 ☑️ · 39 ✓ · 1 – | 54 ✅ · 3 ☑️ · 38 ✓ · 2 – | 79 ✅ · 5 ☑️ · 11 ✓ · 3 – | 60 ✅ · 3 ☑️ · 30 ✓ · 4 – | 65 ✅ · 2 ☑️ · 23 ✓ · 7 – | 71 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Image](Image.md) | 89 | 45 ✅ · 3 ☑️ · 39 ✓ · 1 – | 46 ✅ · 3 ☑️ · 38 ✓ · 2 – | 68 ✅ · 5 ☑️ · 11 ✓ · 3 – | 48 ✅ · 2 ☑️ · 32 ✓ · 7 – | 55 ✅ · 3 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [ItemsView](ItemsView.md) | 102 | 52 ✅ · 3 ☑️ · 42 ✓ · 5 – | 51 ✅ · 3 ☑️ · 42 ✓ · 6 – | 80 ✅ · 5 ☑️ · 12 ✓ · 4 – | 59 ✅ · 3 ☑️ · 30 ✓ · 9 – | 65 ✅ · 2 ☑️ · 23 ✓ · 10 – | 71 ✅ · 2 ☑️ · 23 ✓ · 6 – |
| [Layout](Layout.md) | 99 | 53 ✅ · 2 ☑️ · 39 ✓ · 1 – | 54 ✅ · 3 ☑️ · 38 ✓ · 2 – | 77 ✅ · 5 ☑️ · 11 ✓ · 3 – | 59 ✅ · 3 ☑️ · 30 ✓ · 6 – | 62 ✅ · 2 ☑️ · 23 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Line](Line.md) | 94 | 51 ✅ · 3 ☑️ · 39 ✓ · 1 – | 51 ✅ · 3 ☑️ · 38 ✓ · 2 – | 74 ✅ · 5 ☑️ · 11 ✓ · 3 – | 53 ✅ · 2 ☑️ · 32 ✓ · 7 – | 61 ✅ · 3 ☑️ · 23 ✓ · 7 – | 67 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Map](Map.md) | 93 | 48 ✅ · 3 ☑️ · 40 ✓ · 2 – | 48 ✅ · 3 ☑️ · 39 ✓ · 3 – | 93 🧩 | 93 🧩 | 93 🧩 | 93 🧩 |
| [Path](Path.md) | 96 | 53 ✅ · 3 ☑️ · 39 ✓ · 1 – | 52 ✅ · 4 ☑️ · 38 ✓ · 2 – | 75 ✅ · 6 ☑️ · 11 ✓ · 3 – | 54 ✅ · 3 ☑️ · 32 ✓ · 7 – | 62 ✅ · 4 ☑️ · 23 ✓ · 7 – | 68 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Picker](Picker.md) | 105 | 56 ✅ · 3 ☑️ · 40 ✓ · 3 – | 50 ✅ · 4 ☑️ · 42 ✓ · 6 – | 77 ✅ · 6 ☑️ · 11 ✓ · 6 – | 66 ✅ · 3 ☑️ · 30 ✓ · 6 – | 66 ✅ · 3 ☑️ · 23 ✓ · 13 – | 57 ✅ · 1 ☑️ · 21 ✓ · 16 – |
| [Polygon](Polygon.md) | 97 | 54 ✅ · 3 ☑️ · 39 ✓ · 1 – | 53 ✅ · 4 ☑️ · 38 ✓ · 2 – | 76 ✅ · 6 ☑️ · 11 ✓ · 3 – | 55 ✅ · 3 ☑️ · 32 ✓ · 7 – | 63 ✅ · 4 ☑️ · 23 ✓ · 7 – | 69 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Polyline](Polyline.md) | 97 | 54 ✅ · 3 ☑️ · 39 ✓ · 1 – | 53 ✅ · 4 ☑️ · 38 ✓ · 2 – | 76 ✅ · 6 ☑️ · 11 ✓ · 3 – | 55 ✅ · 3 ☑️ · 32 ✓ · 7 – | 63 ✅ · 4 ☑️ · 23 ✓ · 7 – | 69 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ProgressBar](ProgressBar.md) | 87 | 42 ✅ · 3 ☑️ · 39 ✓ · 3 – | 43 ✅ · 3 ☑️ · 38 ✓ · 3 – | 67 ✅ · 5 ☑️ · 11 ✓ · 3 – | 48 ✅ · 2 ☑️ · 30 ✓ · 7 – | 53 ✅ · 3 ☑️ · 24 ✓ · 7 – | 60 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Rectangle](Rectangle.md) | 96 | 55 ✅ · 3 ☑️ · 37 ✓ · 1 – | 54 ✅ · 4 ☑️ · 36 ✓ · 2 – | 75 ✅ · 6 ☑️ · 11 ✓ · 3 – | 54 ✅ · 3 ☑️ · 32 ✓ · 7 – | 64 ✅ · 4 ☑️ · 21 ✓ · 7 – | 70 ✅ · 3 ☑️ · 20 ✓ · 3 – |
| [SafeAreaInset](SafeAreaInset.md) | 87 | 42 ✅ · 4 ☑️ · 39 ✓ · 2 – | 42 ✅ · 4 ☑️ · 38 ✓ · 3 – | 66 ✅ · 6 ☑️ · 11 ✓ · 4 – | 45 ✅ · 4 ☑️ · 30 ✓ · 7 – | 52 ✅ · 3 ☑️ · 23 ✓ · 8 – | 58 ✅ · 3 ☑️ · 22 ✓ · 4 – |
| [ScrollView](ScrollView.md) | 101 | 49 ✅ · 4 ☑️ · 40 ✓ · 8 – | 53 ✅ · 3 ☑️ · 38 ✓ · 5 – | 76 ✅ · 5 ☑️ · 12 ✓ · 7 – | 58 ✅ · 3 ☑️ · 30 ✓ · 9 – | 65 ✅ · 2 ☑️ · 23 ✓ · 10 – | 68 ✅ · 2 ☑️ · 22 ✓ · 9 – |
| [SearchField](SearchField.md) | 116 | 64 ✅ · 5 ☑️ · 39 ✓ · 6 – | 70 ✅ · 3 ☑️ · 40 ✓ · 3 – | 91 ✅ · 6 ☑️ · 13 ✓ · 4 – | 70 ✅ · 7 ☑️ · 30 ✓ · 9 – | 74 ✅ · 5 ☑️ · 29 ✓ · 8 – | 89 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Separator](Separator.md) | 85 | 41 ✅ · 3 ☑️ · 39 ✓ · 2 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 44 ✅ · 3 ☑️ · 31 ✓ · 6 – | 52 ✅ · 3 ☑️ · 23 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Slider](Slider.md) | 95 | 48 ✅ · 3 ☑️ · 39 ✓ · 3 – | 46 ✅ · 3 ☑️ · 40 ✓ · 6 – | 71 ✅ · 5 ☑️ · 11 ✓ · 7 – | 54 ✅ · 3 ☑️ · 30 ✓ · 6 – | 59 ✅ · 3 ☑️ · 24 ✓ · 9 – | 68 ✅ · 1 ☑️ · 22 ✓ · 4 – |
| [Spacer](Spacer.md) | 90 | 48 ✅ · 2 ☑️ · 39 ✓ · 1 – | 47 ✅ · 3 ☑️ · 38 ✓ · 2 – | 71 ✅ · 5 ☑️ · 11 ✓ · 3 – | 51 ✅ · 3 ☑️ · 32 ✓ · 4 – | 58 ✅ · 2 ☑️ · 23 ✓ · 7 – | 63 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Spinner](Spinner.md) | 87 | 41 ✅ · 3 ☑️ · 40 ✓ · 3 – | 43 ✅ · 3 ☑️ · 38 ✓ · 3 – | 67 ✅ · 5 ☑️ · 11 ✓ · 3 – | 45 ✅ · 3 ☑️ · 31 ✓ · 7 – | 54 ✅ · 3 ☑️ · 23 ✓ · 7 – | 60 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [SplitView](SplitView.md) | 99 | 52 ✅ · 2 ☑️ · 39 ✓ · 1 – | 53 ✅ · 3 ☑️ · 38 ✓ · 2 – | 77 ✅ · 5 ☑️ · 11 ✓ · 3 – | 58 ✅ · 3 ☑️ · 31 ✓ · 6 – | 62 ✅ · 2 ☑️ · 23 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stack](Stack.md) | 99 | 57 ✅ · 2 ☑️ · 38 ✓ · 1 – | 55 ✅ · 3 ☑️ · 38 ✓ · 2 – | 80 ✅ · 5 ☑️ · 11 ✓ · 3 – | 62 ✅ · 3 ☑️ · 29 ✓ · 4 – | 66 ✅ · 2 ☑️ · 23 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stepper](Stepper.md) | 93 | 49 ✅ · 3 ☑️ · 39 ✓ · 2 – | 46 ✅ · 3 ☑️ · 38 ✓ · 6 – | 69 ✅ · 5 ☑️ · 11 ✓ · 7 – | 53 ✅ · 4 ☑️ · 30 ✓ · 6 – | 60 ✅ · 3 ☑️ · 23 ✓ · 7 – | 66 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Surface](Surface.md) | 88 | 46 ✅ · 2 ☑️ · 39 ✓ · 1 – | 45 ✅ · 3 ☑️ · 38 ✓ · 2 – | 69 ✅ · 5 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 4 – | 56 ✅ · 2 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Text](Text.md) | 103 | 58 ✅ · 4 ☑️ · 39 ✓ · 1 – | 60 ✅ · 2 ☑️ · 38 ✓ · 2 – | 83 ✅ · 6 ☑️ · 11 ✓ · 2 – | 63 ✅ · 3 ☑️ · 31 ✓ · 6 – | 69 ✅ · 4 ☑️ · 24 ✓ · 6 – | 76 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextEditor](TextEditor.md) | 114 | 67 ✅ · 4 ☑️ · 39 ✓ · 3 – | 68 ✅ · 3 ☑️ · 40 ✓ · 3 – | 90 ✅ · 6 ☑️ · 13 ✓ · 3 – | 74 ✅ · 4 ☑️ · 30 ✓ · 6 – | 73 ✅ · 5 ☑️ · 29 ✓ · 7 – | 87 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextField](TextField.md) | 117 | 66 ✅ · 5 ☑️ · 39 ✓ · 4 – | 71 ✅ · 3 ☑️ · 40 ✓ · 3 – | 92 ✅ · 6 ☑️ · 13 ✓ · 4 – | 74 ✅ · 6 ☑️ · 30 ✓ · 6 – | 75 ✅ · 5 ☑️ · 29 ✓ · 8 – | 89 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [TimePicker](TimePicker.md) | 101 | 50 ✅ · 3 ☑️ · 40 ✓ · 8 – | 46 ✅ · 2 ☑️ · 38 ✓ · 11 – | 76 ✅ · 6 ☑️ · 12 ✓ · 5 – | 57 ✅ · 4 ☑️ · 30 ✓ · 6 – | 66 ✅ · 3 ☑️ · 24 ✓ · 7 – | 69 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Toggle](Toggle.md) | 113 | 58 ✅ · 11 ☑️ · 39 ✓ · 4 – | 56 ✅ · 12 ☑️ · 39 ✓ · 6 – | 77 ✅ · 17 ☑️ · 12 ✓ · 5 – | 65 ✅ · 12 ☑️ · 30 ✓ · 6 – | 69 ✅ · 12 ☑️ · 25 ✓ · 7 – | 77 ✅ · 11 ☑️ · 22 ✓ · 3 – |
| [Toolbar](Toolbar.md) | 89 | 41 ✅ · 4 ☑️ · 39 ✓ · 5 – | 43 ✅ · 4 ☑️ · 38 ✓ · 4 – | 64 ✅ · 6 ☑️ · 11 ✓ · 7 – | 46 ✅ · 4 ☑️ · 30 ✓ · 8 – | 53 ✅ · 4 ☑️ · 23 ✓ · 9 – | 61 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [WebView](WebView.md) | 99 | 54 ✅ · 3 ☑️ · 40 ✓ · 2 – | 54 ✅ · 3 ☑️ · 39 ✓ · 3 – | 76 ✅ · 5 ☑️ · 11 ✓ · 6 – | 58 ✅ · 14 ✓ · 24 – | 66 ✅ · 3 ☑️ · 23 ✓ · 7 – | 66 ✅ · 2 ☑️ · 22 ✓ · 6 – |
| [ZStack](ZStack.md) | 97 | 51 ✅ · 2 ☑️ · 42 ✓ · 1 – | 50 ✅ · 3 ☑️ · 41 ✓ · 2 – | 75 ✅ · 5 ☑️ · 13 ✓ · 4 – | 56 ✅ · 3 ☑️ · 33 ✓ · 4 – | 61 ✅ · 2 ☑️ · 26 ✓ · 7 – | 67 ✅ · 2 ☑️ · 25 ✓ · 3 – |
| ✅ |  | 1910 | 1897 | 2633 | 2031 | 2247 | 2476 |
| ✓ |  | 1456 | 1429 | 402 | 1094 | 857 | 794 |
| – |  | 96 | 137 | 232 | 246 | 270 | 145 |
| **Met** | 3611 | **3462** | **3463** | **3267** | **3371** | **3374** | **3415** |
| 🧩 |  | 0 | 0 | 93 | 93 | 93 | 93 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- controls:end -->

## Application structure

The scene, the window and the page an application is made of, the arrangements a page can be, the entries of its toolbar and menus, and the slots and parts the others hold.

<!-- structure:begin -->
| Part | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](Anchor.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](Application.md) | 24 | 11 ✅ · 12 ✓ · 1 – | 13 ✅ · 11 ✓ | 10 ✅ · 1 ☑️ · 12 ✓ · 1 – | 19 ✅ · 4 ✓ · 1 – | 15 ✅ · 7 ✓ · 1 – | 16 ✅ · 1 ☑️ · 6 ✓ · 1 – |
| [BottomView](BottomView.md) | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ☑️ | 1 ✅ |
| [ButtonMenu](ButtonMenu.md) | 0 | ✅ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ContextMenu](ContextMenu.md) | 0 | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ControlContent](ControlContent.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MapMarker](MapMarker.md) | 6 | 6 ✅ | 4 ✅ · 2 ✓ | 6 🧩 | 6 🧩 | 6 🧩 | 6 🧩 |
| [Menu](Menu.md) | 3 | 3 ✅ | 2 ✅ · 1 ☑️ | 2 ✅ · 1 – | 3 ✅ | 2 ✅ · 1 – | 3 ✅ |
| [MenuBar](MenuBar.md) | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuHeading](MenuHeading.md) | 1 | 1 ✅ | 1 ☑️ | 1 – | 1 – | 1 ✅ | 1 ✅ |
| [MenuItem](MenuItem.md) | 7 | 6 ✅ · 1 ☑️ | 6 ✅ · 1 ☑️ | 5 ✅ · 2 – | 7 ✅ | 4 ✅ · 3 – | 7 ✅ |
| [MenuPicker](MenuPicker.md) | 6 | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 6 ✅ |
| [MenuSeparator](MenuSeparator.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](MenuToggle.md) | 8 | 7 ✅ · 1 ☑️ | 7 ✅ · 1 ☑️ | 5 ✅ · 3 – | 8 ✅ | 5 ✅ · 3 – | 8 ✅ |
| [NavigationStack](NavigationStack.md) | 12 | 4 ✅ · 3 ☑️ · 2 ✓ · 2 – | 9 ✅ · 1 ✓ · 2 – | 7 ✅ · 2 ☑️ · 1 ✓ · 2 – | 7 ✅ · 1 ☑️ · 2 ✓ · 2 – | 4 ✅ · 2 ☑️ · 1 ✓ · 4 – | 10 ✅ · 1 ☑️ · 1 ✓ |
| [Overlay](Overlay.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](Page.md) | 16 | 12 ✅ · 1 ✓ | 15 ✅ · 1 ✓ | 14 ✅ · 1 ✓ · 1 – | 14 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 2 – | 14 ✅ · 1 ✓ |
| [Popover](Popover.md) | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Scene](Scene.md) | 4 | 4 ✅ | 3 ✅ | 3 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – |
| [ScrollEdge](ScrollEdge.md) | 2 |  |  |  |  |  |  |
| [Sheet](Sheet.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [SidebarView](SidebarView.md) | 15 | 8 ✅ · 3 ☑️ · 1 ✓ · 3 – | 10 ✅ · 3 ✓ · 2 – | 5 ✅ · 4 ☑️ · 4 ✓ · 2 – | 8 ✅ · 3 ☑️ · 2 ✓ · 2 – | 6 ✅ · 4 ☑️ · 1 ✓ · 3 – | 11 ✅ · 3 ☑️ · 1 ✓ |
| [SplitDivider](SplitDivider.md) | 7 | 6 ✅ · 1 ✓ | 4 ✅ · 3 ✓ | 5 ✅ · 2 ✓ | 6 ✅ · 1 ✓ | 5 ✅ · 2 ✓ | 7 ✅ |
| [TabView](TabView.md) | 14 | 6 ✅ · 3 ☑️ · 2 ✓ · 2 – | 11 ✅ · 1 ✓ · 2 – | 9 ✅ · 2 ☑️ · 1 ✓ · 2 – | 10 ✅ · 1 ☑️ · 1 ✓ · 2 – | 6 ✅ · 2 ☑️ · 1 ✓ · 4 – | 12 ✅ · 1 ☑️ · 1 ✓ |
| [TextSpan](TextSpan.md) | 12 | 11 ✅ · 1 – | 12 ✅ | 11 ✅ · 1 – | 11 ✅ · 1 – | 12 ✅ | 12 ✅ |
| [TextSpans](TextSpans.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](ToolbarButton.md) | 27 | 5 ✅ · 1 ☑️ · 2 ✓ · 17 – | 6 ✅ · 1 ☑️ · 1 ✓ · 18 – | 6 ✅ · 2 ☑️ · 19 – | 8 ✅ · 2 ✓ · 17 – | 8 ✅ · 1 ✓ · 18 – | 27 ✅ |
| [ToolbarGroup](ToolbarGroup.md) | 16 | 6 ✅ · 10 – | 6 ✅ · 10 – | 5 ✅ · 1 ☑️ · 10 – | 7 ✅ · 9 – | 7 ✅ · 9 – | 15 ✅ · 1 – |
| [ToolbarLabel](ToolbarLabel.md) | 16 | 2 ✅ · 13 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 16 ✅ |
| [ToolbarSearchField](ToolbarSearchField.md) | 6 | 5 ✅ · 1 – | 6 ✅ | 6 ✅ | 5 ✅ · 1 – | 4 ✅ · 2 – | 6 ✅ |
| [ToolbarSpacer](ToolbarSpacer.md) | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [ToolbarToggle](ToolbarToggle.md) | 26 | 7 ✅ · 1 ☑️ · 17 – | 8 ✅ · 1 ☑️ · 17 – | 6 ✅ · 2 ☑️ · 18 – | 7 ✅ · 2 ✓ · 17 – | 8 ✅ · 18 – | 26 ✅ |
| [Window](Window.md) | 24 | 15 ✅ · 2 ☑️ · 5 ✓ · 1 – | 4 ✅ · 1 ☑️ · 4 ✓ · 9 – | 3 ✅ · 2 ☑️ · 5 ✓ · 12 – | 17 ✅ · 1 ☑️ · 5 ✓ · 1 – | 9 ✅ · 3 ☑️ · 4 ✓ · 8 – | 4 ✅ · 1 ☑️ · 4 ✓ · 15 – |
| ✅ |  | 134 | 138 | 114 | 154 | 124 | 210 |
| ✓ |  | 28 | 29 | 27 | 21 | 19 | 14 |
| – |  | 69 | 74 | 91 | 70 | 92 | 18 |
| **Met** | 259 | **231** | **241** | **232** | **245** | **235** | **242** |
| 🧩 |  | 0 | 0 | 6 | 6 | 6 | 6 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- structure:end -->

## Tiers

Members many elements share, declared once.

<!-- tiers:begin -->
- [AutomationElement](tiers/AutomationElement.md) - What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.
- [VisualElement](tiers/VisualElement.md) - What every drawn element has: its size and its bounds, how it is shown and turned, whether it answers input, the control states it enters, and what a screen reader says about it.
- [View](tiers/View.md) - What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.
- [LayoutElement](tiers/LayoutElement.md) - The layout tier for safe areas, clipping, input, focus and child motion.
- [StackElement](tiers/StackElement.md) - Placement along a stack's axis and across its wrapped lines.
- [TextInput](tiers/TextInput.md) - What every field a user types into has: the text's limits and selection, the keyboard it asks for, and the placeholder shown while it is empty.
- [Shape](tiers/Shape.md) - What every drawn shape has: the line along it, how it fits its room, and a transform of its own drawing.
- [FilledShape](tiers/FilledShape.md) - A shape enclosing an area its fill paints - every shape but a line.
- [CorneredShape](tiers/CorneredShape.md) - A shape whose outline turns corners - a rectangle, a polygon, a polyline, a path; neither a line nor an ellipse.
- [TextualElement](tiers/TextualElement.md) - What every element drawing its words itself has: the case they are drawn in, their color, and the words.
- [PointsShape](tiers/PointsShape.md) - What a shape drawn through a list of points has: the points, and which parts of a self-crossing outline count as inside it - a polygon's, joined last back to first, and a polyline's, left open.
- [LineBreakElement](tiers/LineBreakElement.md) - What happens to words too long for their room: they wrap, or they are cut and say so - a text's, a button's caption.
- [PlaceholderElement](tiers/PlaceholderElement.md) - The words an element shows while it holds nothing: a field while it is empty, a picker while nothing is selected.
- [StyledElement](tiers/StyledElement.md) - The keyed style an element wears from the application's style sheet: a view's, a bar item's.
- [TextElement](tiers/TextElement.md) - The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.
- [ShortcutElement](tiers/ShortcutElement.md) - The keys that choose an element from the keyboard while its window is in front: a button, a menu's or a toolbar's item.
- [IconElement](tiers/IconElement.md) - The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.
- [BackgroundElement](tiers/BackgroundElement.md) - What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.
- [EnabledElement](tiers/EnabledElement.md) - Whether the user's hand reaches an element: a view, a menu, an entry in one, a toolbar's group.
- [ClickElement](tiers/ClickElement.md) - What a control the user chooses reports: a button, a link, a menu's entry, a toolbar's button.
- [RangeElement](tiers/RangeElement.md) - What a control choosing a number in a range holds and reports: a slider, a stepper.
- [SubmitElement](tiers/SubmitElement.md) - What a field the user submits holds and reports: the word its key shows, and the submission.
- [TextFieldElement](tiers/TextFieldElement.md) - What a field of one line holds beside its words, a text field and a search field alike: the button that empties it.
- [SessionElement](tiers/SessionElement.md) - What a scene and a window report of the user's attention: coming to the front, leaving it, going out of sight.
- [HoverElement](tiers/HoverElement.md) - What an element the pointer comes over and leaves reports: a view, an item on a bar.
- [PressElement](tiers/PressElement.md) - What a control held down and let go of reports: a button, a slider, a bar's button.
- [ControlContentElement](tiers/ControlContentElement.md) - What a control standing an author's views in place of its words and picture has - a button's, a toggle's, a link's.
- [PresentedElement](tiers/PresentedElement.md) - What a page shown over the one beneath it holds and reports: a sheet, a popover.
- [PopupElement](tiers/PopupElement.md) - What a control whose choices open over the page holds and reports - a picker, a date's and a time's: whether they show, and their opening and closing.
- [ToggleElement](tiers/ToggleElement.md) - What a control turned on and off holds and reports: a check box, a switch, a menu's and a toolbar's toggle.
- [ChoiceElement](tiers/ChoiceElement.md) - What one value chosen out of a list holds and reports: a picker's, and a picker's options in a menu.
- [TextColorElement](tiers/TextColorElement.md) - The color of text, wherever it is drawn.
- [FontElement](tiers/FontElement.md) - The font text is drawn in: its step of the platform's type ramp, its family, its size, its weight and slant, and whether it follows the user's text-size setting.
- [TextAlignmentElement](tiers/TextAlignmentElement.md) - Where text sits across the space its own element was given.
- [LineHeightElement](tiers/LineHeightElement.md) - How far apart the lines of text are.
- [LetterSpacingElement](tiers/LetterSpacingElement.md) - The space between the letters of words an element draws as written - a text, a button's caption, a run.
- [TextDecorationsElement](tiers/TextDecorationsElement.md) - The lines drawn through or under text.
- [PaddingElement](tiers/PaddingElement.md) - The space kept inside an element, around what it holds.
- [BorderElement](tiers/BorderElement.md) - What an element draws of its own box: the shape its background, its outline and its cut follow, and the outline.
- [SafeAreaElement](tiers/SafeAreaElement.md) - An element that may run under what stands over its page, as a page's own content: a layout, a scroller, a list.
- [DividedElement](tiers/DividedElement.md) - What divides its room into panels the user resizes: the room each divider takes between neighboring panels.
- [ContentModeElement](tiers/ContentModeElement.md) - How what an element draws fills the room it was given: a picture, a shape.
- [TintElement](tiers/TintElement.md) - A control's one accent color.
- [LanguageElement](tiers/LanguageElement.md) - The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate.
- [KeyboardElement](tiers/KeyboardElement.md) - A field the user types into, which hears the keys it takes while it holds the keyboard.
- [FocusElement](tiers/FocusElement.md) - An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.
- [RefreshElement](tiers/RefreshElement.md) - An element the user pulls to refresh what it shows - a scroller, a list.
- [BarElement](tiers/BarElement.md) - What an arrangement declares of the bar while it stands on the visible path: its look.
- [BarScrollEdgeElement](tiers/BarScrollEdgeElement.md) - What an arrangement of pages says of its bar's edge: how what scrolls under the bar shows there.
- [ActionElement](tiers/ActionElement.md) - What an item that acts has - a menu's entry, a toolbar's button: what choosing it does, and how the platform marks it.
- [ButtonMenuElement](tiers/ButtonMenuElement.md) - What a button that holds a menu has - a button's, a toolbar button's: how its menu opens, and whether the arrow saying so shows.
- [TextAndIconElement](tiers/TextAndIconElement.md) - What an element showing words and a picture has - a button, a bar's item: which of them show.
- [IconPlacementElement](tiers/IconPlacementElement.md) - Where an element's picture stands beside its words, and how large: the side, the gap and the square it stands in.
- [PageElement](tiers/PageElement.md) - What a page shows about itself - a title and a picture where another container presents it as an item, and what it stands on - the links its window is given and whether that window may close.
- [OpenedLinkElement](tiers/OpenedLinkElement.md) - What hears the links its window is given: a link opened into the application - one chosen elsewhere, its scheme the application's - goes to the window it names, else the one the user came to last, and every page and arrangement there that hears links takes it.
- [WindowCloseElement](tiers/WindowCloseElement.md) - What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.
<!-- tiers:end -->

## Layers

Which layer realizes an element or a member - the word each page and each row uses.

<!-- layers:begin -->
- `native` - Every base host presents it with its native toolkit.
- `adaptive` - Every base host presents it by its platform's conventions, keeping StateUI's state contract.
- `stateUI` - StateUI decides its geometry, its arrangement or its composition - in the core or the shared host layer - and a host draws what was decided.
- `structure` - It carries structure or protocol data rather than configuring a visual platform object.
- `provider` - An optional provider supplies it: a package, or the application that registers it with its hosts.
<!-- layers:end -->
